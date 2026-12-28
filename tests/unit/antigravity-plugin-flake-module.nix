# Verifies flakeModules.antigravityPlugin via flake-parts.lib.mkFlake both without and with
# a devshells option declared, checks the expanded default include list on an Agent Plugins
# 1.0.0 fixture with .antigravity-plugin/plugin.json precedence, and builds the packages.
{
  self,
  inputs,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  system = pkgs.stdenv.hostPlatform.system;

  evalConsumer =
    {
      withDevshells,
      src ? ../fixtures/antigravity-plugin,
      hookModeHelper ? true,
    }:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ system ];
      imports = [
        self.flakeModules.antigravityPlugin
      ]
      ++ lib.optional withDevshells (
        { flake-parts-lib, ... }:
        {
          options.perSystem = flake-parts-lib.mkPerSystemOption {
            options.devshells.default.commands = lib.mkOption {
              type = lib.types.listOf lib.types.attrs;
              default = [ ];
            };
          };
        }
      );

      perSystem =
        { config, ... }:
        {
          agent-plugins.antigravityPlugin = {
            enable = true;
            inherit src hookModeHelper;
          };
          legacyPackages.devshellCommands = if withDevshells then config.devshells.default.commands else [ ];
        };
    };

  withoutDevshell = evalConsumer { withDevshells = false; };
  withDevshell = evalConsumer { withDevshells = true; };
  specConsumer = evalConsumer {
    withDevshells = false;
    src = ../fixtures/antigravity-plugin-spec;
    hookModeHelper = false;
  };
  pkgWithout = withoutDevshell.packages.${system}.antigravity-plugin;
  pkgWith = withDevshell.packages.${system}.antigravity-plugin;
  pkgSpec = specConsumer.packages.${system}.antigravity-plugin;
  cmds = withDevshell.legacyPackages.${system}.devshellCommands;

  expectedSpecPaths = [
    ".antigravity-plugin/plugin.json"
    "plugin.json"
    "mcp.json"
    "com.google.antigravity/mcp_config.json"
    "hooks.json"
    "agents/reviewer.md"
    "agents.json"
    "skills/alpha/SKILL.md"
    "skills.json"
    "rules/AGENTS.md"
    "rules.json"
    "sidecars/helper.txt"
    "themes/dark.json"
    "auth.json"
    "assets/logo.svg"
    "scripts/check.sh"
  ];
in
assert lib.assertMsg (
  pkgWithout.antigravityPluginName == "agent-plugins-nix-antigravity-fixture"
) "withoutDevshell plugin name";
assert lib.assertMsg (
  pkgWith.antigravityPluginName == "agent-plugins-nix-antigravity-fixture"
) "withDevshell plugin name";
assert lib.assertMsg (
  pkgSpec.antigravityPluginName == "agent-plugins-nix-antigravity-spec-fixture"
) "specConsumer plugin name should come from .antigravity-plugin/plugin.json";
assert lib.assertMsg (lib.any (
  c: c.name == "antigravity-plugin-build" && c.category == "build"
) cmds) "antigravity-plugin-build command not registered";
pkgs.runCommand "check-antigravity-plugin-flake-module" { } ''
  source ${helpers}

  assert_exists ${pkgWithout}/plugin.json "withoutDevshell plugin.json"
  assert_exists ${pkgWithout}/lib/hook-mode.sh "hookModeHelper enabled through module"
  assert_missing ${pkgWithout}/extra-ignored.txt "default include filter applied"
  assert_exists ${pkgWith}/plugin.json "withDevshell plugin.json"

  ${lib.concatMapStrings (p: ''
    assert_exists ${pkgSpec}/${lib.escapeShellArg p} "default include copies ${p}"
  '') expectedSpecPaths}
  assert_missing ${pkgSpec}/extra-ignored.txt "spec default include excludes extra-ignored.txt"
  assert_missing ${pkgSpec}/.claude-plugin "spec default include excludes sibling harness manifest"

  touch $out
''
