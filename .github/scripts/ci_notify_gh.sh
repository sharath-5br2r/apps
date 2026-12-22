#!/usr/bin/env bash
# ci_notify_gh.sh — publish a CI run summary (version/patch triggers) to GitHub Discussions.
# Uses notify_gh.sh helpers. Telegram and Discord notifications are removed;
# GitHub Discussions is the single notification target.
#
# Env: GH_TOKEN GH_BUILDLOG_CATEGORY GITHUB_REPOSITORY
#      GITHUB_SERVER_URL GITHUB_RUN_ID
#      EFFECTIVE_STABLE EFFECTIVE_BETA (optional)
#      SUMMARY_FILE (optional markdown summary to embed)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=notify_gh.sh
source "$SCRIPT_DIR/notify_gh.sh"

TRIGGER_STABLE="${EFFECTIVE_STABLE:-false}"
TRIGGER_BETA="${EFFECTIVE_BETA:-false}"
SUMMARY_FILE="${SUMMARY_FILE:-}"

if [ "$TRIGGER_STABLE" != "true" ] && [ "$TRIGGER_BETA" != "true" ] && [ -z "$SUMMARY_FILE" ]; then
	echo "Nothing to publish to GitHub Discussions for CI run."
	exit 0
fi

gh_require_targets \
	"GH_TOKEN=${GH_TOKEN:-}" \
	"GH_BUILDLOG_CATEGORY=${GH_BUILDLOG_CATEGORY:-}" \
	"GITHUB_REPOSITORY=${GITHUB_REPOSITORY:-}" || exit 0

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

DATE_UTC="$(date -u +%F)"
RUN_URL="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID:-}"
TITLE="CI · ${DATE_UTC} · run ${GITHUB_RUN_ID:-local}"

{
	printf '## CI Trigger Summary (%s)\n\n' "$DATE_UTC"
	printf -- '- **Stable build triggered:** `%s`\n' "$TRIGGER_STABLE"
	printf -- '- **Beta build triggered:** `%s`\n' "$TRIGGER_BETA"
	if [ -n "${GITHUB_RUN_ID:-}" ]; then
		printf -- '- **Workflow run:** [Run %s](%s)\n' "$GITHUB_RUN_ID" "$RUN_URL"
	fi
	if [ -n "$SUMMARY_FILE" ] && [ -f "$SUMMARY_FILE" ]; then
		printf '\n---\n\n'
		cat "$SUMMARY_FILE"
	fi
} > "$WORK/body.md"

gh_log_find "$TITLE" || exit 1
if [ "$GH_LOG_FIND_COUNT" -eq 0 ]; then
	gh discussion create --title "$TITLE" \
		--category "$GH_BUILDLOG_CATEGORY" \
		--body-file "$WORK/body.md" >/dev/null || exit 1
else
	gh discussion edit "$GH_LOG_NUMBER" \
		--body-file "$WORK/body.md" >/dev/null || exit 1
fi

echo "Published CI notification to GitHub Discussions: ${TITLE}"
