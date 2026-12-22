#!/usr/bin/env bash
# Offline regression test for keystore escaping/validation and arch helpers.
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

check "escape backslash/dollar/backtick/quote" \
	"$(_escape_eval_arg 'a\b$c`d"e')" \
	'a\\b\$c\`d\"e'

check "striplibs arm-v7a" "$(_striplibs_keep_of_arch arm-v7a)" "armeabi-v7a"
check "striplibs armeabi-v7a" "$(_striplibs_keep_of_arch armeabi-v7a)" "armeabi-v7a"
check "striplibs all" "$(_striplibs_keep_of_arch all)" "arm64-v8a,armeabi-v7a,x86_64,x86"
check "striplibs x86_64" "$(_striplibs_keep_of_arch x86_64)" "x86_64"
check "striplibs x86" "$(_striplibs_keep_of_arch x86)" "x86"

if (KEYSTORE="/nonexistent/ks.keystore" RVB_KEYSTORE="" RVB_KEYSTORE_P12="" require_signing_identity >/dev/null 2>&1); then
	echo "FAIL: require_signing_identity should fail on missing KEYSTORE" >&2
	fail=1
fi

if [ "$fail" -ne 0 ]; then
	exit 1
fi
echo "PASS: test_engine_keystore_and_arch.sh"
