#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../kamal/deploy.sh"
    export HOME="$BATS_TEST_TMPDIR/home"
    mkdir -p "$HOME/.ssh" "$BATS_TEST_TMPDIR/repo/config" "$BATS_TEST_TMPDIR/repo/.kamal"
    : >"$HOME/.ssh/config"
    : >"$BATS_TEST_TMPDIR/repo/config/deploy.yml"
    : >"$BATS_TEST_TMPDIR/repo/.kamal/secrets"
    cd "$BATS_TEST_TMPDIR/repo"
    export VERSION=abc123 CONFIG_FILE=config/deploy.yml KAMAL_IMAGE=kamal:test KAMAL_REGISTRY_PASSWORD=token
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
