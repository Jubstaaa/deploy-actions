#!/usr/bin/env bash
set -euo pipefail

fail() {
    echo "::error::$*"
    exit 1
}

[[ -n "${EXPO_TOKEN:-}" ]] || fail "expo-token is empty"
platform=${PLATFORM:-ios}
profile=${PROFILE:-production}
submit=${AUTO_SUBMIT:-true}
[[ "$platform" =~ ^(ios|android|all)$ ]] || fail "platform must be ios, android or all, got '$platform'"
[[ "$submit" == true || "$submit" == false ]] || fail "auto-submit must be true or false"

args=(build --platform "$platform" --profile "$profile" --non-interactive --no-wait)
[[ "$submit" == true ]] && args+=(--auto-submit)
eas "${args[@]}"
