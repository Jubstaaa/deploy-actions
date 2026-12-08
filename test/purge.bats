#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../kamal/purge.sh"
    export CLOUDFLARE_ZONE_ID=$(printf 'a%.0s' {1..32}) CLOUDFLARE_PURGE_TOKEN=secret-token
    export PURGE_HOSTS='a.example.com b.example.com'
    export FAKE_CURL_OUTPUT='{"success":true,"errors":[],"result":{"id":"x"}}'
}

@test "purges exactly the given hosts of the zone" {
    run "$script"
    [ "$status" -eq 0 ]
    grep -q -- "--data {\"hosts\":\[\"a.example.com\",\"b.example.com\"\]} https://api.cloudflare.com/client/v4/zones/$CLOUDFLARE_ZONE_ID/purge_cache$" "$FAKE_LOG"
}

@test "the token travels on stdin, never in an argument" {
    run "$script"
    ! grep '^curl ' "$FAKE_LOG" | grep -q secret-token
    grep -qx 'stdin header = "Authorization: Bearer secret-token"' "$FAKE_LOG"
}

@test "an answer without success fails and shows Cloudflare's errors" {
    FAKE_CURL_OUTPUT='{"success":false,"errors":[{"code":10000,"message":"Authentication error"}]}' run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Authentication error"* ]]
    [[ "$output" == *"refused the purge"* ]]
}

@test "a failed request fails the job" {
    FAKE_CURL_OUTPUT='' FAKE_CURL_STATUS=7 run "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"purge request failed"* ]]
}

@test "an empty token is refused before any request" {
    CLOUDFLARE_PURGE_TOKEN= run "$script"
    [ "$status" -ne 0 ]
    [ ! -s "$FAKE_LOG" ]
}
