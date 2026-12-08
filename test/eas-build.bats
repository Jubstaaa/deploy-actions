#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../eas-build/build.sh"
    export EXPO_TOKEN=token
}

@test "starts a production iOS build that submits itself and does not wait" {
    run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'eas build --platform ios --profile production --non-interactive --no-wait --auto-submit' "$FAKE_LOG"
}

@test "auto-submit false only builds" {
    AUTO_SUBMIT=false PROFILE=preview run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'eas build --platform ios --profile preview --non-interactive --no-wait' "$FAKE_LOG"
}

@test "the token never appears in an argument" {
    run "$script"
    ! grep -q token "$FAKE_LOG"
}

@test "an empty token is refused before eas runs" {
    EXPO_TOKEN= run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"expo-token is empty"* ]]
    [ ! -s "$FAKE_LOG" ]
}

@test "an unknown platform is refused" {
    PLATFORM=web run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"platform must be"* ]]
}
