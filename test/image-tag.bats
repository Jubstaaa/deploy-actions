#!/usr/bin/env bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/fakes:$PATH"
    export FAKE_LOG="$BATS_TEST_TMPDIR/calls.log"
    : >"$FAKE_LOG"
    script="$BATS_TEST_DIRNAME/../image-tag/tag.sh"
    export GITHUB_OUTPUT="$BATS_TEST_TMPDIR/output"
    : >"$GITHUB_OUTPUT"
    export IMAGE=ghcr.io/owner/app
    cd "$BATS_TEST_TMPDIR"
    git init -q repo && cd repo
    echo a >file
    git add file
    git -c user.name=t -c user.email=t@example.com commit -qm one
    tree=$(git rev-parse 'HEAD^{tree}')
}

@test "the tag is the tree hash and a pushed image is reported" {
    run "$script"
    [ "$status" -eq 0 ]
    grep -qx "tag=$tree" "$GITHUB_OUTPUT"
    grep -qx "exists=true" "$GITHUB_OUTPUT"
    grep -qx "docker buildx imagetools inspect $IMAGE:$tree" "$FAKE_LOG"
}

@test "a missing image is reported, not an error" {
    FAKE_IMAGE_MISSING=true run "$script"
    [ "$status" -eq 0 ]
    grep -qx "exists=false" "$GITHUB_OUTPUT"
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
