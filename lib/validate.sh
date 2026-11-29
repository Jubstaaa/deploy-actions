#!/usr/bin/env bash
# Input validation shared by the actions; sourced on the runner, never sent to a host.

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
