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
    export IMAGE_DIGEST=sha256:$(printf 'a%.0s' {1..64})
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
