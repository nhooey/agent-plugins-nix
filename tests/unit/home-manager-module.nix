# Verifies homeManagerModules.default via standalone nixpkgs.lib.evalModules with minimal
# home.file, home.sessionVariables, warnings, and assertions stubs (no home-manager flake input).
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;

  evalHm =
    cfg:
    (lib.evalModules {
      modules = [
        self.homeManagerModules.default
        {
          options = {
            home.file = lib.mkOption {
              type = lib.types.attrsOf (
                lib.types.submodule {
                  options.source = lib.mkOption {
                    type = lib.types.path;
                  };
                }
              );
              default = { };
            };
            home.sessionVariables = lib.mkOption {
              type = lib.types.attrsOf lib.types.str;
              default = { };
            };
            warnings = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
            };
            assertions = lib.mkOption {
              type = lib.types.listOf lib.types.unspecified;
              default = [ ];
            };
          };
          config = {
            _module.args.pkgs = pkgs;
            services.agent-plugins = cfg;
          };
        }
      ];
    }).config;

  failedAssertions = cfg: map (a: a.message) (lib.filter (a: !a.assertion) (evalHm cfg).assertions);

  agA = self.lib.mkAntigravityPlugin pkgs { src = ../fixtures/antigravity-plugin; };
  agB = self.lib.mkAntigravityPlugin pkgs { src = ../fixtures/antigravity-plugin-b; };
  cxA = self.lib.mkCodexPlugin pkgs { src = ../fixtures/codex-plugin; };
  cxB = self.lib.mkCodexPlugin pkgs { src = ../fixtures/codex-plugin-nested; };
  ocSingle = self.lib.mkOpenCodePlugin pkgs {
    src = ../fixtures/opencode-single.js;
    version = "0.1.0";
  };
  ocDir = self.lib.mkOpenCodePlugin pkgs { src = ../fixtures/opencode-dir; };

  disabled = evalHm { };
  enabledCfg = {
    antigravity = {
      enable = true;
      plugins = [
        agA
        agB
      ];
      inherits = [ { path = "~/shared-plugins.json"; } ];
      extraEntries = [ { path = "~/local-plugins"; } ];
    };
    codex = {
      enable = true;
      plugins = [ cxA ];
      preinstallPlugins = [ cxB ];
      marketplaceName = "hm-codex";
      marketplaceOwner = "hm-owner";
    };
    opencode = {
      enable = true;
      plugins = [
        ocSingle
        ocDir
      ];
      manageConfig = false;
    };
    hookModes = {
      check-guard = "block";
      audit-hint = "remind";
      reply-lint = "off";
    };
  };
  enabled = evalHm enabledCfg;
  legacyDenyHm = evalHm {
    hookModes = {
      check-guard = "deny";
      reply-lint = "off";
    };
  };
  antigravityDefaults = evalHm {
    antigravity = {
      enable = true;
      plugins = [ agA ];
    };
  };
  antigravityNoPluginsDir = evalHm {
    antigravity = {
      enable = true;
      plugins = [ agA ];
      linkIntoPluginsDir = false;
    };
  };
  opencodeManaged = evalHm {
    opencode = {
      enable = true;
      plugins = [ ocSingle ];
      manageConfig = true;
      extraConfig.theme = "dark";
    };
  };

  dupAntigravity = failedAssertions {
    antigravity = {
      enable = true;
      plugins = [
        agA
        agA
      ];
    };
  };
  dupCodex = failedAssertions {
    codex = {
      enable = true;
      plugins = [
        cxA
        cxA
      ];
    };
  };
  dupOpencode = failedAssertions {
    opencode = {
      enable = true;
      plugins = [
        ocSingle
        ocSingle
      ];
    };
  };
