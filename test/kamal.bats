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
    export FAKE_KAMAL_CONFIG=':roles:\n- web\n:hosts:\n- droplet\n:primary_host: droplet\n'
    export FAKE_SSH_OUTPUT=ghcr.io/owner/app:old
}

@test "without sqlite-dbs nothing touches the host" {
    run "$script"
    [ "$status" -eq 0 ]
    ! grep -q '^ssh ' "$FAKE_LOG"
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
