#!/usr/bin/env bash
set -euo pipefail

host="$1"
source_dir="$2"
release="$3"
keep="$4"

live=$(ssh "$host" prepare "$release" </dev/null)
link_dest=()
[[ -n "$live" ]] && link_dest=(--link-dest="/$live")
rsync -rlpgoD --checksum --delete "${link_dest[@]}" "$source_dir/" "$host:$release/"
ssh "$host" activate "$release" "$keep" </dev/null
