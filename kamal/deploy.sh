#!/usr/bin/env bash
set -euo pipefail

fail() {
    echo "::error::$*"
    exit 1
}

: "${VERSION:?}" "${CONFIG_FILE:?}" "${KAMAL_IMAGE:?}"
[[ -n "${KAMAL_REGISTRY_PASSWORD:-}" ]] || fail "registry-password is empty"
[[ -f "$HOME/.ssh/config" ]] || fail "no ~/.ssh/config: run the ssh action first"
[[ -f "$CONFIG_FILE" ]] || fail "no Kamal config at $CONFIG_FILE"
[[ -f .kamal/secrets ]] || fail "no .kamal/secrets: it must hold KAMAL_REGISTRY_PASSWORD=\$KAMAL_REGISTRY_PASSWORD"

exec docker run --rm \
    --env KAMAL_REGISTRY_PASSWORD \
    --env HOME \
    --volume "$HOME/.ssh:$HOME/.ssh:ro" \
    --volume "$PWD:/workdir" \
    "$KAMAL_IMAGE" \
    deploy --skip-push --version "$VERSION" --config-file "$CONFIG_FILE"
