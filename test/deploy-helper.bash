run_deploy() {
    run env APP_DIR="$app_dir" SERVICE=app CONTAINER=app IMAGE="$image" \
        HEALTH_URL=http://127.0.0.1:3000/ "$@" \
        bash -c 'cat "$1" "$2" | bash -s' _ \
        "$BATS_TEST_DIRNAME/../compose/lib/snapshots.sh" "$BATS_TEST_DIRNAME/../compose/remote-deploy.sh"
}
