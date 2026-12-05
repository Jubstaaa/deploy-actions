#!/usr/bin/env bash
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
