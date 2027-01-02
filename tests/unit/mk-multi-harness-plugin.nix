# Verifies mkMultiHarnessPlugin compiles one declarative spec (parameterized MCP modes,
# side_effect_profiles tool-effect metadata, and canonical lifecycle hooks) into valid
# Antigravity CLI, Claude Code, Codex, and OpenCode plugin derivations with zero IFD.
{
  self,
  pkgs,
  helpers,
}:
let
  compiled = self.lib.mkMultiHarnessPlugin pkgs {
    name = "unified-guard";
    version = "1.2.3";
    description = "Unified multi-harness plugin fixture";
    mcpServers = {
      policy-bridge = {
        command = "${pkgs.coreutils}/bin/env";
        args = [ "policy-bridge" ];
        modes = [
          "read_only"
          "review"
        ];
        modeFlag = "--mode";
        modeEnv = "POLICY_MODES";
        sideEffectProfiles = [
          "read_only"
          "network"
        ];
        tools = {
          inspect_policy = {
            sideEffectProfiles = [ "read_only" ];
            modes = [ "read_only" ];
            description = "Inspect active policy rules";
          };
          propose_change = {
            sideEffectProfiles = [ "workspace_mutate" ];
            modes = [ "review" ];
          };
        };
      };
    };
    hooks = [
      {
        name = "guard-mutations";
        event = "tool.before_execute";
        command = "${pkgs.coreutils}/bin/true";
        args = [ "--check" ];
        sideEffectProfiles = [
          "exec"
          "workspace_mutate"
        ];
        modes = [
          "review"
          "block"
        ];
        timeout = 15;
      }
      {
        name = "session-banner";
        event = "session.start";
        command = "${pkgs.coreutils}/bin/true";
        modes = [ "remind" ];
      }
    ];
  };

  # Confirm compiled derivations compose directly with all marketplace/dir builders.
  antigravityDir = self.lib.mkAntigravityPluginDir pkgs {
    plugins = [ compiled.antigravity ];
  };
  claudeMarket = self.lib.mkMarketplace pkgs {
    name = "multi-claude-market";
    owner = "test-owner";
    plugins = [ compiled.claude ];
  };
  codexMarket = self.lib.mkCodexMarketplace pkgs {
    name = "multi-codex-market";
    owner = "test-owner";
    plugins = [ compiled.codex ];
  };

  # Negative evaluation checks.
  badProfile = builtins.tryEval (
    builtins.deepSeq
      (self.lib.mkMultiHarnessPlugin pkgs {
        name = "bad-profile";
        version = "1.0.0";
        hooks = [
          {
            name = "h";
            event = "tool.before_execute";
            command = "/bin/true";
            sideEffectProfiles = [ "nonexistent_profile" ];
          }
        ];
      }).claude
      true
  );
  badEvent = builtins.tryEval (
    builtins.deepSeq
      (self.lib.mkMultiHarnessPlugin pkgs {
        name = "bad-event";
        version = "1.0.0";
        hooks = [
          {
            name = "h";
            event = "tool.not_a_real_event";
            command = "/bin/true";
          }
        ];
      }).claude
      true
  );
  badMode = builtins.tryEval (
    builtins.deepSeq
      (self.lib.mkMultiHarnessPlugin pkgs {
        name = "bad-mode";
        version = "1.0.0";
        hooks = [
          {
            name = "h";
            event = "tool.before_execute";
            command = "/bin/true";
            modes = [ "allow" ];
          }
        ];
      }).claude
      true
  );
  badHarness = builtins.tryEval (
    builtins.deepSeq (self.lib.mkMultiHarnessPlugin pkgs {
      name = "bad-harness";
      version = "1.0.0";
      harnesses = [ "unknown-harness" ];
    }) true
  );

  modesReview = pkgs.writeText "hook-modes-review.json" (
    builtins.toJSON { guard-mutations = "review"; }
  );
