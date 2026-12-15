# Verifies flakeModules.claudePlugin via flake-parts.lib.mkFlake both without and with
# a devshells option declared, and builds the resulting package.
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
    { withDevshells }:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ system ];
      imports = [
        self.flakeModules.claudePlugin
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
          agent-plugins.claudePlugin = {
            enable = true;
            src = ../fixtures/claude-plugin;
            include = [
              ".claude-plugin/plugin.json"
              "hooks"
            ];
            postPatch = "echo from-module > module-patched.txt";
          };
          legacyPackages.devshellCommands = if withDevshells then config.devshells.default.commands else [ ];
        };
    };

  withoutDevshell = evalConsumer { withDevshells = false; };
  withDevshell = evalConsumer { withDevshells = true; };
  pkgWithout = withoutDevshell.packages.${system}.plugin;
  pkgWith = withDevshell.packages.${system}.plugin;
  cmds = withDevshell.legacyPackages.${system}.devshellCommands;
in
assert lib.assertMsg (
  pkgWithout.claudePluginName == "agent-plugins-nix-fixture"
) "withoutDevshell plugin name";
assert lib.assertMsg (
  pkgWith.claudePluginName == "agent-plugins-nix-fixture"
) "withDevshell plugin name";
assert lib.assertMsg (lib.any (
  c: c.name == "plugin-build" && c.category == "build"
) cmds) "plugin-build command not registered when devshells option exists";
pkgs.runCommand "check-claude-plugin-flake-module" { } ''
  source ${helpers}

  assert_exists ${pkgWithout}/.claude-plugin/plugin.json "withoutDevshell manifest"
  assert_exists ${pkgWithout}/module-patched.txt "postPatch ran"
  assert_missing ${pkgWithout}/extra-ignored.txt "include filter applied"
  assert_exists ${pkgWith}/.claude-plugin/plugin.json "withDevshell manifest"

  touch $out
''
