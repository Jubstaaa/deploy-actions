#!/usr/bin/env bats

@test "every repository is in exactly one sync group, since all groups share one branch" {
    run bash -c "grep -E '^ +- Jubstaaa/' sync/files-sync-config.yaml | sort | uniq -d"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}
