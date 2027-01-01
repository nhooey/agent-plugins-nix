#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=/dev/null
source "${CLAUDE_PLUGIN_ROOT}/lib/hook-mode.sh"

input=$(cat)
mode=$(hook_mode check-guard)

if [ "$mode" = "off" ]; then
	exit 0
fi

if printf '%s' "$input" | grep -q 'forbidden'; then
	if [ "$mode" = "block" ]; then
		printf '{"hookSpecificOutput":{"permissionDecision":"deny","permissionDecisionReason":"blocked by check-guard"}}\n'
	else
		printf '{"hookSpecificOutput":{"additionalContext":"check-guard: this command would have been blocked"}}\n'
	fi
fi
