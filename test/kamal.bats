#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../kamal/deploy.sh"
    export HOME="$BATS_TEST_TMPDIR/home"
    mkdir -p "$HOME/.ssh" "$BATS_TEST_TMPDIR/repo/config" "$BATS_TEST_TMPDIR/repo/.kamal"
    : >"$HOME/.ssh/config"
    echo 'hooks_path: <%= ENV.fetch("KAMAL_HOOKS_PATH", ".kamal/hooks") %>' >"$BATS_TEST_TMPDIR/repo/config/deploy.yml"
    : >"$BATS_TEST_TMPDIR/repo/.kamal/secrets"
    cd "$BATS_TEST_TMPDIR/repo"
    export VERSION=abc123 CONFIG_FILE=config/deploy.yml KAMAL_IMAGE=kamal:test KAMAL_REGISTRY_PASSWORD=token IMAGE=ghcr.io/owner/app
    export IMAGE_DIGEST=sha256:$(printf 'a%.0s' {1..64}) PULL_RETRY_DELAY=0
    export FAKE_KAMAL_CONFIG=':roles:\n- web\n:hosts:\n- droplet\n:primary_host: droplet\n'
    export GITHUB_OUTPUT="$BATS_TEST_TMPDIR/output"
    hook="$BATS_TEST_DIRNAME/../kamal/hooks/pre-deploy"
}

@test "deploys the given version without building or pushing" {
    run "$script"
    [ "$status" -eq 0 ]
    grep -q "kamal:test deploy --skip-push --version abc123 --config-file config/deploy.yml$" "$FAKE_LOG"
}

@test "the registry token travels in the environment, never in an argument" {
    run "$script"
    ! grep -q '^docker .*token' "$FAKE_LOG"
    grep -qx 'env KAMAL_REGISTRY_PASSWORD=token' "$FAKE_LOG"
}

@test "the ssh config is mounted read-only at the same path" {
    run "$script"
    grep -q -- "--volume $HOME/.ssh:$HOME/.ssh:ro" "$FAKE_LOG"
}

@test "an empty registry token is refused" {
    KAMAL_REGISTRY_PASSWORD= run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"registry-password is empty"* ]]
    [ ! -s "$FAKE_LOG" ]
}

@test "a run without the ssh action is refused" {
    rm "$HOME/.ssh/config"
    run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"run the ssh action first"* ]]
}

@test "a repository without .kamal/secrets is refused" {
    rm .kamal/secrets
    run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *".kamal/secrets"* ]]
}

@test "the digest check hook is mounted and given the verified digest" {
    run "$script"
    grep -q -- "--env KAMAL_HOOKS_PATH=/kamal-hooks" "$FAKE_LOG"
    grep -q -- "--env KAMAL_IMAGE_DIGEST=$IMAGE_DIGEST" "$FAKE_LOG"
    grep -q -- "--volume $(cd "$BATS_TEST_DIRNAME/../kamal/hooks" && pwd):/kamal-hooks:ro" "$FAKE_LOG"
}

@test "kamal runs as the runner user so ssh accepts the mounted config" {
    run "$script"
    grep -q -- "--user $(id -u):$(id -g)" "$FAKE_LOG"
}

@test "a config that does not use the action's hooks is refused" {
    : >config/deploy.yml
    run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"hooks_path"* ]]
    [ ! -s "$FAKE_LOG" ]
}

@test "the hook passes when every host pulled the verified digest" {
    KAMAL_IMAGE_NAME=$IMAGE KAMAL_IMAGE_DIGEST=$IMAGE_DIGEST KAMAL_VERSION=abc123 KAMAL_HOSTS=one,two \
        FAKE_SSH_OUTPUT="other@sha256:$(printf 'b%.0s' {1..64}) $IMAGE@$IMAGE_DIGEST" run "$hook" </dev/null
    [ "$status" -eq 0 ]
    grep -q "^ssh -o UpdateHostKeys=no one docker image inspect" "$FAKE_LOG"
    grep -q "^ssh -o UpdateHostKeys=no two docker image inspect" "$FAKE_LOG"
}

