#!/usr/bin/env bash
# Publishes a built site through the forced command its deploy key is bound to
# (deploy-site in webgooh-stacks):
#   release.sh <host-alias> <source-dir> <release> <keep>
# prepare prints the live release, rsync uploads into the site's release directory
# (rrsync roots the path there) with unchanged files hard-linked to the live
# release, and activate switches the site to it atomically.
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
