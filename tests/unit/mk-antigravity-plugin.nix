# Verifies lib.mkAntigravityPlugin: passthru metadata, include filtering, excludeSkills,
# valid mcp_config.json and root hooks.json, opt-in hookModeHelper, and build failures on
# invalid JSON or misplaced hooks/hooks.json.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  defaultBuild = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin;
  };
  filteredWithHookHelper = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin;
    include = [
      "plugin.json"
      "mcp_config.json"
      "hooks.json"
      "skills"
    ];
    excludeSkills = [ "beta" ];
    hookModeHelper = true;
    postPatch = "echo patched > patched.txt";
  };
  misplacedHooks = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin;
    postPatch = ''
      rm -f hooks.json
      mkdir -p hooks
      echo '{}' > hooks/hooks.json
    '';
  };
  invalidMcpJson = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin;
    postPatch = ''
      echo '{invalid' > mcp_config.json
    '';
  };
in
assert lib.assertMsg (
  defaultBuild.antigravityPluginName == "agent-plugins-nix-antigravity-fixture"
) "antigravityPluginName mismatch";
assert lib.assertMsg (defaultBuild.version == "2.0.0") "version mismatch";
assert lib.assertMsg (
  defaultBuild.name == "antigravity-plugin-agent-plugins-nix-antigravity-fixture-2.0.0"
) "derivation name mismatch";
pkgs.runCommand "check-mk-antigravity-plugin" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  assert_exists ${defaultBuild}/plugin.json "default plugin.json"
  assert_exists ${defaultBuild}/mcp_config.json "default mcp_config.json"
  assert_exists ${defaultBuild}/hooks.json "default root hooks.json"
  assert_missing ${defaultBuild}/lib/hook-mode.sh "hookModeHelper defaults to false"

  assert_exists ${filteredWithHookHelper}/skills/alpha/SKILL.md "filtered keeps alpha"
  assert_missing ${filteredWithHookHelper}/skills/beta "excludeSkills removed beta"
  assert_missing ${filteredWithHookHelper}/extra-ignored.txt "include excluded extra-ignored.txt"
  assert_exists ${filteredWithHookHelper}/patched.txt "postPatch ran"
  assert_exists ${filteredWithHookHelper}/lib/hook-mode.sh "opt-in hookModeHelper injected"
  if grep -q '@jq@' ${filteredWithHookHelper}/lib/hook-mode.sh; then
    fail "hook-mode.sh still contains @jq@"
  fi

  # Misplaced hooks/hooks.json without root hooks.json must fail.
  set +e
  (
    export out="$TMPDIR/bad-hooks"
    export postPatch=${lib.escapeShellArg misplacedHooks.postPatch}
    set -e
    eval ${lib.escapeShellArg misplacedHooks.buildCommand}
  ) >"$TMPDIR/misplaced.log" 2>&1
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    fail "expected misplaced hooks/hooks.json build to fail"
  fi
  grep -q "hooks/hooks.json" "$TMPDIR/misplaced.log" || fail "misplaced hooks error message missing: $(cat "$TMPDIR/misplaced.log")"

  # Invalid mcp_config.json must fail jq validation.
  set +e
  (
    export out="$TMPDIR/bad-json"
    export postPatch=${lib.escapeShellArg invalidMcpJson.postPatch}
    set -e
    eval ${lib.escapeShellArg invalidMcpJson.buildCommand}
  ) >"$TMPDIR/invalid-json.log" 2>&1
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    fail "expected invalid mcp_config.json build to fail"
  fi

  touch $out
''
