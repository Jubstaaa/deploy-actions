#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../host-lock/run.sh"
    export HOST=droplet SCRIPT=$'cd /opt/stack\ndocker compose up -d'
}

@test "runs the script on the host under the shared deploy lock" {
    run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'ssh -o UpdateHostKeys=no -o ServerAliveInterval=30 droplet flock --wait 600 /run/lock/kamal-deploy.lock sh -s' "$FAKE_LOG"
    grep -qx 'stdin cd /opt/stack|docker compose up -d' "$FAKE_LOG"
}

@test "the lock wait is configurable and checked" {
    TIMEOUT=30 run "$script"
    grep -q 'flock --wait 30 ' "$FAKE_LOG"
    TIMEOUT=soon run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"timeout must be a whole number"* ]]
}

@test "a host alias with shell characters is refused" {
    HOST='droplet;rm' run "$script"
    [ "$status" -ne 0 ]
    [ ! -s "$FAKE_LOG" ]
}
