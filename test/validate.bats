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

@test "require_uint allows zero, require_positive does not" {
    check require_uint keep 0
    [ "$status" -eq 0 ]
    check require_positive keep 0
    [ "$status" -eq 1 ]
    check require_positive keep 5
    [ "$status" -eq 0 ]
    check require_uint keep five
    [ "$status" -eq 1 ]
}

@test "require_bool takes exactly true or false" {
    check require_bool restore-snapshot true
    [ "$status" -eq 0 ]
    check require_bool restore-snapshot false
    [ "$status" -eq 0 ]
    check require_bool restore-snapshot yes
    [ "$status" -eq 1 ]
    check require_bool restore-snapshot ''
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
