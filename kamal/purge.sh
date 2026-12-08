#!/usr/bin/env bash
set -euo pipefail

fail() {
    echo "::error::$*"
    exit 1
}

: "${CLOUDFLARE_ZONE_ID:?}" "${PURGE_HOSTS:?}"
[[ -n "${CLOUDFLARE_PURGE_TOKEN:-}" ]] || fail "cloudflare-purge-token is empty"
read -r -a hosts <<<"$PURGE_HOSTS" || true

body=$(jq -nc '{hosts: $ARGS.positional}' --args "${hosts[@]}")
response=$(printf 'header = "Authorization: Bearer %s"\n' "$CLOUDFLARE_PURGE_TOKEN" |
    curl -sS --retry 3 --retry-all-errors --retry-delay 2 --max-time 30 -K - \
        -H 'Content-Type: application/json' --data "$body" \
        "https://api.cloudflare.com/client/v4/zones/$CLOUDFLARE_ZONE_ID/purge_cache") ||
    fail "the deploy succeeded but the Cloudflare purge request failed; re-run this job to purge ${hosts[*]}"

if [[ $(jq -r '.success' <<<"$response" 2>/dev/null) != true ]]; then
    echo "$response" | jq -c '.errors' 2>/dev/null || true
    fail "the deploy succeeded but Cloudflare refused the purge of ${hosts[*]}; re-run this job"
fi
echo "purged the Cloudflare cache of ${hosts[*]}"
