#!/usr/bin/env bash
# Offline regression test for the `none` (passthrough) engine.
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

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
printf 'dummy-apk-bytes' > "$tmp_dir/stock.apk"

resolve_patcher "none" "none"
check "resolve_patcher none kind" "$PATCHER_KIND" "none"
check "resolve_patcher none flow" "$PATCHER_FLOW" "passthrough"

patch_apk "$tmp_dir/stock.apk" "$tmp_dir/out.apk" "" "" "" "none" "" "none"
check "passthrough PATCH_OUTPUT" "$PATCH_OUTPUT" "none passthrough"
check "passthrough copied content" "$(cat "$tmp_dir/out.apk")" "dummy-apk-bytes"

if [ "$fail" -ne 0 ]; then
	exit 1
fi
echo "PASS: test_engine_none.sh"