in
assert compiled.antigravity.antigravityPluginName == "unified-guard";
assert compiled.claude.claudePluginName == "unified-guard";
assert compiled.codex.codexPluginName == "unified-guard";
assert compiled.opencode.openCodePluginName == "unified-guard";
assert compiled.opencode.openCodePluginKind == "directory";
assert compiled.opencode.openCodePluginEntry == "index.js";
assert !badProfile.success;
assert !badEvent.success;
assert !badMode.success;
assert !badHarness.success;
pkgs.runCommand "check-mk-multi-harness-plugin" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  # ── Antigravity CLI ─────────────────────────────────────────────────
  ag=${compiled.antigravity}
  test -f "$ag/.antigravity-plugin/plugin.json" || fail "antigravity manifest missing"
  test -f "$ag/mcp_config.json" || fail "antigravity mcp_config.json missing"
  test -f "$ag/hooks.json" || fail "antigravity hooks.json missing"
  test -f "$ag/lib/hook-mode.sh" || fail "antigravity hook-mode.sh missing"
  test -f "$ag/multi-harness-metadata.json" || fail "antigravity metadata missing"

  jq -e '.name == "unified-guard" and .version == "1.2.3"' "$ag/.antigravity-plugin/plugin.json" >/dev/null \
    || fail "antigravity manifest mismatch"
  jq -e '.mcpServers["policy-bridge"].args == ["policy-bridge", "--mode", "read_only", "--mode", "review"] and .mcpServers["policy-bridge"].env.POLICY_MODES == "read_only,review"' "$ag/mcp_config.json" >/dev/null \
    || fail "antigravity mcp_config.json modes lowering mismatch"
  jq -e 'has("hooks") | not' "$ag/hooks.json" >/dev/null \
    || fail "antigravity hooks.json must not have top-level hooks wrapper"
  jq -e '.["guard-mutations"].PreToolUse[0].matcher == "run_command|edit_file|write_file"' "$ag/hooks.json" >/dev/null \
    || fail "antigravity side_effect_profiles matcher mismatch"
  jq -e '.["session-banner"].SessionStart[0].hooks[0].type == "command"' "$ag/hooks.json" >/dev/null \
    || fail "antigravity session.start hook missing"

  # ── Claude Code ─────────────────────────────────────────────────────
  cl=${compiled.claude}
  test -f "$cl/.claude-plugin/plugin.json" || fail "claude manifest missing"
  test -f "$cl/.mcp.json" || fail "claude .mcp.json missing"
  test -f "$cl/hooks/hooks.json" || fail "claude hooks/hooks.json missing"
  test -f "$cl/lib/hook-mode.sh" || fail "claude hook-mode.sh missing"

  jq -e '.mcpServers["policy-bridge"].env.POLICY_MODES == "read_only,review"' "$cl/.mcp.json" >/dev/null \
    || fail "claude .mcp.json modes lowering mismatch"
  jq -e '.hooks.PreToolUse[0].matcher == "Bash|PowerShell|Edit|NotebookEdit|Write"' "$cl/hooks/hooks.json" >/dev/null \
    || fail "claude side_effect_profiles matcher mismatch"
  jq -e '.hooks.PreToolUse[0].hooks[0].timeout == 15' "$cl/hooks/hooks.json" >/dev/null \
    || fail "claude hook timeout missing"
  jq -e '.hooks.SessionStart[0].hooks[0].type == "command"' "$cl/hooks/hooks.json" >/dev/null \
    || fail "claude SessionStart hook missing"
  test "$(env -i PATH=${pkgs.coreutils}/bin AGENT_HOOK_MODES=${modesReview} ${pkgs.bash}/bin/bash "$cl/lib/hook-mode.sh" guard-mutations)" = "review" \
    || fail "claude injected hook-mode.sh did not return review"

  # ── Codex ───────────────────────────────────────────────────────────
  cx=${compiled.codex}
  test -f "$cx/plugin.json" || fail "codex manifest missing"
  test -f "$cx/mcp.json" || fail "codex mcp.json missing"
  test -f "$cx/hooks/hooks.json" || fail "codex hooks/hooks.json missing"
  test -f "$cx/lib/hook-mode.sh" || fail "codex hook-mode.sh missing"

  jq -e '.hooks.PreToolUse[0].matcher == "Bash|exec_command|write_stdin|Edit|Write|apply_patch"' "$cx/hooks/hooks.json" >/dev/null \
    || fail "codex side_effect_profiles matcher mismatch"
  jq -e '.mcpServers["policy-bridge"].tools.propose_change.resolvedTools == ["Edit", "Write", "apply_patch"]' "$cx/multi-harness-metadata.json" >/dev/null \
    || fail "codex tool side_effect_profiles metadata mismatch"

  # ── OpenCode ────────────────────────────────────────────────────────
  oc=${compiled.opencode}
  test -f "$oc/package.json" || fail "opencode package.json missing"
  test -f "$oc/index.js" || fail "opencode index.js missing"
  test -f "$oc/multi-harness-metadata.json" || fail "opencode metadata missing"

  jq -e '.name == "unified-guard" and .version == "1.2.3" and .main == "index.js"' "$oc/package.json" >/dev/null \
    || fail "opencode package.json mismatch"
  jq -e '.harness == "opencode" and .mcpServers["policy-bridge"].modes == ["read_only", "review"]' "$oc/multi-harness-metadata.json" >/dev/null \
    || fail "opencode metadata mcpServers mismatch"
  jq -e '.hooks[0].resolvedTools == ["shell", "edit", "patch", "write"] and .hooks[0].modes == ["review", "block"]' "$oc/multi-harness-metadata.json" >/dev/null \
    || fail "opencode metadata hooks side_effect_profiles mismatch"

  # ── Downstream marketplace/dir composition ──────────────────────────
  test -d ${antigravityDir}/unified-guard || fail "mkAntigravityPluginDir composition failed"
  test -d ${claudeMarket}/unified-guard || fail "mkMarketplace composition failed"
  test -d ${codexMarket}/plugins/unified-guard || fail "mkCodexMarketplace composition failed"

  touch $out
''
