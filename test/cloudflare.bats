#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    export RUNNER_TEMP="$BATS_TEST_TMPDIR" GITHUB_OUTPUT="$BATS_TEST_TMPDIR/output"
    : >"$FAKE_LOG"
    : >"$GITHUB_OUTPUT"
    export RUNTIME=bun COMMAND=deploy CONFIG=
    script="$BATS_TEST_DIRNAME/../cloudflare/run-wrangler.sh"
}

@test "the version id comes from wrangler's output file" {
    run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'version=11111111-2222-3333-4444-555555555555' "$GITHUB_OUTPUT"
    grep -qx 'bunx <wrangler> <deploy>' "$FAKE_LOG"
}

@test "a versions upload entry is read too, and the command is split into words" {
    FAKE_ENTRY=version-upload COMMAND='versions upload' run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'bunx <wrangler> <versions> <upload>' "$FAKE_LOG"
    grep -qx 'version=11111111-2222-3333-4444-555555555555' "$GITHUB_OUTPUT"
}

@test "a wrangler without an output file is read from its log" {
    FAKE_WRANGLER=log run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'version=aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee' "$GITHUB_OUTPUT"
}

@test "no version in either source leaves the output empty" {
    FAKE_WRANGLER=none run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'version=' "$GITHUB_OUTPUT"
}

@test "a config path with a space stays one argument; node runs through npx" {
    RUNTIME=node CONFIG='my dir/wrangler.toml' run "$script"
    [ "$status" -eq 0 ]
    grep -qx 'npx <wrangler> <deploy> <-c> <my dir/wrangler.toml>' "$FAKE_LOG"
}

@test "an unknown runtime or command is refused before wrangler runs" {
    RUNTIME=deno run "$script"
    [ "$status" -eq 1 ]
    COMMAND='deploy --x' run "$script"
    [ "$status" -eq 1 ]
    [ ! -s "$FAKE_LOG" ]
}
