#!/usr/bin/env bash
set -euo pipefail

fail() {
    echo "::error::$*"
    exit 1
}

: "${VERSION:?}" "${CONFIG_FILE:?}" "${KAMAL_IMAGE:?}" "${IMAGE:?}" "${IMAGE_DIGEST:?}"
read -r -a dbs <<<"${SQLITE_DBS:-}" || true
keep=${KEEP_SNAPSHOTS:-5}
restore=${RESTORE_SNAPSHOT:-false}
allow_older=${ALLOW_OLDER:-false}
lock_timeout=${HOST_LOCK_TIMEOUT:-600}
paths=()
while IFS= read -r path; do
    [[ -z "$path" ]] || paths+=("$path")
done <<<"${DEPLOY_PATHS:-$(cat "$(dirname "$0")/../lib/deploy-paths")}"
[[ -n "${KAMAL_REGISTRY_PASSWORD:-}" ]] || fail "registry-password is empty"
[[ -f "$HOME/.ssh/config" ]] || fail "no ~/.ssh/config: run the ssh action first"
[[ -f "$CONFIG_FILE" ]] || fail "no Kamal config at $CONFIG_FILE"
[[ -f .kamal/secrets ]] || fail "no .kamal/secrets: it must hold KAMAL_REGISTRY_PASSWORD=\$KAMAL_REGISTRY_PASSWORD"
grep -q 'KAMAL_HOOKS_PATH' "$CONFIG_FILE" ||
    fail "$CONFIG_FILE must set hooks_path: <%= ENV.fetch(\"KAMAL_HOOKS_PATH\", \".kamal/hooks\") %> so the digest check runs"
[[ "$keep" =~ ^[1-9][0-9]*$ ]] || fail "keep-snapshots must be a whole number of at least 1, got '$keep'"
[[ "$restore" == true || "$restore" == false ]] || fail "restore-snapshot must be true or false"
[[ "$allow_older" == true || "$allow_older" == false ]] || fail "allow-older must be true or false"
[[ "$lock_timeout" =~ ^[1-9][0-9]*$ ]] || fail "host-lock-timeout must be a whole number of seconds, got '$lock_timeout'"
for db in "${dbs[@]}"; do
    [[ "$db" =~ ^/[A-Za-z0-9._/-]+$ && "$db" != *..* ]] || fail "sqlite-dbs entry '$db' must be an absolute path"
