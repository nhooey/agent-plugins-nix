# Verifies lib/hook-mode.sh injected by mkClaudePlugin: canonical off, remind, review, and block
# modes plus legacy deny -> block normalization with pinned jq (no jq on PATH), and
# fallback to remind on missing/unknown values.
{
  self,
  pkgs,
  helpers,
}:
let
  plugin = self.lib.mkClaudePlugin pkgs {
    src = ../fixtures/claude-plugin;
  };
  modesBlock = pkgs.writeText "hook-modes-block.json" (builtins.toJSON { check-guard = "block"; });
  modesReview = pkgs.writeText "hook-modes-review.json" (builtins.toJSON { check-guard = "review"; });
  modesLegacyDeny = pkgs.writeText "hook-modes-deny.json" (builtins.toJSON { check-guard = "deny"; });
  modesRemind = pkgs.writeText "hook-modes-remind.json" (builtins.toJSON { check-guard = "remind"; });
  modesOff = pkgs.writeText "hook-modes-off.json" (builtins.toJSON { check-guard = "off"; });
  modesEmpty = pkgs.writeText "hook-modes-empty.json" (builtins.toJSON { });
  modesInvalid = pkgs.writeText "hook-modes-invalid.json" (
    builtins.toJSON { check-guard = "allow"; }
  );
in
pkgs.runCommand "check-hook-mode" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  run_hook() {
    jq -n --arg c "$2" '{hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: {command: $c}}' \
      | env -i PATH=${pkgs.gnugrep}/bin:${pkgs.coreutils}/bin CLAUDE_PLUGIN_ROOT=${plugin} \
          ''${1:+AGENT_HOOK_MODES=$1} ${pkgs.bash}/bin/bash ${plugin}/hooks/check-guard.sh
  }

  mode_of() {
    env -i PATH=${pkgs.coreutils}/bin ''${1:+AGENT_HOOK_MODES=$1} \
      ${pkgs.bash}/bin/bash ${plugin}/lib/hook-mode.sh "$2"
  }

  got=$(run_hook ${modesBlock} 'echo forbidden')
  echo "$got" | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null \
    || fail "block mode did not block: $got"
  got=$(run_hook ${modesBlock} 'echo fine')
  test -z "$got" || fail "block mode produced output on harmless command: $got"

  got=$(run_hook ${modesLegacyDeny} 'echo forbidden')
  echo "$got" | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null \
    || fail "legacy deny mode did not normalize to block: $got"

  got=$(run_hook ${modesRemind} 'echo forbidden')
  echo "$got" | jq -e '(.hookSpecificOutput | has("permissionDecision") | not) and (.hookSpecificOutput.additionalContext | contains("would have been blocked"))' >/dev/null \
    || fail "remind mode did not add context only: $got"

  got=$(run_hook ${modesOff} 'echo forbidden')
  test -z "$got" || fail "off mode produced output: $got"

  test "$(mode_of ${modesBlock} check-guard)" = "block" || fail "direct invocation block"
  test "$(mode_of ${modesReview} check-guard)" = "review" || fail "direct invocation review"
  test "$(mode_of ${modesLegacyDeny} check-guard)" = "block" || fail "direct invocation legacy deny -> block"
  test "$(mode_of ${modesRemind} check-guard)" = "remind" || fail "direct invocation remind"
  test "$(mode_of ${modesOff} check-guard)" = "off" || fail "direct invocation off"
  test "$(mode_of ${modesEmpty} check-guard)" = "remind" || fail "empty map falls back to remind"
  test "$(mode_of "" check-guard)" = "remind" || fail "unset env falls back to remind"
  test "$(mode_of /nonexistent/hook-modes.json check-guard)" = "remind" || fail "missing file falls back to remind"
  test "$(mode_of ${modesInvalid} check-guard)" = "remind" || fail "invalid mode falls back to remind"

  touch $out
''
