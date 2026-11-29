#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_TMPDIR/probe.sh"
    cat >"$script" <<'S'
printf 'args=%s\n' "$*"
printf 'count=%s\n' "$#"
printf 'plain=%s\n' "${PLAIN-unset}"
printf 'secret=%s\n' "${SECRET-unset}"
S
    run_remote="$BATS_TEST_DIRNAME/../ssh/run-remote.sh"
}

@test "arguments reach the script one by one, spaces and quotes intact" {
    run "$run_remote" droplet "$script" 'a b' "it's" '$HOME'
    [ "$status" -eq 0 ]
    [[ "$output" == *"count=3"* ]]
    [[ "$output" == *"args=a b it's \$HOME"* ]]
    grep -qx 'ssh droplet' "$FAKE_LOG"
}

@test "REMOTE_ENV variables arrive as environment, values quoted" {
    PLAIN='x y; echo pwned' REMOTE_ENV=PLAIN run "$run_remote" droplet "$script"
    [ "$status" -eq 0 ]
    [[ "$output" == *"plain=x y; echo pwned"* ]]
    [[ "$output" != *"pwned"$'\n'"pwned"* ]]
}

@test "REMOTE_SECRETS travel over stdin and stay out of the command line" {
    SECRET=s3cret REMOTE_SECRETS=SECRET run "$run_remote" droplet "$script"
    [ "$status" -eq 0 ]
    [[ "$output" == *"secret=s3cret"* ]]
    run cat "$FAKE_LOG"
    [[ "$output" != *s3cret* ]]
}

@test "a missing host alias is refused" {
    run "$run_remote"
    [ "$status" -ne 0 ]
}
