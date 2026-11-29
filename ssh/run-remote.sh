#!/usr/bin/env bash
# Runs a local script on the host over SSH:
#   run-remote.sh <host-alias> <script> [argument...]
# REMOTE_ENV names variables (space separated) handed to the script as environment;
# REMOTE_SECRETS names variables sent over stdin instead, so they never appear in a
# process list on either side. Every value is shell-quoted for the remote shell.
set -euo pipefail

host="${1:?host alias}"
script="${2:?script path}"
shift 2

assignments=""
for name in ${REMOTE_ENV:-}; do
    printf -v one '%s=%q ' "$name" "${!name-}"
    assignments+="$one"
done

reads=""
secrets=()
for name in ${REMOTE_SECRETS:-}; do
    reads+="read -r $name; export $name; "
    secrets+=("${!name-}")
done

printf -v args '%q ' "$@"
printf -v command 'env %sbash -c '\''%sexec bash -s -- "$@"'\'' _ %s' "$assignments" "$reads" "$args"

{
    ((${#secrets[@]} == 0)) || printf '%s\n' "${secrets[@]}"
    cat "$script"
} | ssh "$host" "$command"
