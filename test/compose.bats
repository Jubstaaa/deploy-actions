#!/usr/bin/env bats
# compose/release.sh: what reaches the host's forced command.

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../compose/release.sh"
    digest=sha256:$(printf 'a%.0s' {1..64})
}

@test "a tag release sends only the tag" {
    run "$script" droplet abc123 '' false
    [ "$status" -eq 0 ]
    grep -qx "ssh droplet release abc123 -" "$FAKE_LOG"
    ! grep -q '^stdin' "$FAKE_LOG"
}

@test "a digest and a snapshot restore are passed on" {
    run "$script" droplet abc123 "$digest" true
    grep -qx "ssh droplet release abc123 $digest restore" "$FAKE_LOG"
}

@test "registry credentials travel on stdin, never in the command" {
    REGISTRY_USER=octocat REGISTRY_TOKEN=secret-token run "$script" droplet abc123 '' false
    [ "$status" -eq 0 ]
    grep -qx "ssh droplet release abc123 -" "$FAKE_LOG"
    grep -qx "stdin octocat|secret-token" "$FAKE_LOG"
}

@test "a registry user without a token is refused" {
    REGISTRY_USER=octocat REGISTRY_TOKEN= run "$script" droplet abc123 '' false
    [ "$status" -ne 0 ]
    ! grep -q '^ssh' "$FAKE_LOG"
}
