#!/usr/bin/env bash
set -euo pipefail

: "${IMAGE:?}" "${GITHUB_REPOSITORY:?}" "${GITHUB_OUTPUT:?}"

tree=$(git rev-parse 'HEAD^{tree}')
signers="^https://github\\.com/(${GITHUB_REPOSITORY//./\\.}/\\.github/workflows/|Jubstaaa/deploy-actions/\\.github/workflows/(kamal-deploy|image)\\.yml@)"
tag=${TAG:-$tree}
found=false
digest=$(docker buildx imagetools inspect "$IMAGE:$tag" --format '{{json .Manifest}}' 2>/dev/null | jq -r '.digest // empty') || digest=''

if [[ -n "$digest" ]]; then
    sources=$(gh attestation verify "oci://$IMAGE@$digest" --repo "$GITHUB_REPOSITORY" --deny-self-hosted-runners --cert-identity-regex "$signers" --format json \
        --jq '.[].verificationResult.signature.certificate.sourceRepositoryDigest' 2>/dev/null) || sources=''
    for sha in $sources; do
        [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || continue
        if [[ "$(gh api "repos/$GITHUB_REPOSITORY/git/commits/$sha" --jq .tree.sha)" == "$tree" ]]; then
            found=true
            break
        fi
    done
    [[ "$found" == true ]] || echo "::warning::$IMAGE:$tag has no provenance attestation from a commit with the tree $tree"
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
