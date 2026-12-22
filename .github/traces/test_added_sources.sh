#!/usr/bin/env bash
# Offline regression test for the added download sources and forge helpers:
#   - DL_SRCS includes local, gitlab, forgejo, fdroid
#   - _token_for_source resolves TOKENS JSON by host name or URL hostname
#   - source_release_pick_from_list handles forgejo, codeberg, gitea, giteam,
#     custom http(s) Forgejo instances, and gitlab across stable/beta/dev/both
set -euo pipefail

RVB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export RVB_PATCHERS_SH="$RVB_ROOT/.github/scripts/patchers.sh"

# shellcheck source=/dev/null
source "$RVB_ROOT/scripts/utils.sh"

fail=0
check() {
	local name=$1 got=$2 want=$3
	if [ "$got" != "$want" ]; then
		echo "FAIL: $name" >&2
		echo "  got:  $got" >&2
		echo "  want: $want" >&2
		fail=1
	fi
}

# 1. DL_SRCS includes all expected sources
for src in local cache_repo direct github gitlab forgejo fdroid archive apkmirror uptodown apkpure apkcombo; do
	if ! isoneof "$src" "${DL_SRCS[@]}"; then
		echo "FAIL: DL_SRCS missing '$src'" >&2
		fail=1
	fi
done

# 2. _token_for_source lookup
unset TOKENS || true
if _token_for_source forgejo "https://codeberg.org/api/v1/repos/a/b/releases" >/dev/null 2>&1; then
	echo "FAIL: _token_for_source should fail when TOKENS is unset" >&2
	fail=1
fi

export TOKENS='{"gitlab":"gl-tok","codeberg":"cb-tok","forgejo.example.org":"fj-custom-tok"}'
check "token by host (gitlab)" "$(_token_for_source gitlab "https://gitlab.com/api/v4/projects/a/releases")" "gl-tok"
check "token by host (codeberg)" "$(_token_for_source codeberg "https://codeberg.org/api/v1/repos/a/b/releases")" "cb-tok"
check "token by URL hostname" "$(_token_for_source "https://forgejo.example.org" "https://forgejo.example.org/api/v1/repos/a/b/releases")" "fj-custom-tok"
if _token_for_source github "https://api.github.com/repos/a/b/releases" >/dev/null 2>&1; then
	echo "FAIL: _token_for_source should not match missing host" >&2
	fail=1
fi

# 3. source_release_pick_from_list for Forgejo/aliases/custom URL
FORGE_JSON='[
  {"tag_name":"v1.0.0","prerelease":false,"draft":false,"published_at":"2026-01-01T00:00:00Z"},
  {"tag_name":"v1.1.0-beta.1","prerelease":true,"draft":false,"published_at":"2026-02-01T00:00:00Z"},
  {"tag_name":"v1.2.0-draft","prerelease":false,"draft":true,"published_at":"2026-03-01T00:00:00Z"}
]'
for host in forgejo codeberg gitea giteam "https://forgejo.example.org"; do
	got_stable=$(source_release_pick_from_list "$host" stable <<<"$FORGE_JSON" | jq -r '.tag_name')
	got_beta=$(source_release_pick_from_list "$host" beta <<<"$FORGE_JSON" | jq -r '.tag_name')
	got_dev=$(source_release_pick_from_list "$host" dev <<<"$FORGE_JSON" | jq -r '.tag_name')
	got_both=$(source_release_pick_from_list "$host" both <<<"$FORGE_JSON" | jq -r '.tag_name')
	check "$host stable" "$got_stable" "v1.0.0"
	check "$host beta" "$got_beta" "v1.1.0-beta.1"
	check "$host dev" "$got_dev" "v1.1.0-beta.1"
	check "$host both" "$got_both" "v1.1.0-beta.1"
done

# 4. source_release_pick_from_list for GitLab
GITLAB_JSON='[
  {"tag_name":"v2.0.0","released_at":"2026-01-01T00:00:00Z"},
  {"tag_name":"v2.1.0-beta.1","released_at":"2026-02-01T00:00:00Z"}
]'
check "gitlab stable" "$(source_release_pick_from_list gitlab stable <<<"$GITLAB_JSON" | jq -r '.tag_name')" "v2.0.0"
check "gitlab beta" "$(source_release_pick_from_list gitlab beta <<<"$GITLAB_JSON" | jq -r '.tag_name')" "v2.1.0-beta.1"
check "gitlab dev" "$(source_release_pick_from_list gitlab dev <<<"$GITLAB_JSON" | jq -r '.tag_name')" "v2.1.0-beta.1"
check "gitlab both" "$(source_release_pick_from_list gitlab both <<<"$GITLAB_JSON" | jq -r '.tag_name')" "v2.1.0-beta.1"

if [ "$fail" -ne 0 ]; then
	exit 1
fi
echo "PASS: test_added_sources.sh"
