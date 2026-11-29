#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    export GH_TOKEN=t REPO=me/action MAJOR=2 SHA=abc123
    script="$BATS_TEST_DIRNAME/../release-please/move-major-tag.sh"
}

@test "an existing major tag is force-moved to the release commit" {
    run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'gh <api> <-X> <PATCH> <repos/me/action/git/refs/tags/v2> <-f> <sha=abc123> <-F> <force=true>' "$FAKE_LOG"
    [ "$(wc -l <"$FAKE_LOG")" -eq 1 ]
}

@test "a missing major tag is created" {
    FAKE_PATCH=missing run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'gh <api> <-X> <POST> <repos/me/action/git/refs> <-f> <ref=refs/tags/v2> <-f> <sha=abc123>' "$FAKE_LOG"
}

@test "any other API failure fails the step without creating a tag" {
    FAKE_PATCH=denied run "$script"
    [ "$status" -eq 1 ]
    [[ "$output" == *"HTTP 403"* ]]
    ! grep -q POST "$FAKE_LOG"
}

@test "a non-numeric major is refused" {
    MAJOR=v2 run "$script"
    [ "$status" -eq 1 ]
    [ ! -s "$FAKE_LOG" ]
}
