# A flake-parts module for a repository that is, or holds, an OpenCode plugin: it builds the
# plugin with lib.mkOpenCodePlugin as packages.<packageName>, and, when the consumer also imports
# numtide devshell's flake module, adds an `opencode-plugin-build` command.
{ self }:
{ flake-parts-lib, lib, ... }:
let
  inherit (lib) mkEnableOption mkOption types;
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
      cfg = config.agent-plugins.openCodePlugin;
    in
    {
      options.agent-plugins.openCodePlugin = {
        enable = mkEnableOption "building the repository's OpenCode plugin as a package";
        src = mkOption {
          type = types.path;
          description = "Single .js/.ts file or directory containing package.json.";
        };
        name = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Override plugin name instead of reading package.json or filename.";
        };
        version = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Override plugin version instead of reading package.json.";
        };
        entry = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Override entry point instead of reading package.json main.";
        };
        include = mkOption {
          type = types.nullOr (types.listOf types.str);
          default = null;
          description = "Relative paths copied into a directory plugin derivation; null copies all of src.";
        };
        postPatch = mkOption {
          type = types.lines;
          default = "";
          description = "Shell run in the plugin's copy after copying files (e.g. injecting pre-bundled JS/TS assets).";
        };
        packageName = mkOption {
          type = types.str;
          default = "opencode-plugin";
          description = "The name of the package the plugin is built as.";
        };
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          {
            packages.${cfg.packageName} = self.lib.mkOpenCodePlugin pkgs {
              inherit (cfg)
                src
                name
                version
                entry
                include
                postPatch
                ;
            };
          }
          (lib.optionalAttrs (options ? devshells) {
            devshells.default.commands = [
              {
                category = "build";
                name = "opencode-plugin-build";
                help = "build the OpenCode plugin (${cfg.packageName}) into result-opencode-plugin";
                command = ''nix build "$PRJ_ROOT#${cfg.packageName}" --out-link "$PRJ_ROOT/result-opencode-plugin"'';
              }
            ];
          })
        ]
      );
    }
  );
}
