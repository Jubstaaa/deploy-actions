#!/usr/bin/env bats


check() {
    run bash -c 'source "$1"; shift; "$@"' _ "$BATS_TEST_DIRNAME/../lib/validate.sh" "$@"
}

@test "require_name accepts plain names and refuses separators" {
    check require_name tag v1.2_3-rc
    [ "$status" -eq 0 ]
    check require_name tag 'a/b'
    [ "$status" -eq 1 ]
    [[ "$output" == "::error::tag must match"* ]]
    check require_name tag ''
    [ "$status" -eq 1 ]
}

@test "require_ssh_target accepts hostnames, IPs and login names and refuses injected lines" {
    check require_ssh_target deploy.example.com deploy
    [ "$status" -eq 0 ]
    check require_ssh_target 203.0.113.7 root
    [ "$status" -eq 0 ]
    check require_ssh_target 2001:db8::1 deploy
    [ "$status" -eq 0 ]
    check require_ssh_target $'example.com\n  ProxyCommand sh' deploy
    [ "$status" -eq 1 ]
    check require_ssh_target example.com 'deploy evil'
    [ "$status" -eq 1 ]
}

@test "require_digest_or_empty accepts empty and a sha256 digest only" {
    check require_digest_or_empty image-digest ''
    [ "$status" -eq 0 ]
    check require_digest_or_empty image-digest "sha256:$(printf 'a%.0s' {1..64})"
    [ "$status" -eq 0 ]
    check require_digest_or_empty image-digest sha256:abc
    [ "$status" -eq 1 ]
}

@test "require_purge_or_none skips when every purge input is empty" {
    check require_purge_or_none '' '' ''
    [ "$status" -eq 0 ]
}

@test "require_purge_or_none skips when only the shared token is set" {
    check require_purge_or_none '' '' token
    [ "$status" -eq 0 ]
}

@test "require_purge_or_none refuses a partial purge so a missing secret never skips it silently" {
    zone=$(printf 'a%.0s' {1..32})
    check require_purge_or_none "$zone" 'site.example.com' ''
    [ "$status" -eq 1 ]
    [[ "$output" == *"together"* ]]
    check require_purge_or_none '' 'site.example.com' token
    [ "$status" -eq 1 ]
}

@test "require_purge_or_none checks the zone id and every hostname" {
    zone=$(printf 'a%.0s' {1..32})
    check require_purge_or_none "$zone" 'a.example.com b.example.org' token
    [ "$status" -eq 0 ]
    check require_purge_or_none zone 'a.example.com' token
    [ "$status" -eq 1 ]
    [[ "$output" == *"zone id"* ]]
    check require_purge_or_none "$zone" 'a.example.com https://b.example.org/' token
    [ "$status" -eq 1 ]
    [[ "$output" == *"hostname"* ]]
}
