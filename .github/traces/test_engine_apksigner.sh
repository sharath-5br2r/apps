#!/usr/bin/env bash
# Offline regression test for the `apksigner` engine.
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

resolve_patcher "apksigner" "apksigner"
check "resolve_patcher apksigner kind" "$PATCHER_KIND" "apksigner"

if [ "$fail" -ne 0 ]; then
	exit 1
fi
echo "PASS: test_engine_apksigner.sh"
