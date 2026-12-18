#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1090
source "$HELPERS"

assert_exists "$CLAUDE_STORE_ROOT/.claude-plugin/plugin.json" "store-root Claude plugin manifest"
assert_exists "$CLAUDE_STORE_ROOT/skills/alpha/SKILL.md" "store-root Claude plugin kept alpha"
assert_exists "$CLAUDE_STORE_ROOT/lib/hook-mode.sh" "store-root Claude plugin injected hook-mode.sh"
assert_missing "$CLAUDE_STORE_ROOT/skills/beta" "store-root Claude plugin excluded beta"
assert_missing "$CLAUDE_STORE_ROOT/extra-ignored.txt" "store-root Claude plugin excluded extra-ignored.txt"

assert_exists "$CLAUDE_STORE_SUBDIR/.claude-plugin/plugin.json" "store-subdir Claude plugin manifest"
assert_exists "$CLAUDE_STORE_SUBDIR/skills/alpha/SKILL.md" "store-subdir Claude plugin kept alpha"
assert_missing "$CLAUDE_STORE_SUBDIR/extra-ignored.txt" "store-subdir Claude plugin excluded extra-ignored.txt"

assert_exists "$CLAUDE_FLAKE_INPUT/.claude-plugin/plugin.json" "flake-input Claude plugin manifest"
assert_exists "$CLAUDE_FLAKE_INPUT/skills/alpha/SKILL.md" "flake-input Claude plugin kept alpha"
assert_missing "$CLAUDE_FLAKE_INPUT/extra-ignored.txt" "flake-input Claude plugin excluded extra-ignored.txt"

assert_exists "$ANTIGRAVITY_STORE/plugin.json" "store-path Antigravity plugin manifest"
assert_exists "$ANTIGRAVITY_STORE/skills/alpha/SKILL.md" "store-path Antigravity plugin kept alpha"
assert_missing "$ANTIGRAVITY_STORE/extra-ignored.txt" "store-path Antigravity plugin excluded extra-ignored.txt"

assert_exists "$CODEX_STORE/plugin.json" "store-path Codex plugin manifest"
assert_exists "$CODEX_STORE/skills/alpha/SKILL.md" "store-path Codex plugin kept alpha"
assert_missing "$CODEX_STORE/extra-ignored.txt" "store-path Codex plugin excluded extra-ignored.txt"

assert_exists "$OPENCODE_DRV/index.js" "derivation OpenCode plugin entry"
assert_exists "$OPENCODE_DRV/bin/run-hook" "derivation OpenCode plugin included bin/run-hook"
if [ ! -x "$OPENCODE_DRV/bin/run-hook" ]; then
	fail "derivation OpenCode plugin did not preserve +x on bin/run-hook"
fi
assert_missing "$OPENCODE_DRV/extra-ignored.txt" "derivation OpenCode plugin excluded extra-ignored.txt"
assert_missing "$OPENCODE_DRV/nested" "derivation OpenCode plugin excluded nested/"

assert_exists "$FILTERED_DRV/bin/run-hook" "direct filterSource derivation kept bin/run-hook"
assert_exists "$FILTERED_DRV/bin/helper.txt" "direct filterSource derivation kept bin/helper.txt"
assert_missing "$FILTERED_DRV/bin/bin" "overlapping include entries must not nest bin/bin"
if [ ! -x "$FILTERED_DRV/bin/run-hook" ]; then
	fail "direct filterSource derivation did not preserve +x on bin/run-hook"
fi
assert_missing "$FILTERED_DRV/extra-ignored.txt" "direct filterSource derivation excluded extra-ignored.txt"
