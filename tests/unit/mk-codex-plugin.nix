# Verifies lib.mkCodexPlugin: root plugin.json and .codex-plugin/plugin.json fallback,
# .mcp.json JSON validation, include filtering, excludeSkills, and opt-in hookModeHelper.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  rootPlugin = self.lib.mkCodexPlugin pkgs {
    src = ../fixtures/codex-plugin;
    include = [
      "plugin.json"
      ".mcp.json"
      "skills"
    ];
    excludeSkills = [ "beta" ];
    hookModeHelper = true;
  };
  nestedPlugin = self.lib.mkCodexPlugin pkgs {
    src = ../fixtures/codex-plugin-nested;
  };
  badMcp = self.lib.mkCodexPlugin pkgs {
    src = ../fixtures/codex-plugin;
    postPatch = ''
      echo '{broken' > .mcp.json
    '';
  };
  badRootMcp = self.lib.mkCodexPlugin pkgs {
    src = ../fixtures/codex-plugin;
    postPatch = ''
      rm -f .mcp.json
      echo '{broken' > mcp.json
    '';
  };
in
assert lib.assertMsg (
  rootPlugin.codexPluginName == "agent-plugins-nix-codex-fixture"
) "root codexPluginName";
assert lib.assertMsg (rootPlugin.version == "1.0.0") "root version";
assert lib.assertMsg (
  nestedPlugin.codexPluginName == "agent-plugins-nix-codex-fixture-nested"
) "nested codexPluginName";
assert lib.assertMsg (nestedPlugin.version == "0.3.0") "nested version";
pkgs.runCommand "check-mk-codex-plugin" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  assert_exists ${rootPlugin}/plugin.json "root plugin.json"
  assert_exists ${rootPlugin}/.mcp.json "root .mcp.json"
  assert_exists ${rootPlugin}/skills/alpha/SKILL.md "kept alpha skill"
  assert_missing ${rootPlugin}/skills/beta "excluded beta skill"
  assert_missing ${rootPlugin}/extra-ignored.txt "include excluded extra-ignored.txt"
  assert_exists ${rootPlugin}/lib/hook-mode.sh "opt-in hookModeHelper injected"

  assert_exists ${nestedPlugin}/.codex-plugin/plugin.json "nested manifest"
  assert_missing ${nestedPlugin}/lib/hook-mode.sh "hookModeHelper defaults to false"

  set +e
  (
    export out="$TMPDIR/bad-codex-mcp"
    export postPatch=${lib.escapeShellArg badMcp.postPatch}
    set -e
    eval ${lib.escapeShellArg badMcp.buildCommand}
  ) >"$TMPDIR/bad-mcp.log" 2>&1
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    fail "expected invalid .mcp.json build to fail"
  fi

  set +e
  (
    export out="$TMPDIR/bad-codex-root-mcp"
    export postPatch=${lib.escapeShellArg badRootMcp.postPatch}
    set -e
    eval ${lib.escapeShellArg badRootMcp.buildCommand}
  ) >"$TMPDIR/bad-root-mcp.log" 2>&1
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    fail "expected invalid mcp.json build to fail"
  fi

  touch $out
''
