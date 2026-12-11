#!/usr/bin/env bash
set -euo pipefail

: "${SSH_HOST:?}" "${SSH_USER:?}" "${SSH_KEY:?}" "${SSH_ALIAS:?}"
: "${KNOWN_HOSTS:?known-hosts is empty: pin the host key in a secret first}"
# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/../lib/validate.sh"
require_ssh_target "$SSH_HOST" "$SSH_USER"
require_name alias "$SSH_ALIAS"

install -m 700 -d ~/.ssh
key_file=~/.ssh/id_"$SSH_ALIAS"
printf '%s\n' "$SSH_KEY" >"$key_file"
chmod 600 "$key_file"
printf '%s\n' "$KNOWN_HOSTS" | awk -v alias="$SSH_ALIAS" 'NF >= 3 && $1 !~ /^#/ { $1 = alias; print }' >>~/.ssh/known_hosts
cat >>~/.ssh/config <<CONFIG
Host $SSH_ALIAS
  HostName $SSH_HOST
  User $SSH_USER
  IdentityFile $key_file
  IdentitiesOnly yes
  HostKeyAlias $SSH_ALIAS
  StrictHostKeyChecking yes
  ConnectTimeout 15
CONFIG