@test "the hook stops the deploy when a host pulled another digest" {
    KAMAL_IMAGE_NAME=$IMAGE KAMAL_IMAGE_DIGEST=$IMAGE_DIGEST KAMAL_VERSION=abc123 KAMAL_HOSTS=one \
        FAKE_SSH_OUTPUT="$IMAGE@sha256:$(printf 'c%.0s' {1..64})" run "$hook" </dev/null
    [ "$status" -ne 0 ]
    [[ "$output" == *"not the verified"* ]]
}

snapshots() {
    echo 'service: app' >>config/deploy.yml
    export SQLITE_DBS=/opt/app/data/main.db KEEP_SNAPSHOTS=3
    export FAKE_SSH_OUTPUT=ghcr.io/owner/app:old
}

@test "without sqlite-dbs no snapshot is taken" {
    run "$script"
    [ "$status" -eq 0 ]
    ! grep -q 'app-snapshot' "$FAKE_LOG"
    ! grep -q 'docker ps' "$FAKE_LOG"
}

@test "a release snapshots under the running tag, deploys, then prunes" {
    snapshots
    run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'ssh -n -o UpdateHostKeys=no droplet docker ps --filter label=service=app --filter label=role=web --format {{.Image}}' "$FAKE_LOG"
    snap=$(grep -n 'app-snapshot app snapshot old 3 /opt/app/data/main.db$' "$FAKE_LOG" | cut -d: -f1)
    dep=$(grep -n 'deploy --skip-push --version abc123' "$FAKE_LOG" | cut -d: -f1)
    prune=$(grep -n 'app-snapshot app prune 3 /opt/app/data/main.db$' "$FAKE_LOG" | cut -d: -f1)
    [ "$snap" -lt "$dep" ] && [ "$dep" -lt "$prune" ]
}

@test "the image is pulled onto the hosts before the deploy" {
    run "$script"
    [ "$status" -eq 0 ]
    pull=$(grep -n 'kamal:test build pull --version abc123' "$FAKE_LOG" | cut -d: -f1)
    dep=$(grep -n 'deploy --skip-push --version abc123' "$FAKE_LOG" | cut -d: -f1)
    [ "$pull" -lt "$dep" ]
    grep -q 'kamal:test registry login --skip-local' "$FAKE_LOG"
}

@test "a failed pull is retried" {
    FAKE_PULL_FAILURES=2 run "$script"
    [ "$status" -eq 0 ]
    [ "$(grep -c ' build pull ' "$FAKE_LOG")" -eq 3 ]
}

@test "a pull that keeps failing changes nothing on the host" {
    snapshots
    FAKE_PULL_FAILURES=3 run "$script"
    [ "$status" -eq 1 ]
    [[ "$output" == *"nothing was changed"* ]]
    ! grep -q 'app-snapshot' "$FAKE_LOG"
    ! grep -q 'deploy --skip-push' "$FAKE_LOG"
}

@test "a release that fails before its container exists leaves the app and databases alone" {
    snapshots
    FAKE_DEPLOY_FAIL=1 FAKE_SSH_NAMES='app-web-old\n' run "$script"
    [ "$status" -eq 1 ]
    [[ "$output" == *"still serving"* ]]
    ! grep -q 'app stop' "$FAKE_LOG"
    ! grep -q 'app-snapshot app restore' "$FAKE_LOG"
}

