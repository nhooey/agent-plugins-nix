# Verifies darwinModules.default via standalone nixpkgs.lib.evalModules stubs:
# - Claude Code managed-settings drop-in generation, plugins->managedPlugins rename warning,
#   duplicate plugin assertions, and extraSettings conflict assertions.
# - Optional per-user Antigravity, Codex, and OpenCode activation into the configured user home.
{
  self,
  pkgs,
  helpers,
  evalConfig,
  activationText,
}:
let
  inherit (pkgs) lib;
  claudeA = self.lib.mkClaudePlugin pkgs { src = ../fixtures/claude-plugin; };
  claudeB = self.lib.mkClaudePlugin pkgs { src = ../fixtures/claude-plugin-b; };
  trimmedClaudeA = claudeA.override { excludeSkills = [ "beta" ]; };
  agA = self.lib.mkAntigravityPlugin pkgs { src = ../fixtures/antigravity-plugin; };
  cxA = self.lib.mkCodexPlugin pkgs { src = ../fixtures/codex-plugin; };
  ocSingle = self.lib.mkOpenCodePlugin pkgs {
    src = ../fixtures/opencode-single.js;
    version = "0.1.0";
  };

  rulebook = {
    name = "no-force-push";
    rules = [
      {
        command = "git";
        args = [
          "push"
          "--force"
        ];
      }
    ];
  };

  failedAssertions =
    cfg: map (a: a.message) (lib.filter (a: !a.assertion) (evalConfig cfg).assertions);

  enabledCfg = {
    enable = true;
    managedPlugins = [ claudeA ];
    userPlugins = [ claudeB ];
    marketplaceName = "check-market";
    marketplaceOwner = "check-owner";
    dropInName = "50-check.json";
    ccSafetyNet = {
      rulebooks = [ rulebook ];
      transparentWrappers = [ "nix" ];
    };
    hookModes = {
      check-guard = "block";
      check-lint = "off";
    };
    extraSettings = {
      env.CHECK_VAR = "1";
      permissions.deny = [ "Bash(rm -rf /)" ];
    };
  };
  enabled = pkgs.writeText "activation-enabled" (activationText enabledCfg);

  oldNameCfg = {
    enable = true;
    plugins = [ claudeB ];
  };
  oldName = pkgs.writeText "activation-old-name" (activationText oldNameCfg);
  oldNameWarnings = (evalConfig oldNameCfg).warnings;

  legacyHookModeCfg = {
    enable = true;
    managedPlugins = [ claudeA ];
    hookModes = {
      check-guard = "deny";
      check-lint = "off";
    };
  };
  legacyHookMode = pkgs.writeText "activation-legacy-hook-mode" (activationText legacyHookModeCfg);
  legacyHookModeWarnings = (evalConfig legacyHookModeCfg).warnings;

  bothNames = pkgs.writeText "activation-both-names" (activationText {
    enable = true;
    plugins = [ claudeB ];
    managedPlugins = [ claudeA ];
  });

  acrossLists = failedAssertions {
    enable = true;
    managedPlugins = [ claudeA ];
    userPlugins = [ trimmedClaudeA ];
  };
  withinOneList = failedAssertions {
    enable = true;
    managedPlugins = [
      claudeA
      claudeA
    ];
  };
  extraEnables =
    value:
    failedAssertions {
      enable = true;
      marketplaceName = "check-market";
      managedPlugins = [ claudeA ];
      userPlugins = [ claudeB ];
      extraSettings.enabledPlugins."agent-plugins-nix-fixture-b@check-market" = value;
    };

  multiRuntimeCfg = {
    enable = true;
    managedPlugins = [ claudeA ];
    user = "alice";
    antigravity = {
      enable = true;
      plugins = [ agA ];
    };
    codex = {
      enable = true;
      plugins = [ cxA ];
      preinstallPlugins = [ cxA ];
    };
    opencode = {
      enable = true;
      plugins = [ ocSingle ];
    };
  };
  multiRuntime = pkgs.writeText "activation-multi-runtime" (activationText multiRuntimeCfg);

  antigravityNoPluginsDirCfg = {
    user = "alice";
    antigravity = {
      enable = true;
      plugins = [ agA ];
      linkIntoPluginsDir = false;
    };
  };
  antigravityNoPluginsDir = pkgs.writeText "activation-antigravity-no-plugins-dir" (
    activationText antigravityNoPluginsDirCfg
  );

  missingUser = failedAssertions {
    antigravity = {
      enable = true;
      plugins = [ agA ];
    };
  };

  disabled = activationText {
    enable = false;
    managedPlugins = [ claudeA ];
  };

  namesOnce =
    name: messages:
    lib.length messages == 1 && lib.length (lib.splitString name (lib.head messages)) == 2;
  dropIns = "/Library/Application Support/ClaudeCode/managed-settings.d";
in
assert lib.assertMsg (disabled == "") "disabled darwin module still writes an activation script";
assert lib.assertMsg (
  failedAssertions enabledCfg == [ ]
) "disjoint managedPlugins and userPlugins failed an assertion";
assert lib.assertMsg (failedAssertions multiRuntimeCfg == [ ])
  "valid multi-runtime darwin config failed assertions: ${builtins.toJSON (failedAssertions multiRuntimeCfg)}";
assert lib.assertMsg (failedAssertions antigravityNoPluginsDirCfg == [ ])
  "valid linkIntoPluginsDir = false darwin config failed assertions: ${builtins.toJSON (failedAssertions antigravityNoPluginsDirCfg)}";
