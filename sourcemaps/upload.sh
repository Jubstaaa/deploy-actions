#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/../lib/validate.sh"

: "${SENTRY_URL:?}" "${SENTRY_ORG:?}" "${SENTRY_PROJECT:?}" "${SENTRY_AUTH_TOKEN:?}" "${RELEASE:?}" "${DIST_DIR:?}"

[[ "$SENTRY_URL" =~ ^https?://[^[:space:]]+$ ]] || fail "url must start with http:// or https://, got '$SENTRY_URL'"
require_name org "$SENTRY_ORG"
require_name project "$SENTRY_PROJECT"
[[ "$RELEASE" =~ ^[A-Za-z0-9._+-]+$ ]] || fail "release must match [A-Za-z0-9._+-]+, got '$RELEASE'"
[[ -d "$DIST_DIR" ]] || fail "dist-dir '$DIST_DIR' is not a directory"
[[ -n "$(find "$DIST_DIR" -name '*.map' -print -quit)" ]] || fail "no .map file under '$DIST_DIR': build with source maps enabled"

glitchtip-cli releases new "$RELEASE"
glitchtip-cli sourcemaps inject "$DIST_DIR"
glitchtip-cli sourcemaps upload "$DIST_DIR" --release "$RELEASE"
glitchtip-cli releases finalize "$RELEASE"
