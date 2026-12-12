#!/usr/bin/env bash
set -euo pipefail

: "${IMAGE:?}" "${GITHUB_REPOSITORY:?}" "${GITHUB_OUTPUT:?}"

paths=()
while IFS= read -r path; do
    [[ -z "$path" ]] || paths+=("$path")
done <<<"${DEPLOY_PATHS:-$(cat "$(dirname "$0")/../lib/deploy-paths")}"

head=$(git rev-parse HEAD)
tree=$(git rev-parse 'HEAD^{tree}')
content=$(git ls-files -s -- "${paths[@]}" | git hash-object --stdin)
signers="^https://github\\.com/(${GITHUB_REPOSITORY//./\\.}/\\.github/workflows/|Jubstaaa/deploy-actions/\\.github/workflows/(kamal-deploy|image)\\.yml@)"
tag=${TAG:-$content}
found=false

fetch() {
    git cat-file -e "$1^{commit}" 2>/dev/null && return 0
    if [[ -n "${GH_TOKEN:-}" ]]; then
        git -c "http.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')" fetch -q --depth=1 origin "$1" 2>/dev/null
    else
        git fetch -q --depth=1 origin "$1" 2>/dev/null
    fi
}

trusted() {
    local sha=$1 status
    [[ "$(gh api "repos/$GITHUB_REPOSITORY/git/commits/$sha" --jq .tree.sha)" == "$tree" ]] && return 0
    status=$(gh api "repos/$GITHUB_REPOSITORY/compare/$sha...$head" --jq .status 2>/dev/null) || return 1
    [[ "$status" == ahead ]] || return 1
    fetch "$sha" && git diff --quiet "$sha" "$head" -- "${paths[@]}"
}

digest=$(docker buildx imagetools inspect "$IMAGE:$tag" --format '{{json .Manifest}}' 2>/dev/null | jq -r '.digest // empty') || digest=''

if [[ -n "$digest" ]]; then
    sources=$(gh attestation verify "oci://$IMAGE@$digest" --repo "$GITHUB_REPOSITORY" --deny-self-hosted-runners --cert-identity-regex "$signers" --format json \
        --jq '.[].verificationResult.signature.certificate.sourceRepositoryDigest' 2>/dev/null) || sources=''
    for sha in $sources; do
        [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || continue
        if trusted "$sha"; then
            found=true
            break
        fi
    done
    [[ "$found" == true ]] || echo "::warning::$IMAGE:$tag has no provenance attestation from this tree, or from an earlier commit with the same deploy paths"
fi

if [[ "$found" == true && -n "${PROMOTE_TO:-}" ]]; then
    skopeo copy --quiet --all --preserve-digests "docker://$IMAGE@$digest" "docker://$IMAGE:$PROMOTE_TO"
fi

{
    echo "tag=$tag"
    echo "found=$found"
    echo "digest=$([[ "$found" == true ]] && echo "$digest")"
} >>"$GITHUB_OUTPUT"
echo "$IMAGE:$tag verified: $found"
