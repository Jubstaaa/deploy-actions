#!/usr/bin/env bash
fetch_commit() {
    git cat-file -e "$1^{commit}" 2>/dev/null && return 0
    if [[ -n "${GH_TOKEN:-}" ]]; then
        git -c "http.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')" fetch -q --depth=1 origin "$1" 2>/dev/null
    else
        git fetch -q --depth=1 origin "$1" 2>/dev/null
    fi
}
