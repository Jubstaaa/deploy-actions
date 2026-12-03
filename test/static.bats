#!/usr/bin/env bats
# static/release.sh: prepare, upload and activate through the host's forced command.

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../static/release.sh"
}

@test "the upload hard-links against the live release" {
    FAKE_SSH_OUTPUT=r1 run "$script" droplet out r2 5
    [ "$status" -eq 0 ]
    [ "$(sed -n 1p "$FAKE_LOG")" = "ssh droplet prepare r2" ]
    [ "$(sed -n 2p "$FAKE_LOG")" = "rsync -rlpgoD --checksum --delete --link-dest=/r1 out/ droplet:r2/" ]
    [ "$(sed -n 3p "$FAKE_LOG")" = "ssh droplet activate r2 5" ]
}

@test "the first release has nothing to link against" {
    run "$script" droplet out r1 5
    [ "$status" -eq 0 ]
    grep -qx "rsync -rlpgoD --checksum --delete out/ droplet:r1/" "$FAKE_LOG"
}
