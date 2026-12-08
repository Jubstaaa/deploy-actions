#!/usr/bin/env bash

fail() {
    echo "::error::$*"
    exit 1
}

require_name() {
    [[ "$2" =~ ^[A-Za-z0-9._-]+$ ]] || fail "$1 must match [A-Za-z0-9._-]+, got '$2'"
}

require_uint() {
    [[ "$2" =~ ^[0-9]+$ ]] || fail "$1 must be a whole number, got '$2'"
}

require_positive() {
    [[ "$2" =~ ^[1-9][0-9]*$ ]] || fail "$1 must be a whole number of at least 1, got '$2'"
}

require_bool() {
    [[ "$2" == true || "$2" == false ]] || fail "$1 must be true or false, got '$2'"
}

require_digest_or_empty() {
    [[ -z "$2" || "$2" =~ ^sha256:[0-9a-f]{64}$ ]] || fail "$1 must be sha256:<64 hex characters>, got '$2'"
}

require_zone_id() {
    [[ "$2" =~ ^[0-9a-f]{32}$ ]] || fail "$1 must be a Cloudflare zone id (32 hex characters), got '$2'"
}

require_hostname() {
    [[ "$2" =~ ^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$ ]] || fail "$1 must be a lowercase hostname, got '$2'"
}

require_purge_or_none() {
    [[ -z "$1$2$3" ]] && return 0
    [[ -n "$1" && -n "$2" && -n "$3" ]] ||
        fail "purging needs cloudflare-zone-id, cloudflare-purge-hosts and cloudflare-purge-token together"
    require_zone_id cloudflare-zone-id "$1"
    local host
    for host in $2; do require_hostname cloudflare-purge-hosts "$host"; done
}
