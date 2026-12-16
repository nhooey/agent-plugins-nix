# Verifies lib.mkClaudePlugin: manifest metadata, include filtering, excludeSkills,
# lib/hook-mode.sh injection with pinned jq, and postPatch.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  full = self.lib.mkClaudePlugin pkgs {
    src = ../fixtures/claude-plugin;
    postPatch = ''
      echo patched > patched.txt
    '';
  };
  filtered = self.lib.mkClaudePlugin pkgs {
    src = ../fixtures/claude-plugin;
    include = [
      ".claude-plugin/plugin.json"
      "skills"
      "does-not-exist"
    ];
    excludeSkills = [ "beta" ];
  };
  overridden = full.override {
    excludeSkills = [ "alpha" ];
  };
in
assert lib.assertMsg (
  full.claudePluginName == "agent-plugins-nix-fixture"
) "claudePluginName mismatch";
assert lib.assertMsg (full.version == "1.2.3") "version mismatch";
assert lib.assertMsg (
  full.name == "claude-plugin-agent-plugins-nix-fixture-1.2.3"
) "derivation name mismatch";
assert lib.assertMsg (
  overridden.claudePluginName == "agent-plugins-nix-fixture"
) "overridden claudePluginName mismatch";
pkgs.runCommand "check-mk-claude-plugin" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  assert_exists ${full}/.claude-plugin/plugin.json "full plugin manifest"
  assert_exists ${full}/skills/alpha/SKILL.md "full plugin alpha skill"
  assert_exists ${full}/skills/beta/SKILL.md "full plugin beta skill"
  assert_exists ${full}/extra-ignored.txt "full plugin keeps unfiltered files"
  assert_exists ${full}/patched.txt "postPatch ran"
  assert_exists ${full}/lib/hook-mode.sh "hook-mode.sh injected"
  if grep -q '@jq@' ${full}/lib/hook-mode.sh; then
    fail "hook-mode.sh still contains @jq@"
  fi

  assert_exists ${filtered}/.claude-plugin/plugin.json "filtered plugin manifest"
  assert_exists ${filtered}/skills/alpha/SKILL.md "filtered plugin keeps alpha"
  assert_missing ${filtered}/skills/beta "excludeSkills removed beta"
  assert_missing ${filtered}/extra-ignored.txt "include filtering excluded extra-ignored.txt"

  assert_missing ${overridden}/skills/alpha "override excludeSkills removed alpha"
  assert_exists ${overridden}/skills/beta/SKILL.md "override kept beta"

  touch $out
''