@test "a failed release stops the app, restores the snapshot and rolls back" {
    snapshots
    FAKE_DEPLOY_FAIL=1 FAKE_SSH_NAMES='app-web-old\napp-web-abc123\n' run "$script"
    [ "$status" -eq 1 ]
    stop=$(grep -n 'kamal:test app stop --version abc123' "$FAKE_LOG" | cut -d: -f1)
    restore=$(grep -n 'app-snapshot app restore old 3 /opt/app/data/main.db$' "$FAKE_LOG" | cut -d: -f1)
    back=$(grep -n 'kamal:test rollback --skip-hooks old' "$FAKE_LOG" | cut -d: -f1)
    [ "$stop" -lt "$restore" ] && [ "$restore" -lt "$back" ]
    [[ "$output" == *"rolled back"* ]]
    ! grep -q 'app-snapshot app prune' "$FAKE_LOG"
}

@test "a failed restore does not start the old release on the migrated databases" {
    snapshots
    FAKE_DEPLOY_FAIL=1 FAKE_SSH_NAMES='app-web-abc123\n' FAKE_SSH_FAIL='app-snapshot app restore' run "$script"
    [ "$status" -eq 1 ]
    ! grep -q 'rollback' "$FAKE_LOG"
    [[ "$output" == *"ROLLBACK TO old FAILED"* ]]
}

@test "a failed first Kamal release leaves the databases alone" {
    snapshots
    FAKE_SSH_OUTPUT= FAKE_DEPLOY_FAIL=1 run "$script"
    [ "$status" -eq 1 ]
    grep -q 'app-snapshot app snapshot initial 3' "$FAKE_LOG"
    ! grep -q 'app-snapshot app restore' "$FAKE_LOG"
    ! grep -q 'app stop' "$FAKE_LOG"
}

@test "a failed snapshot deploys nothing" {
    snapshots
    FAKE_SSH_FAIL='app-snapshot app snapshot' run "$script"
    [ "$status" -eq 1 ]
    ! grep -q 'deploy --skip-push' "$FAKE_LOG"
}

@test "restore-snapshot stops the app, restores that version's snapshot, then deploys it" {
    snapshots
    RESTORE_SNAPSHOT=true run "$script"
    [ "$status" -eq 0 ]
    stop=$(grep -n 'kamal:test app stop --version abc123' "$FAKE_LOG" | cut -d: -f1)
    restore=$(grep -n 'app-snapshot app restore abc123 3 /opt/app/data/main.db$' "$FAKE_LOG" | cut -d: -f1)
    dep=$(grep -n 'deploy --skip-push --version abc123' "$FAKE_LOG" | cut -d: -f1)
    [ "$stop" -lt "$restore" ] && [ "$restore" -lt "$dep" ]
    ! grep -q 'app-snapshot app snapshot' "$FAKE_LOG"
}

@test "snapshots on more than one host are refused" {
    snapshots
    FAKE_KAMAL_CONFIG=':hosts:\n- one\n- two\n:primary_host: one\n' run "$script"
    [ "$status" -eq 1 ]
    [[ "$output" == *"exactly one host"* ]]
    ! grep -q '^ssh ' "$FAKE_LOG"
}

@test "restore-snapshot without sqlite-dbs and relative paths are refused" {
    RESTORE_SNAPSHOT=true run "$script"
    [ "$status" -eq 1 ]
    SQLITE_DBS=data/main.db run "$script"
    [ "$status" -eq 1 ]
    [ ! -s "$FAKE_LOG" ]
}

line_of() {
    grep -n -- "$1" "$FAKE_LOG" | head -n 1 | cut -d: -f1
}

@test "the host deploy lock is held from the pull until the deploy and the snapshots are done" {
    snapshots
    run "$script"
    [ "$status" -eq 0 ]
    grep -q "^ssh -o UpdateHostKeys=no -o ServerAliveInterval=30 droplet flock --wait 600 /run/lock/kamal-deploy.lock " "$FAKE_LOG"
    lock=$(line_of ' flock ')
    pull=$(line_of ' build pull ')
    prune=$(line_of 'app-snapshot app prune')
    released=$(line_of 'lock released')
    [ "$lock" -lt "$pull" ] && [ "$pull" -lt "$prune" ] && [ "$prune" -lt "$released" ]
    grep -qx 'deployed=true' "$GITHUB_OUTPUT"
}

