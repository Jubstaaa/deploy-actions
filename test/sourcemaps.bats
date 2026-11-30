#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    export SENTRY_URL=https://glitchtip.example.com SENTRY_ORG=my-org SENTRY_PROJECT=web SENTRY_AUTH_TOKEN=secret
    export RELEASE=abc123 DIST_DIR="$BATS_TEST_TMPDIR/dist"
    mkdir "$DIST_DIR"
    touch "$DIST_DIR/app.js" "$DIST_DIR/app.js.map"
    script="$BATS_TEST_DIRNAME/../sourcemaps/upload.sh"
}

@test "creates the release, injects debug ids, uploads and finalizes in that order" {
    run "$script"
    [ "$status" -eq 0 ]
    [ "$(cat "$FAKE_LOG")" = "glitchtip-cli <releases> <new> <abc123>
glitchtip-cli <sourcemaps> <inject> <$DIST_DIR>
glitchtip-cli <sourcemaps> <upload> <$DIST_DIR> <--release> <abc123>
glitchtip-cli <releases> <finalize> <abc123>" ]
}

@test "the token never reaches an argument" {
    run "$script"
    ! grep -q secret "$FAKE_LOG"
}

@test "a build without .map files fails before the server is called" {
    rm "$DIST_DIR/app.js.map"
    run "$script"
    [ "$status" -eq 1 ]
    [[ "$output" == *'no .map file'* ]]
    [ ! -s "$FAKE_LOG" ]
}

@test "a missing dist directory fails" {
    DIST_DIR="$BATS_TEST_TMPDIR/nope" run "$script"
    [ "$status" -eq 1 ]
    [[ "$output" == *'is not a directory'* ]]
}

@test "a url without a scheme fails" {
    SENTRY_URL=glitchtip.example.com run "$script"
    [ "$status" -eq 1 ]
    [[ "$output" == *'url must start with'* ]]
}

@test "a release name with a space fails" {
    RELEASE='1 0' run "$script"
    [ "$status" -eq 1 ]
}