done
[[ "$restore" == false || ${#dbs[@]} -gt 0 ]] || fail "restore-snapshot needs sqlite-dbs"

hooks=$(cd "$(dirname "$0")/hooks" && pwd)
# shellcheck disable=SC1091
source "$(dirname "$0")/../lib/host-lock.sh"

kamal() {
    docker run --rm \
        --user "$(id -u):$(id -g)" \
        --volume /etc/passwd:/etc/passwd:ro \
        --volume /etc/group:/etc/group:ro \
        --env KAMAL_REGISTRY_PASSWORD \
        --env HOME \
        --env KAMAL_HOOKS_PATH=/kamal-hooks \
        --env KAMAL_IMAGE_NAME="$IMAGE" \
        --env KAMAL_IMAGE_DIGEST="$IMAGE_DIGEST" \
        --volume "$HOME/.ssh:$HOME/.ssh:ro" \
        --volume "$hooks:/kamal-hooks:ro" \
        --volume "$PWD:/workdir" \
        "$KAMAL_IMAGE" \
        "$@" --config-file "$CONFIG_FILE"
}

deploy() {
    kamal deploy --skip-push --version "$VERSION"
}

pull() {
    kamal registry login --skip-local || return 1
    local attempt
    for attempt in 1 2 3; do
        kamal build pull --version "$VERSION" && return 0
        echo "::warning::pulling $VERSION failed (attempt $attempt of 3)"
        ((attempt == 3)) || sleep "${PULL_RETRY_DELAY:-15}"
    done
    return 1
}

report() {
    echo "deployed=$1" >>"${GITHUB_OUTPUT:-/dev/null}"
    [[ -z "${2:-}" ]] || echo "$2" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
}

running_version() {
    local versions
    versions=$(kamal app version --quiet | grep -E '^[A-Za-z0-9._-]+$') || return 1
    [[ $(wc -l <<<"$versions") -eq $(wc -l <<<"$hosts") && $(sort -u <<<"$versions" | wc -l) -eq 1 ]] || return 1
    head -n 1 <<<"$versions"
}

same_build_context() {
    local running=$1
    ((${#paths[@]} > 0)) && [[ "$running" =~ ^[0-9a-f]{40}$ ]] || return 1
    git rev-parse -q --verify "$VERSION^{commit}" >/dev/null 2>&1 || return 1
    git cat-file -e "$running^{commit}" 2>/dev/null || git fetch -q --depth=1 origin "$running" 2>/dev/null || return 1
    git diff --quiet "$running" "$VERSION" -- "${paths[@]}"
}

older_than_running() {
    local running=$1 status
    [[ "$running" =~ ^[0-9a-f]{40}$ && "$VERSION" =~ ^[0-9a-f]{40}$ && -n "${GITHUB_REPOSITORY:-}" ]] || return 1
    status=$(gh api "repos/$GITHUB_REPOSITORY/compare/$running...$VERSION" --jq .status 2>/dev/null) || return 1
    [[ "$status" == behind ]]
}

lock_dir=$(mktemp -d)
lock_fds=()
lock_pids=()

# shellcheck disable=SC2329
release_locks() {
    local fd
    for fd in "${lock_fds[@]}"; do exec {fd}>&-; done
    ((${#lock_pids[@]} == 0)) || wait "${lock_pids[@]}" || true
    rm -rf "$lock_dir"
}
trap release_locks EXIT

lock_host() {
    local host=$1 to="$lock_dir/$1.in" from="$lock_dir/$1.out" writer reader line
    mkfifo "$to" "$from"
    ssh -o UpdateHostKeys=no -o ServerAliveInterval=30 "$host" \
        "flock --wait $lock_timeout $HOST_LOCK sh -c 'echo locked; exec cat >/dev/null'" <"$to" >"$from" &
    lock_pids+=("$!")
    exec {writer}>"$to" {reader}<"$from"
    lock_fds+=("$writer" "$reader")
    echo "waiting for the deploy lock of $host (up to ${lock_timeout}s while another deploy runs)"
    read -r -u "$reader" line && [[ "$line" == locked ]] ||
        fail "could not take the deploy lock of $host within ${lock_timeout}s; nothing was changed"
    echo "took the deploy lock of $host"
}

hosts=$(kamal config --version "$VERSION" | awk '/^:hosts:/{f=1;next} /^:/{f=0} f && /^- /{print $2}')
[[ -n "$hosts" ]] || fail "could not read the hosts from $CONFIG_FILE"
if ((${#dbs[@]} > 0)); then
    service=$(sed -n 's/^service: *//p' "$CONFIG_FILE" | tail -n 1)
    [[ "$service" =~ ^[a-z0-9][a-z0-9-]*$ ]] || fail "could not read the service name from $CONFIG_FILE"
    [[ $(wc -l <<<"$hosts") -eq 1 ]] || fail "SQLite snapshots need exactly one host, got: ${hosts//$'\n'/ }"
    host=$hosts
fi

if [[ "$restore" == false ]] && running=$(running_version); then
    if [[ "$running" == "$VERSION" ]]; then
        report false "Already deployed: $VERSION is running; nothing to do."
        exit 0
    fi
    if same_build_context "$running"; then
        report false "Already deployed: $running is running and nothing under the deploy paths changed since; nothing to do."
        exit 0
    fi
    if [[ "$allow_older" == false ]] && older_than_running "$running"; then
        echo "::warning::$VERSION is older than the running $running; not deployed. Pass allow-older for a rollback."
        report false "Skipped: $VERSION is an ancestor of the running $running; nothing to do."
        exit 0
    fi
fi

while IFS= read -r lock_target; do lock_host "$lock_target"; done < <(sort -u <<<"$hosts")

pull || fail "could not pull $VERSION onto the hosts; nothing was changed"
report true

if ((${#dbs[@]} == 0)); then
    deploy
    exit 0
fi

on_host() {
    ssh -n -o UpdateHostKeys=no "$host" "$@"
}

snapshot_tool() {
    on_host sudo -n /usr/local/bin/app-snapshot "$service" "$@" "$keep" "${dbs[@]}"
}

if [[ "$restore" == true ]]; then
    echo "stopping $service to restore the snapshot taken while $VERSION ran"
    kamal app stop --version "$VERSION"
    snapshot_tool restore "$VERSION" || fail "the restore failed; $service is stopped, redeploy to start it"
    deploy
    exit 0
fi

running=$(on_host docker ps --filter "label=service=$service" --filter label=role=web --format '{{.Image}}' | head -n 1)
prev=${running##*:}
[[ -z "$prev" || "$prev" =~ ^[A-Za-z0-9._-]{1,128}$ ]] || fail "the running image '$running' has no usable tag"
snapshot_tool snapshot "${prev:-initial}" || fail "could not snapshot the databases; nothing was deployed"

if deploy; then
    snapshot_tool prune || echo "::warning::could not prune old snapshots"
    exit 0
fi

if [[ -z "$prev" ]]; then
    echo "::error::$VERSION failed and no Kamal release ran before it; the databases were not restored"
    exit 1
fi
if ! grep -q -- "-$VERSION\$" < <(on_host docker ps -a --filter "label=service=$service" --format '{{.Names}}'); then
    echo "::error::$VERSION failed before its container was created; $prev is still serving and the databases were not touched"
    exit 1
fi
echo "::error::$VERSION failed; stopping $service, restoring the snapshot and starting $prev"
kamal app stop --version "$VERSION" || echo "::error::could not stop $service"
if snapshot_tool restore "$prev" && kamal rollback --skip-hooks "$prev" --version "$prev"; then
    echo "::error::rolled back; production is serving $prev on the databases as they were before the release"
else
    echo "::error::ROLLBACK TO $prev FAILED; production is likely down"
fi
exit 1
