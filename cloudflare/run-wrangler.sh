#!/usr/bin/env bash
# Runs wrangler through bunx or npx and reports the version id it created.
# Reads RUNTIME (bun|node), COMMAND (deploy|versions upload), CONFIG, and the
# GITHUB_OUTPUT and RUNNER_TEMP of the job. The id comes from wrangler's output file
# (WRANGLER_OUTPUT_FILE_PATH, one JSON entry per line); a wrangler that does not
# write one is read from its log instead.
set -euo pipefail

: "${RUNNER_TEMP:?}" "${GITHUB_OUTPUT:?}"

case "${RUNTIME:-}" in
bun) runner=bunx ;;
node) runner=npx ;;
*)
    echo "::error::runtime must be bun or node, got '${RUNTIME:-}'"
    exit 1
    ;;
esac
case "${COMMAND:-}" in
deploy) command=(deploy) ;;
'versions upload') command=(versions upload) ;;
*)
    echo "::error::command must be deploy or 'versions upload', got '${COMMAND:-}'"
    exit 1
    ;;
esac

args=()
[[ -z "${CONFIG:-}" ]] || args=(-c "$CONFIG")

log="$RUNNER_TEMP/wrangler.log"
output_file="$RUNNER_TEMP/wrangler-output.ndjson"
: >"$output_file"
WRANGLER_OUTPUT_FILE_PATH="$output_file" "$runner" wrangler "${command[@]}" "${args[@]}" | tee "$log"

version=""
if command -v jq >/dev/null; then
    version=$(jq -r 'select(.type == "deploy" or .type == "version-upload") | .version_id // empty' "$output_file" | tail -n 1)
fi
if [[ -z "$version" ]]; then
    version=$(grep -oE 'Version ID: *[0-9a-f-]{36}' "$log" | tail -n 1 | grep -oE '[0-9a-f-]{36}' || true)
fi
echo "version=$version" >>"$GITHUB_OUTPUT"
