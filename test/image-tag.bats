#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../image-tag/tag.sh"
    export GITHUB_OUTPUT="$BATS_TEST_TMPDIR/output"
    : >"$GITHUB_OUTPUT"
    export IMAGE=ghcr.io/owner/app GITHUB_REPOSITORY=owner/app
    digest=sha256:$(printf 'a%.0s' {1..64})
    pr_head=$(printf 'b%.0s' {1..40})
    cd "$BATS_TEST_TMPDIR"
    git init -q repo && cd repo
    echo a >file
    git add file
    git -c user.name=t -c user.email=t@example.com commit -qm one
    tree=$(git rev-parse 'HEAD^{tree}')
}

@test "an attested image built from this tree is found and promoted" {
    FAKE_IMAGE_DIGEST=$digest FAKE_ATTESTED_SHAS=$pr_head FAKE_TREE_OF_SHA=$pr_head FAKE_TREE=$tree PROMOTE_TO=main-sha run "$script"
    [ "$status" -eq 0 ]
    grep -qx "tag=$tree" "$GITHUB_OUTPUT"
    grep -qx "found=true" "$GITHUB_OUTPUT"
    grep -qx "digest=$digest" "$GITHUB_OUTPUT"
    grep -q "<attestation> <verify> <oci://$IMAGE@$digest> <--repo> <owner/app> <--deny-self-hosted-runners>" "$FAKE_LOG"
    grep -qx "skopeo copy --quiet --all --preserve-digests docker://$IMAGE@$digest docker://$IMAGE:main-sha" "$FAKE_LOG"
}

@test "only this repository's workflows and the shared kamal-deploy and image workflows count as signers" {
    FAKE_IMAGE_DIGEST=$digest FAKE_ATTESTED_SHAS=$pr_head FAKE_TREE_OF_SHA=$pr_head FAKE_TREE=$tree run "$script"
    grep -qF '<--cert-identity-regex> <^https://github\.com/(owner/app/\.github/workflows/|Jubstaaa/deploy-actions/\.github/workflows/(kamal-deploy|image)\.yml@)>' "$FAKE_LOG"
}

@test "a missing image is built" {
    run "$script"
    [ "$status" -eq 0 ]
    grep -qx "found=false" "$GITHUB_OUTPUT"
    ! grep -q attestation "$FAKE_LOG"
}

@test "an image without an attestation is not trusted" {
    FAKE_IMAGE_DIGEST=$digest PROMOTE_TO=main-sha run "$script"
    [ "$status" -eq 0 ]
    grep -qx "found=false" "$GITHUB_OUTPUT"
    grep -qx "digest=" "$GITHUB_OUTPUT"
    ! grep -q "skopeo copy" "$FAKE_LOG"
    [[ "$output" == *"has no provenance attestation"* ]]
}

@test "an image attested from a commit with another tree is not trusted" {
    FAKE_IMAGE_DIGEST=$digest FAKE_ATTESTED_SHAS=$pr_head PROMOTE_TO=main-sha run "$script"
    [ "$status" -eq 0 ]
    grep -qx "found=false" "$GITHUB_OUTPUT"
    ! grep -q "skopeo copy" "$FAKE_LOG"
}

@test "without promote-to nothing is tagged" {
    FAKE_IMAGE_DIGEST=$digest FAKE_ATTESTED_SHAS=$pr_head FAKE_TREE_OF_SHA=$pr_head FAKE_TREE=$tree run "$script"
    grep -qx "found=true" "$GITHUB_OUTPUT"
    ! grep -q "skopeo copy" "$FAKE_LOG"
}

@test "a squash of the same content gets the same tag" {
    git checkout -q -b feature
    echo b >file
    git -c user.name=t -c user.email=t@example.com commit -qam two
    head_tree=$(git rev-parse 'HEAD^{tree}')
    git checkout -q -
    git -c user.name=t -c user.email=t@example.com merge -q --squash feature
    git -c user.name=t -c user.email=t@example.com commit -qm squashed
    [ "$(git rev-parse 'HEAD^{tree}')" = "$head_tree" ]
}

@test "a given tag is looked up and still checked against the checkout's tree" {
    sha=$(git rev-parse HEAD)
    FAKE_IMAGE_DIGEST=$digest FAKE_ATTESTED_SHAS=$pr_head FAKE_TREE_OF_SHA=$pr_head FAKE_TREE=$tree TAG=$sha run "$script"
    grep -qx "tag=$sha" "$GITHUB_OUTPUT"
    grep -qx "found=true" "$GITHUB_OUTPUT"
    grep -qx "docker buildx imagetools inspect $IMAGE:$sha --format {{json .Manifest}}" "$FAKE_LOG"
}

@test "a re-pushed tag attested from another tree is refused" {
    sha=$(git rev-parse HEAD)
    FAKE_IMAGE_DIGEST=$digest FAKE_ATTESTED_SHAS=$pr_head FAKE_TREE_OF_SHA=$pr_head FAKE_TREE=$(printf 'c%.0s' {1..40}) TAG=$sha run "$script"
    grep -qx "found=false" "$GITHUB_OUTPUT"
}