@test "the lock is released when the deploy fails" {
    FAKE_DEPLOY_FAIL=1 run "$script"
    [ "$status" -ne 0 ]
    grep -qx 'lock released' "$FAKE_LOG"
}

@test "a lock that stays busy past the timeout deploys nothing" {
    HOST_LOCK_TIMEOUT=60 FAKE_LOCK_BUSY=1 run "$script"
    [ "$status" -eq 1 ]
    [[ "$output" == *"could not take the deploy lock of droplet within 60s"* ]]
    grep -q 'flock --wait 60 ' "$FAKE_LOG"
    ! grep -q ' build pull ' "$FAKE_LOG"
}

@test "every host of the config is locked once" {
    FAKE_KAMAL_CONFIG=':hosts:\n- two\n- one\n- two\n:primary_host: one\n' run "$script"
    [ "$status" -eq 0 ]
    [ "$(grep -c ' one flock ' "$FAKE_LOG")" -eq 1 ]
    [ "$(grep -c ' two flock ' "$FAKE_LOG")" -eq 1 ]
    [ "$(grep -c 'lock released' "$FAKE_LOG")" -eq 2 ]
}

@test "a malformed lock timeout is refused" {
    HOST_LOCK_TIMEOUT=soon run "$script"
    [ "$status" -eq 1 ]
    [ ! -s "$FAKE_LOG" ]
}

@test "the version already running is not deployed again" {
    snapshots
    FAKE_KAMAL_VERSIONS='abc123\n\n' run "$script"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Already deployed: abc123 is running"* ]]
    grep -qx 'deployed=false' "$GITHUB_OUTPUT"
    grep -q 'app version --quiet' "$FAKE_LOG"
    ! grep -q ' flock ' "$FAKE_LOG"
    ! grep -q ' build pull ' "$FAKE_LOG"
    ! grep -q 'app-snapshot' "$FAKE_LOG"
}

@test "restore-snapshot redeploys the running version" {
    snapshots
    RESTORE_SNAPSHOT=true FAKE_KAMAL_VERSIONS='abc123\n' run "$script"
    [ "$status" -eq 0 ]
    grep -q 'deploy --skip-push --version abc123' "$FAKE_LOG"
}

@test "a version running on only some hosts is deployed" {
    FAKE_KAMAL_CONFIG=':hosts:\n- one\n- two\n' FAKE_KAMAL_VERSIONS='abc123\n\n\n' run "$script"
    [ "$status" -eq 0 ]
    grep -q 'deploy --skip-push --version abc123' "$FAKE_LOG"
}

commit() {
    mkdir -p "$(dirname "$1")"
    echo "$RANDOM" >>"$1"
    git add -A
    git -c user.name=t -c user.email=t@example.com commit -qm "change $1"
    git rev-parse HEAD
}

with_history() {
    git init -q
    commit src/app.ts >/dev/null
    running=$(commit Dockerfile)
    export FAKE_KAMAL_VERSIONS="$running\n"
    unset DEPLOY_PATHS
}

@test "a release that changes nothing under the deploy paths is not deployed" {
    with_history
    commit .github/workflows/deploy.yml >/dev/null
    commit README.md >/dev/null
    VERSION=$(commit docs/guide.txt) run "$script"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Already deployed: $running is running and nothing under the deploy paths changed"* ]]
    grep -qx 'deployed=false' "$GITHUB_OUTPUT"
    ! grep -q ' build pull ' "$FAKE_LOG"
}

@test "a change under the deploy paths is deployed" {
    with_history
    VERSION=$(commit src/app.ts) run "$script"
    [ "$status" -eq 0 ]
    grep -q ' deploy --skip-push ' "$FAKE_LOG"
}

