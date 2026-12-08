#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../deploy-alert/alert.sh"
    export RUN_URL=https://github.com/owner/app/actions/runs/42 GITHUB_SHA=abc123
    export MESSAGE='Production may be down.'
}

@test "a failure without an open alert opens one" {
    RESULT=failure run "$script"
    [ "$status" -eq 0 ]
    grep -q '^gh <label> <create> <deploy-failure> <--force>' "$FAKE_LOG"
    grep -qx 'gh <issue> <create> <--title> <Production deploy failed> <--body> <Run: https://github.com/owner/app/actions/runs/42 (commit abc123). Production may be down.> <--label> <deploy-failure>' "$FAKE_LOG"
    ! grep -q '<comment>' "$FAKE_LOG"
}

@test "a failure with an open alert comments on it" {
    FAKE_OPEN_ALERTS=7 RESULT=failure run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'gh <issue> <comment> <7> <--body> <Run: https://github.com/owner/app/actions/runs/42 (commit abc123). Production may be down.>' "$FAKE_LOG"
    ! grep -q '<issue> <create>' "$FAKE_LOG"
}

@test "only alerts the workflow token opened are looked up" {
    RESULT=failure run "$script"
    grep -q '^gh <issue> <list> <--state> <open> <--author> <app/github-actions> <--label> <deploy-failure>' "$FAKE_LOG"
    grep -q 'select(.author.is_bot and .author.login == "app/github-actions")' "$FAKE_LOG"
}

@test "a success closes every open alert with a link to the run" {
    FAKE_OPEN_ALERTS=$'7\n9' RESULT=success run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'gh <issue> <close> <7> <--reason> <completed> <--comment> <Resolved: https://github.com/owner/app/actions/runs/42 (commit abc123) succeeded.>' "$FAKE_LOG"
    grep -q '^gh <issue> <close> <9>' "$FAKE_LOG"
    ! grep -q '<label> <create>' "$FAKE_LOG"
}

@test "a success without an open alert closes nothing" {
    RESULT=success run "$script"
    [ "$status" -eq 0 ]
    ! grep -q '<close>' "$FAKE_LOG"
}

@test "a cancelled or skipped deploy changes nothing" {
    for result in cancelled skipped; do
        RESULT=$result run "$script"
        [ "$status" -eq 0 ]
    done
    [ ! -s "$FAKE_LOG" ]
}

@test "an unknown result is refused" {
    RESULT=succeeded run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"result must be success, failure, cancelled or skipped"* ]]
    [ ! -s "$FAKE_LOG" ]
}

@test "another title and label track another workflow" {
    TITLE='CI failed on main' LABEL=ci-failure RESULT=failure run "$script"
    [ "$status" -eq 0 ]
    grep -q '^gh <label> <create> <ci-failure> <--force>' "$FAKE_LOG"
    grep -q '^gh <issue> <list> .*<--label> <ci-failure> <--search> <"CI failed on main" in:title>' "$FAKE_LOG"
    grep -q '^gh <issue> <create> <--title> <CI failed on main> .*<--label> <ci-failure>$' "$FAKE_LOG"
}
