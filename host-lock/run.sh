#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(dirname "$0")/../lib/validate.sh"
# shellcheck disable=SC1091
source "$(dirname "$0")/../lib/host-lock.sh"

: "${HOST:?}" "${SCRIPT:?}"
require_name host "$HOST"
[[ "${TIMEOUT:-600}" =~ ^[1-9][0-9]*$ ]] || fail "timeout must be a whole number of seconds, got '${TIMEOUT:-}'"

echo "waiting for the deploy lock of $HOST (up to ${TIMEOUT:-600}s while another deploy runs)"
ssh -o UpdateHostKeys=no -o ServerAliveInterval=30 "$HOST" "flock --wait ${TIMEOUT:-600} $HOST_LOCK sh -s" <<<"$SCRIPT"