in
assert lib.assertMsg (disabled.home.file == { }) "disabled home-manager module writes home.file";
assert lib.assertMsg (
  disabled.home.sessionVariables == { }
) "disabled home-manager module sets sessionVariables";
assert lib.assertMsg (
  failedAssertions enabledCfg == [ ]
) "valid home-manager config failed assertions: ${builtins.toJSON (failedAssertions enabledCfg)}";
assert lib.assertMsg (
  enabled.warnings == [ ]
) "canonical off/remind/block hookModes should emit no deprecation warnings";
assert lib.assertMsg (lib.any (
  w: lib.hasInfix "check-guard" w && lib.hasInfix "deny" w && lib.hasInfix "block" w
) legacyDenyHm.warnings) "legacy deny hookMode should emit deprecation warning";
assert lib.assertMsg (
  !(enabled.home.file ? ".gemini/config/config.json")
) "antigravity must leave config.json user-owned";
assert lib.assertMsg (
  enabled.home.file ? ".gemini/config/plugins/agent-plugins-nix-antigravity-fixture"
  && enabled.home.file ? ".gemini/config/plugins/agent-plugins-nix-antigravity-fixture-b"
) "antigravity symlinks plugins into .gemini/config/plugins/<name> by default";
assert lib.assertMsg (
  antigravityDefaults.home.file ? ".gemini/config/plugins/agent-plugins-nix-antigravity-fixture"
) "antigravity defaults symlink plugins into .gemini/config/plugins/<name>";
assert lib.assertMsg (
  !(
    antigravityNoPluginsDir.home.file ? ".gemini/config/plugins/agent-plugins-nix-antigravity-fixture"
  )
  && antigravityNoPluginsDir.home.file ? ".gemini/config/plugins.json"
) "antigravity omits .gemini/config/plugins/<name> when linkIntoPluginsDir = false";
assert lib.assertMsg (
  !(enabled.home.file ? ".codex/config.toml")
) "codex must leave config.toml user-owned";
assert lib.assertMsg (
  !(enabled.home.file ? ".config/opencode/opencode.json")
) "opencode must leave opencode.json user-owned when manageConfig = false";
assert lib.assertMsg (
  opencodeManaged.home.file ? ".config/opencode/opencode.json"
) "opencode writes opencode.json when manageConfig = true";
assert lib.assertMsg (
  lib.length dupAntigravity == 1
) "duplicate antigravity plugins should fail one assertion";
assert lib.assertMsg (lib.length dupCodex == 1) "duplicate codex plugins should fail one assertion";
assert lib.assertMsg (
  lib.length dupOpencode == 1
) "duplicate opencode plugins should fail one assertion";
pkgs.runCommand "check-home-manager-module" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  ag_json=${enabled.home.file.".gemini/config/plugins.json".source}
  assert_json "$ag_json" '(.inherits == [{"path": "~/shared-plugins.json"}]) and (.entries | length == 2) and (.entries[1].path == "~/local-plugins")' \
    "antigravity plugins.json structure"
  assert_json ${antigravityDefaults.home.file.".gemini/config/plugins.json".source} \
    '(has("inherits") | not) and (.entries | length == 1)' \
    "antigravity plugins.json omits empty inherits"
  ag_dir=$(jq -r '.entries[0].path' "$ag_json")
  assert_exists "$ag_dir/agent-plugins-nix-antigravity-fixture/plugin.json" "antigravity plugin A in store dir"
  assert_exists "$ag_dir/agent-plugins-nix-antigravity-fixture-b/plugin.json" "antigravity plugin B in store dir"
  assert_exists ${
    enabled.home.file.".gemini/config/plugins/agent-plugins-nix-antigravity-fixture".source
  }/plugin.json "antigravity plugin A linked into .gemini/config/plugins/"
  assert_exists ${
    enabled.home.file.".gemini/config/plugins/agent-plugins-nix-antigravity-fixture-b".source
  }/plugin.json "antigravity plugin B linked into .gemini/config/plugins/"
  [ "${
    enabled.home.file.".gemini/config/plugins/agent-plugins-nix-antigravity-fixture".source
  }" = "$ag_dir/agent-plugins-nix-antigravity-fixture" ] \
    || fail "antigravity plugins dir symlink target should match plugins.json store dir"

  cx_json=${enabled.home.file.".agents/plugins/marketplace.json".source}
  assert_json "$cx_json" '.name == "hm-codex" and .owner.name == "hm-owner" and ([.plugins[].name] == ["agent-plugins-nix-codex-fixture", "agent-plugins-nix-codex-fixture-nested"]) and (.plugins[0].source.path == "./.agents/plugins/plugins/agent-plugins-nix-codex-fixture")' \
    "codex marketplace.json"
  assert_exists ${
    enabled.home.file.".agents/plugins/plugins".source
  }/agent-plugins-nix-codex-fixture/plugin.json \
    "codex marketplace plugins dir"
  assert_exists ${
    enabled.home.file.".codex/plugins/agent-plugins-nix-codex-fixture-nested".source
  }/.codex-plugin/plugin.json \
    "codex preinstalled plugin"

  assert_exists ${enabled.home.file.".config/opencode/plugins/opencode-single.js".source} \
    "opencode single-file plugin"
  assert_exists ${
    enabled.home.file.".config/opencode/plugins/agent-plugins-nix-opencode-dir-fixture".source
  }/package.json \
    "opencode directory plugin"

  assert_json ${opencodeManaged.home.file.".config/opencode/opencode.json".source} \
    '.theme == "dark"' "managed opencode.json"

  assert_json ${enabled.home.sessionVariables.AGENT_HOOK_MODES} \
    '. == {"audit-hint": "remind", "check-guard": "block", "reply-lint": "off"}' "AGENT_HOOK_MODES canonical file"

  assert_json ${legacyDenyHm.home.sessionVariables.AGENT_HOOK_MODES} \
    '. == {"check-guard": "block", "reply-lint": "off"}' "AGENT_HOOK_MODES normalizes legacy deny to block"

  touch $out
''