@test "markdown below the root ships with the image and is deployed" {
    with_history
    VERSION=$(commit skills/standup/SKILL.md) run "$script"
    [ "$status" -eq 0 ]
    grep -q ' deploy --skip-push ' "$FAKE_LOG"
}

@test "deploy paths . deploys every new version" {
    with_history
    DEPLOY_PATHS=. VERSION=$(commit README.md) run "$script"
    [ "$status" -eq 0 ]
    grep -q ' deploy --skip-push ' "$FAKE_LOG"
}

@test "a running version the checkout cannot fetch is deployed over" {
    with_history
    FAKE_KAMAL_VERSIONS="$(printf 'f%.0s' {1..40})\n" VERSION=$(commit README.md) run "$script"
    [ "$status" -eq 0 ]
    grep -q ' deploy --skip-push ' "$FAKE_LOG"
}

@test "a running version missing from the shallow checkout is fetched with the token" {
    with_history
    VERSION=$(commit README.md)
    git clone -q --depth=1 "file://$PWD" "$BATS_TEST_TMPDIR/shallow"
    mkdir -p "$BATS_TEST_TMPDIR/shallow/config" "$BATS_TEST_TMPDIR/shallow/.kamal"
    cp config/deploy.yml "$BATS_TEST_TMPDIR/shallow/config/"
    : >"$BATS_TEST_TMPDIR/shallow/.kamal/secrets"
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    printf '#!/usr/bin/env bash\nprintf "git %%s\\n" "$*" >>"$FAKE_LOG"\nexec %s "$@"\n' "$(command -v git)" >"$BATS_TEST_TMPDIR/bin/git"
    chmod +x "$BATS_TEST_TMPDIR/bin/git"
    cd "$BATS_TEST_TMPDIR/shallow"
    PATH="$BATS_TEST_TMPDIR/bin:$PATH" GH_TOKEN=fixture-token run "$script"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Already deployed: $running is running"* ]]
    grep -q "^git -c http.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:fixture-token' | base64) fetch -q --depth=1 origin $running$" "$FAKE_LOG"
}

@test "a commit older than the running one is skipped" {
    old=$(printf 'b%.0s' {1..40})
    new=$(printf 'c%.0s' {1..40})
    GITHUB_REPOSITORY=owner/app FAKE_COMPARE_STATUS=behind FAKE_KAMAL_VERSIONS="$new\n" VERSION=$old run "$script"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Skipped: $old is an ancestor of the running $new"* ]]
    grep -qx 'deployed=false' "$GITHUB_OUTPUT"
    grep -q "compare/$new...$old" "$FAKE_LOG"
    ! grep -q ' build pull ' "$FAKE_LOG"
}

@test "a rollback deploys an older commit" {
    old=$(printf 'b%.0s' {1..40})
    new=$(printf 'c%.0s' {1..40})
    ALLOW_OLDER=true GITHUB_REPOSITORY=owner/app FAKE_COMPARE_STATUS=behind FAKE_KAMAL_VERSIONS="$new\n" VERSION=$old run "$script"
    [ "$status" -eq 0 ]
    grep -q " deploy --skip-push --version $old " "$FAKE_LOG"
}

@test "a newer commit is deployed, and an unknown order deploys too" {
    old=$(printf 'b%.0s' {1..40})
    new=$(printf 'c%.0s' {1..40})
    GITHUB_REPOSITORY=owner/app FAKE_COMPARE_STATUS=ahead FAKE_KAMAL_VERSIONS="$old\n" VERSION=$new run "$script"
    [ "$status" -eq 0 ]
    grep -q " deploy --skip-push --version $new " "$FAKE_LOG"
    : >"$FAKE_LOG"
    GITHUB_REPOSITORY=owner/app FAKE_KAMAL_VERSIONS="$old\n" VERSION=$new run "$script"
    [ "$status" -eq 0 ]
    grep -q " deploy --skip-push --version $new " "$FAKE_LOG"
}
