#!/usr/bin/env bash
set -euo pipefail

fail() {
    echo "::error::$*"
    exit 1
}

: "${VERSION:?}" "${CONFIG_FILE:?}" "${KAMAL_IMAGE:?}" "${IMAGE:?}" "${IMAGE_DIGEST:?}"
[[ -n "${KAMAL_REGISTRY_PASSWORD:-}" ]] || fail "registry-password is empty"
[[ -f "$HOME/.ssh/config" ]] || fail "no ~/.ssh/config: run the ssh action first"
[[ -f "$CONFIG_FILE" ]] || fail "no Kamal config at $CONFIG_FILE"
[[ -f .kamal/secrets ]] || fail "no .kamal/secrets: it must hold KAMAL_REGISTRY_PASSWORD=\$KAMAL_REGISTRY_PASSWORD"
grep -q 'KAMAL_HOOKS_PATH' "$CONFIG_FILE" ||
    fail "$CONFIG_FILE must set hooks_path: <%= ENV.fetch(\"KAMAL_HOOKS_PATH\", \".kamal/hooks\") %> so the digest check runs"

hooks=$(cd "$(dirname "$0")/hooks" && pwd)

exec docker run --rm \
    --user "$(id -u):$(id -g)" \
    --volume /etc/passwd:/etc/passwd:ro \
    --volume /etc/group:/etc/group:ro \
    --env KAMAL_REGISTRY_PASSWORD \
    --env HOME \
    --env KAMAL_HOOKS_PATH=/kamal-hooks \
    --env KAMAL_IMAGE_NAME="$IMAGE" \
    --env KAMAL_IMAGE_DIGEST="$IMAGE_DIGEST" \
    --volume "$HOME/.ssh:$HOME/.ssh:ro" \
    --volume "$hooks:/kamal-hooks:ro" \
    --volume "$PWD:/workdir" \
    "$KAMAL_IMAGE" \
    deploy --skip-push --version "$VERSION" --config-file "$CONFIG_FILE"
