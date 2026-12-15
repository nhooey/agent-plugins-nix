# Verifies flakeModules.antigravityPlugin via flake-parts.lib.mkFlake both without and with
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
            src = ../fixtures/antigravity-plugin;
            hookModeHelper = true;
          };
          legacyPackages.devshellCommands = if withDevshells then config.devshells.default.commands else [ ];
        };
    };

  withoutDevshell = evalConsumer { withDevshells = false; };
  withDevshell = evalConsumer { withDevshells = true; };
  pkgWithout = withoutDevshell.packages.${system}.antigravity-plugin;
  pkgWith = withDevshell.packages.${system}.antigravity-plugin;
  cmds = withDevshell.legacyPackages.${system}.devshellCommands;
in
assert lib.assertMsg (
  pkgWithout.antigravityPluginName == "agent-plugins-nix-antigravity-fixture"
) "withoutDevshell plugin name";
assert lib.assertMsg (
  pkgWith.antigravityPluginName == "agent-plugins-nix-antigravity-fixture"
) "withDevshell plugin name";
assert lib.assertMsg (lib.any (
  c: c.name == "antigravity-plugin-build" && c.category == "build"
) cmds) "antigravity-plugin-build command not registered";
pkgs.runCommand "check-antigravity-plugin-flake-module" { } ''
  source ${helpers}

  assert_exists ${pkgWithout}/plugin.json "withoutDevshell plugin.json"
  assert_exists ${pkgWithout}/lib/hook-mode.sh "hookModeHelper enabled through module"
  assert_missing ${pkgWithout}/extra-ignored.txt "default include filter applied"
  assert_exists ${pkgWith}/plugin.json "withDevshell plugin.json"

  touch $out
''
