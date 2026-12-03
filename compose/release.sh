#!/usr/bin/env bash
# Asks the host to release one image tag, through the forced command its deploy key
# is bound to (deploy-app in webgooh-stacks):
#   release.sh <host-alias> <tag> <digest or empty> <restore-snapshot true|false>
# With REGISTRY_USER set, REGISTRY_USER and REGISTRY_TOKEN go on stdin, never in an
# argument, so they cannot be read out of a process list on either side.
set -euo pipefail

host="$1"
command="release $2 ${3:--}"
[[ "$4" == true ]] && command+=" restore"

if [[ -n "${REGISTRY_USER:-}" ]]; then
    [[ -n "${REGISTRY_TOKEN:-}" ]] || { echo "::error::registry-user is set but the token is empty"; exit 1; }
    printf '%s\n%s\n' "$REGISTRY_USER" "$REGISTRY_TOKEN" | ssh "$host" "$command"
else
    ssh "$host" "$command" </dev/null
fi
