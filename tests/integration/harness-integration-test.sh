#!/usr/bin/env bash
# Headless integration test suite verifying Nix-built fixture plugins and
# Home Manager generated configs against the real Claude Code, Antigravity,
# OpenAI Codex, and OpenCode CLIs.
#
# By default, builds claude-code, codex, and opencode from this flake's pinned
# nixpkgs (requires NIXPKGS_ALLOW_UNFREE=1 for claude-code) and uses `agy` from
# PATH if installed. Pass --use-path to test host-installed CLIs for all four.
set -euo pipefail

use_path=false
for arg in "$@"; do
	case "$arg" in
	--use-path) use_path=true ;;
	--help | -h)
		sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
		exit 0
		;;
	*)
		echo "Unknown option: $arg" >&2
		exit 2
		;;
	esac
done

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

include_nix_clis=true
if [ "$use_path" = true ]; then
	include_nix_clis=false
fi

echo "Building fixture bundle and Home Manager outputs..."
bundle=$(
	NIXPKGS_ALLOW_UNFREE=1 nix build --no-link --print-out-paths --impure \
		--file "$repo_root/tests/integration/harness-fixtures.nix" \
		--argstr flakePath "$repo_root" \
		--arg includeNixClis "$include_nix_clis"
)

if [ "$use_path" = false ]; then
	claude_bin="$bundle/nix-clis/bin/claude"
	codex_bin="$bundle/nix-clis/bin/codex"
	opencode_bin="$bundle/nix-clis/bin/opencode"
else
	claude_bin="$(command -v claude || true)"
	codex_bin="$(command -v codex || true)"
	opencode_bin="$(command -v opencode || true)"
fi
agy_bin="$(command -v agy || true)"

tmp_home="$(mktemp -d)"
trap 'chmod -R u+w "$tmp_home" 2>/dev/null || true; rm -rf "$tmp_home"' EXIT

# Populate isolated HOME from the evaluated Home Manager home.file outputs.
cp -a "$bundle/hm-home/." "$tmp_home/"
chmod -R u+w "$tmp_home"

pass() { printf 'PASS: %s\n' "$1"; }
fail() {
	printf 'FAIL: %s\n' "$1" >&2
	exit 1
}

# 1. Claude Code
if [ -n "$claude_bin" ]; then
	echo "--- Claude Code ($("$claude_bin" --version 2>&1 | head -n 1)) ---"
	"$claude_bin" plugin validate "$bundle/claude-plugin" >/dev/null ||
		fail "claude plugin validate failed on fixture plugin"
	"$claude_bin" plugin validate "$bundle/claude-marketplace" >/dev/null ||
		fail "claude plugin validate failed on fixture marketplace"
	pass "Claude Code validates Nix-built plugin and marketplace"
else
	echo "SKIP: claude not found"
fi

# 2. Antigravity
if [ -n "$agy_bin" ]; then
	echo "--- Antigravity ($("$agy_bin" --version 2>&1 | head -n 1)) ---"
	ag_val="$("$agy_bin" plugin validate "$bundle/antigravity-plugin" --strict --json)"
	printf '%s' "$ag_val" | jq -e '.name == "agent-plugins-nix-antigravity-fixture" and .components.hooks == 1 and .components.rules == 1 and .components.skills == 2' >/dev/null ||
		fail "agy plugin validate unexpected output: $ag_val"

	ag_dir="$(jq -r '.entries[0].path' "$tmp_home/.gemini/config/plugins.json")"
	test -f "$ag_dir/agent-plugins-nix-antigravity-fixture/plugin.json" ||
		fail "Home Manager plugins.json entry does not resolve to agent-plugins-nix-antigravity-fixture/plugin.json"
	test -f "$tmp_home/.gemini/config/plugins/agent-plugins-nix-antigravity-fixture/plugin.json" ||
		fail "Home Manager did not link agent-plugins-nix-antigravity-fixture into ~/.gemini/config/plugins/"

	ag_list="$(HOME="$tmp_home" "$agy_bin" plugin list --json)"
	printf '%s' "$ag_list" | jq -e 'length == 1 and .[0].name == "agent-plugins-nix-antigravity-fixture" and .[0].enabled == true and (.[0].skills | sort == ["alpha", "beta"])' >/dev/null ||
		fail "agy plugin list unexpected output: $ag_list"
	pass "Antigravity validates plugin, Home Manager plugins dir + plugins.json, and plugin list discovery"
else
	echo "SKIP: agy not found on PATH"
fi

# 3. OpenAI Codex
if [ -n "$codex_bin" ]; then
	echo "--- Codex ($("$codex_bin" --version 2>&1 | head -n 1)) ---"
	cx_out="$(HOME="$tmp_home" "$codex_bin" plugin list --available --json 2>/dev/null)"
	printf '%s' "$cx_out" | jq -e '.available[] | select(.pluginId == "agent-plugins-nix-codex-fixture@integration-codex")' >/dev/null ||
		fail "codex plugin list did not discover agent-plugins-nix-codex-fixture@integration-codex: $cx_out"
	cx_path="$(printf '%s' "$cx_out" | jq -r '.available[] | select(.pluginId == "agent-plugins-nix-codex-fixture@integration-codex") | .source.path')"
	test -f "$cx_path/plugin.json" ||
		fail "codex resolved source.path does not contain plugin.json: $cx_path"
	pass "Codex discovers agent-plugins-nix-codex-fixture@integration-codex and resolves source.path"
else
	echo "SKIP: codex not found"
fi

# 4. OpenCode
if [ -n "$opencode_bin" ]; then
	echo "--- OpenCode ($("$opencode_bin" --version 2>&1 | head -n 1)) ---"
	oc_logs="$(
		HOME="$tmp_home" \
			XDG_CONFIG_HOME="$tmp_home/.config" \
			XDG_DATA_HOME="$tmp_home/.local/share" \
			XDG_CACHE_HOME="$tmp_home/.cache" \
			XDG_STATE_HOME="$tmp_home/.local/state" \
			"$opencode_bin" debug agents --standalone --print-logs --log-level info 2>&1
	)"
	printf '%s' "$oc_logs" | grep -Fq 'msg="loading plugin"' ||
		fail "opencode server did not log plugin loading"
	if printf '%s' "$oc_logs" | grep -Fq 'failed to load plugin'; then
		fail "opencode server failed to load a plugin: $(printf '%s' "$oc_logs" | grep 'failed to load plugin')"
	fi
	printf '%s' "$oc_logs" | grep -Fq 'agent-plugins-nix-opencode-single-fixture.js' ||
		fail "opencode server did not load agent-plugins-nix-opencode-single-fixture.js (logs: $(printf '%s' "$oc_logs" | grep -i plugin || true))"
	printf '%s' "$oc_logs" | grep -Fq 'agent-plugins-nix-opencode-dir-fixture' ||
		fail "opencode server did not load agent-plugins-nix-opencode-dir-fixture"
	pass "OpenCode standalone server loads single-file and directory Nix plugins"
else
	echo "SKIP: opencode not found"
fi

echo "All headless harness integration checks passed."