assert lib.assertMsg (
  lib.length missingUser == 1
) "enabling per-user runtime without user/primaryUser should fail an assertion";
assert lib.assertMsg (namesOnce "agent-plugins-nix-fixture" acrossLists)
  "duplicate plugin across managedPlugins and userPlugins should fail one assertion";
assert lib.assertMsg (namesOnce "agent-plugins-nix-fixture" withinOneList)
  "duplicate plugin within managedPlugins should fail one assertion";
assert lib.assertMsg (namesOnce "agent-plugins-nix-fixture-b@check-market" (
  extraEnables true
)) "extraSettings enabling a user plugin should fail one assertion";
assert lib.assertMsg (namesOnce "agent-plugins-nix-fixture-b@check-market" (
  extraEnables false
)) "extraSettings disabling a user plugin should fail one assertion";
assert lib.assertMsg (
  (evalConfig enabledCfg).warnings == [ ]
) "canonical managedPlugins config should not emit deprecation warnings";
assert lib.assertMsg (lib.any (
  w: lib.hasInfix "services.agent-plugins.plugins" w && lib.hasInfix "managedPlugins" w
) oldNameWarnings) "old plugins alias should warn of rename";
assert lib.assertMsg (lib.any (
  w: lib.hasInfix "check-guard" w && lib.hasInfix "deny" w && lib.hasInfix "block" w
) legacyHookModeWarnings) "legacy deny hookMode should emit deprecation warning";
pkgs.runCommand "check-darwin-module" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  settings_of() {
    line=$(grep -F '"${dropIns}/'"$2"'"' "$1") || fail "$1 doesn't install ${dropIns}/$2: $(cat "$1")"
    echo "$line" | grep -o '/nix/store/[^ ]*-claude-agent-plugins.json'
  }

  s=$(settings_of ${enabled} 50-check.json)
  assert_json "$s" '.enabledPlugins == {"agent-plugins-nix-fixture@check-market": true}' "enabledPlugins holds managed plugin only"
  assert_json "$s" '.extraKnownMarketplaces | keys == ["check-market"]' "one known marketplace"
  market=$(jq -r '.extraKnownMarketplaces["check-market"].source.path' "$s")
  assert_json "$market/.claude-plugin/marketplace.json" \
    '.name == "check-market" and .owner.name == "check-owner" and ([.plugins[].name] == ["agent-plugins-nix-fixture", "agent-plugins-nix-fixture-b"])' \
    "marketplace lists managed and user plugins"
  home=$(jq -r '.env.CC_SAFETY_NET_HOME' "$s")
  assert_json "$home/rules/rule.json" '.rules == ["no-force-push"] and .transparent_wrappers == ["nix"]' \
    "CC_SAFETY_NET_HOME rule.json"
  modes=$(jq -r '.env.AGENT_HOOK_MODES' "$s")
  assert_json "$modes" '. == {"check-guard": "block", "check-lint": "off"}' "AGENT_HOOK_MODES canonical json"
  assert_json "$s" '.env.CHECK_VAR == "1"' "extraSettings env merged"
  assert_json "$s" '.permissions.deny == ["Bash(rm -rf /)"]' "extraSettings permissions merged"

  s_legacy=$(settings_of ${legacyHookMode} 40-agent-plugins.json)
  legacy_modes=$(jq -r '.env.AGENT_HOOK_MODES' "$s_legacy")
  assert_json "$legacy_modes" '. == {"check-guard": "block", "check-lint": "off"}' \
    "AGENT_HOOK_MODES normalizes legacy deny to block"

  s=$(settings_of ${oldName} 40-agent-plugins.json)
  assert_json "$s" '.enabledPlugins == {"agent-plugins-nix-fixture-b@nix-pinned": true}' "old plugins alias works"
  assert_json "$s" '.env | keys == ["AGENT_HOOK_MODES"]' "no CC_SAFETY_NET_HOME without rulebooks"

  s=$(settings_of ${bothNames} 40-agent-plugins.json)
  assert_json "$s" '.enabledPlugins == {"agent-plugins-nix-fixture@nix-pinned": true, "agent-plugins-nix-fixture-b@nix-pinned": true}' \
    "old plugins alias merges with managedPlugins"

  grep -Fq "/Users/alice/.gemini/config/plugins.json" ${multiRuntime} \
    || fail "multi-runtime activation missing antigravity plugins.json link"
  grep -Fq "/Users/alice/.gemini/config/plugins/agent-plugins-nix-antigravity-fixture" ${multiRuntime} \
    || fail "multi-runtime activation missing antigravity plugins dir link"
  grep -Fq "/Users/alice/.gemini/config/plugins.json" ${antigravityNoPluginsDir} \
    || fail "linkIntoPluginsDir = false activation missing antigravity plugins.json link"
  if grep -Fq "/Users/alice/.gemini/config/plugins/agent-plugins-nix-antigravity-fixture" ${antigravityNoPluginsDir}; then
    fail "linkIntoPluginsDir = false should not link into .gemini/config/plugins/"
  fi
  grep -Fq "/Users/alice/.agents/plugins/marketplace.json" ${multiRuntime} \
    || fail "multi-runtime activation missing codex marketplace.json link"
  grep -Fq "/Users/alice/.codex/plugins/agent-plugins-nix-codex-fixture" ${multiRuntime} \
    || fail "multi-runtime activation missing codex preinstall link"
  grep -Fq "/Users/alice/.config/opencode/plugins/opencode-single.js" ${multiRuntime} \
    || fail "multi-runtime activation missing opencode plugin link"

  touch $out
''
