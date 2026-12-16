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

# shellcheck disable=SC1091
source "$(dirname "$0")/../lib/git-fetch.sh"

trusted() {
    local sha=$1 status
    [[ "$(gh api "repos/$GITHUB_REPOSITORY/git/commits/$sha" --jq .tree.sha)" == "$tree" ]] && return 0
    status=$(gh api "repos/$GITHUB_REPOSITORY/compare/$sha...$head" --jq .status 2>/dev/null) || return 1
    [[ "$status" == ahead ]] || return 1
    fetch_commit "$sha" && git diff --quiet "$sha" "$head" -- "${paths[@]}"
}

tree_tag=tree-$tree
if [[ -n "${TAG:-}" ]]; then
    candidates=("$TAG")
else
    candidates=("$tree_tag" "$content")
fi

digest=''
unverified=''
verified_tag=$tag
for candidate in "${candidates[@]}"; do
    digest=$(docker buildx imagetools inspect "$IMAGE:$candidate" --format '{{json .Manifest}}' 2>/dev/null | jq -r '.digest // empty') || digest=''
    [[ -n "$digest" ]] || continue
    if [[ "${REPOSITORY_PRIVATE:-}" == true ]]; then
        found=true
        verified_tag=$candidate
        break
    fi
    sources=$(gh attestation verify "oci://$IMAGE@$digest" --repo "$GITHUB_REPOSITORY" --deny-self-hosted-runners --cert-identity-regex "$signers" --format json \
        --jq '.[].verificationResult.signature.certificate.sourceRepositoryDigest' 2>/dev/null) || sources=''
    for sha in $sources; do
        [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || continue
        if trusted "$sha"; then
            found=true
            verified_tag=$candidate
            break 2
        fi
    done
    unverified=$candidate
done
[[ "$found" == true || -z "$unverified" ]] || echo "::warning::$IMAGE:$unverified has no provenance attestation from this tree, or from an earlier commit with the same deploy paths"

if [[ "$found" == true && -n "${PROMOTE_TO:-}" ]]; then
    skopeo copy --quiet --all --preserve-digests "docker://$IMAGE@$digest" "docker://$IMAGE:$PROMOTE_TO"
fi

{
    echo "tag=$tag"
    echo "tree-tag=$tree_tag"
    echo "found=$found"
    echo "digest=$([[ "$found" == true ]] && echo "$digest")"
} >>"$GITHUB_OUTPUT"
[[ "$found" != true || "${REPOSITORY_PRIVATE:-}" != true ]] || echo "::notice::$IMAGE:$verified_tag is trusted by its tag alone: GitHub has no attestations for this private repository"
echo "$IMAGE:$verified_tag verified: $found"
