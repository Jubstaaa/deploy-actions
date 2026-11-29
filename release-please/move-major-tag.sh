#!/usr/bin/env bash
# Points the major tag (v1) at the release commit through the API, creating it the
# first time. Reads GH_TOKEN, REPO, MAJOR and SHA.
set -euo pipefail

: "${GH_TOKEN:?}" "${REPO:?}" "${MAJOR:?}" "${SHA:?}"
[[ "$MAJOR" =~ ^[0-9]+$ ]] || {
    echo "::error::major must be a whole number, got '$MAJOR'"
    exit 1
}

if error=$(gh api -X PATCH "repos/$REPO/git/refs/tags/v$MAJOR" -f sha="$SHA" -F force=true 2>&1 >/dev/null); then
    echo "moved v$MAJOR to $SHA"
    exit 0
fi
if [[ "$error" != *"HTTP 404"* ]]; then
    echo "::error::could not move v$MAJOR: $error"
    exit 1
fi
gh api -X POST "repos/$REPO/git/refs" -f ref="refs/tags/v$MAJOR" -f sha="$SHA" >/dev/null
echo "created v$MAJOR at $SHA"
