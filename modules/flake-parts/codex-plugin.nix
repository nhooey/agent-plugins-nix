# A flake-parts module for a repository that is, or holds, an OpenAI Codex plugin: it builds the
# plugin folder with lib.mkCodexPlugin as packages.<packageName>, and, when the consumer also
# imports numtide devshell's flake module, adds a `codex-plugin-build` command.
{ self }:
{ flake-parts-lib, lib, ... }:
let
  inherit (lib) mkEnableOption mkOption types;
  harnessSpecs = import ../../lib/harness-specs.nix {
    inherit lib;
    registry = self.inputs.agent-harness-specs.lib.registry;
  };
  spec = harnessSpecs.codex;
in
{
  options.perSystem = flake-parts-lib.mkPerSystemOption (
    {
      config,
      options,
      pkgs,
      ...
    }:
    let
      cfg = config.agent-plugins.codexPlugin;
    in
    {
      options.agent-plugins.codexPlugin = {
        enable = mkEnableOption "building the repository's Codex plugin as a package";
        src = mkOption {
          type = types.path;
          description = "The plugin's root, holding ${lib.concatStringsSep " or " spec.manifestCandidates}, as a path such as ./.";
        };
        include = mkOption {
          type = types.listOf types.str;
          default = lib.unique (
            spec.manifestCandidates
            ++ spec.mcpManifestPaths
            ++ [
              spec.skillsDir
              "scripts"
            ]
          );
          description = "Paths relative to `src` copied into the plugin; one that doesn't exist is skipped.";
        };
        hookModeHelper = mkOption {
          type = types.bool;
          default = false;
          description = "Whether to inject lib/hook-mode.sh with pinned jq into the plugin.";
        };
        postPatch = mkOption {
          type = types.lines;
          default = "";
          description = "Shell run in the plugin's copy after copying files (and optional hook-mode helper injection).";
        };
        packageName = mkOption {
          type = types.str;
          default = "codex-plugin";
          description = "The name of the package the plugin is built as.";
        };
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          {
            packages.${cfg.packageName} = self.lib.mkCodexPlugin pkgs {
              inherit (cfg)
                src
                include
                hookModeHelper
                postPatch
                ;
            };
          }
          (lib.optionalAttrs (options ? devshells) {
            devshells.default.commands = [
              {
                category = "build";
                name = "codex-plugin-build";
                help = "build the Codex plugin (${cfg.packageName}) into result-codex-plugin";
                command = ''nix build "$PRJ_ROOT#${cfg.packageName}" --out-link "$PRJ_ROOT/result-codex-plugin"'';
              }
            ];
          })
        ]
      );
    }
  );
}
