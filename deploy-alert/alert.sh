#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/../lib/validate.sh"

title=${TITLE:-Production deploy failed}
label=${LABEL:-deploy-failure}

open_alerts() {
    gh issue list --state open --author app/github-actions --label "$label" \
        --search "\"$title\" in:title" --json number,author \
        --jq '.[] | select(.author.is_bot and .author.login == "app/github-actions") | .number'
}

report_failure() {
    local body="Run: $RUN_URL (commit $GITHUB_SHA). $MESSAGE" existing
    gh label create "$label" --force --color B60205 --description 'Opened by a failed workflow run'
    existing=$(open_alerts | head -n 1)
    if [[ -n "$existing" ]]; then
        gh issue comment "$existing" --body "$body"
    else
        gh issue create --title "$title" --body "$body" --label "$label"
    fi
}

resolve() {
    local number
    for number in $(open_alerts); do
        gh issue close "$number" --reason completed \
            --comment "Resolved: $RUN_URL (commit $GITHUB_SHA) succeeded."
    done
}

case "${RESULT:-}" in
failure) report_failure ;;
success) resolve ;;
cancelled | skipped) echo "The run was $RESULT; the alert issue is left as it is." ;;
*) fail "result must be success, failure, cancelled or skipped, got '${RESULT:-}'" ;;
esac
