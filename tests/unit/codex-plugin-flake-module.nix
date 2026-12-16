# Verifies flakeModules.codexPlugin via flake-parts.lib.mkFlake both without and with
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
        self.flakeModules.codexPlugin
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
          agent-plugins.codexPlugin = {
            enable = true;
            src = ../fixtures/codex-plugin;
          };
          legacyPackages.devshellCommands = if withDevshells then config.devshells.default.commands else [ ];
        };
    };

  withoutDevshell = evalConsumer { withDevshells = false; };
  withDevshell = evalConsumer { withDevshells = true; };
  pkgWithout = withoutDevshell.packages.${system}.codex-plugin;
  pkgWith = withDevshell.packages.${system}.codex-plugin;
  cmds = withDevshell.legacyPackages.${system}.devshellCommands;
in
assert lib.assertMsg (
  pkgWithout.codexPluginName == "agent-plugins-nix-codex-fixture"
) "withoutDevshell plugin name";
assert lib.assertMsg (
  pkgWith.codexPluginName == "agent-plugins-nix-codex-fixture"
) "withDevshell plugin name";
assert lib.assertMsg (lib.any (
  c: c.name == "codex-plugin-build" && c.category == "build"
) cmds) "codex-plugin-build command not registered";
pkgs.runCommand "check-codex-plugin-flake-module" { } ''
  source ${helpers}

  assert_exists ${pkgWithout}/plugin.json "withoutDevshell plugin.json"
  assert_missing ${pkgWithout}/extra-ignored.txt "default include filter applied"
  assert_missing ${pkgWithout}/lib/hook-mode.sh "hookModeHelper defaults to false"
  assert_exists ${pkgWith}/plugin.json "withDevshell plugin.json"

  touch $out
''
