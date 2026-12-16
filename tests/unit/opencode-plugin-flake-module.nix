# Verifies flakeModules.openCodePlugin via flake-parts.lib.mkFlake both without and with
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
        self.flakeModules.openCodePlugin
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
          agent-plugins.openCodePlugin = {
            enable = true;
            src = ../fixtures/opencode-dir;
            include = [
              "package.json"
              "index.js"
            ];
          };
          legacyPackages.devshellCommands = if withDevshells then config.devshells.default.commands else [ ];
        };
    };

  withoutDevshell = evalConsumer { withDevshells = false; };
  withDevshell = evalConsumer { withDevshells = true; };
  pkgWithout = withoutDevshell.packages.${system}.opencode-plugin;
  pkgWith = withDevshell.packages.${system}.opencode-plugin;
  cmds = withDevshell.legacyPackages.${system}.devshellCommands;
in
assert lib.assertMsg (
  pkgWithout.openCodePluginName == "agent-plugins-nix-opencode-dir-fixture"
) "withoutDevshell plugin name";
assert lib.assertMsg (
  pkgWith.openCodePluginName == "agent-plugins-nix-opencode-dir-fixture"
) "withDevshell plugin name";
assert lib.assertMsg (lib.any (
  c: c.name == "opencode-plugin-build" && c.category == "build"
) cmds) "opencode-plugin-build command not registered";
pkgs.runCommand "check-opencode-plugin-flake-module" { } ''
  source ${helpers}

  assert_exists ${pkgWithout}/package.json "withoutDevshell package.json"
  assert_exists ${pkgWithout}/index.js "withoutDevshell index.js"
  assert_missing ${pkgWithout}/extra-ignored.txt "include filter applied"
  assert_exists ${pkgWith}/package.json "withDevshell package.json"

  touch $out
''
