#!/usr/bin/env bash
set -euo pipefail

: "${IMAGE:?}" "${GITHUB_OUTPUT:?}"

tag=$(git rev-parse 'HEAD^{tree}')
exists=false
if docker buildx imagetools inspect "$IMAGE:$tag" >/dev/null 2>&1; then
    exists=true
fi
echo "tag=$tag" >>"$GITHUB_OUTPUT"
echo "exists=$exists" >>"$GITHUB_OUTPUT"
echo "$IMAGE:$tag exists: $exists"
