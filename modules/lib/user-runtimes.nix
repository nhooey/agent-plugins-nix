# Shared option schemas, assertions, and store artifacts for per-user runtimes
# (Antigravity, Codex, OpenCode), reused by both homeManagerModules.default and darwinModules.default.
{ lib }:
let
  internal = import ../../lib/internal.nix { inherit lib; };
in
{
  mkOptions = {
    antigravity = {
      enable = lib.mkEnableOption "Antigravity plugins registered via ~/.gemini/config/plugins.json";

      plugins = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        description = ''
          Antigravity plugin derivations (from lib.mkAntigravityPlugin, or any derivation with
          passthru.antigravityPluginName) combined into a flat store directory and registered
          in ~/.gemini/config/plugins.json.
        '';
      };

      inherits = lib.mkOption {
        type = lib.types.listOf lib.types.attrs;
        default = [ ];
        description = ''
          List of Antigravity path-entry objects (`{ path = "..."; include_only = [...]; exclude = [...]; }`)
          written to the `inherits` key of ~/.gemini/config/plugins.json. Omitted when empty.
        '';
      };

      extraEntries = lib.mkOption {
        type = lib.types.listOf lib.types.attrs;
        default = [ ];
        description = "Additional path entry objects appended to `entries` in ~/.gemini/config/plugins.json.";
      };
    };

    codex = {
      enable = lib.mkEnableOption "OpenAI Codex plugins registered via ~/.agents/plugins/marketplace.json";

      plugins = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        description = ''
          Codex plugin derivations (from lib.mkCodexPlugin, or any derivation with
          passthru.codexPluginName) included in the local Codex marketplace.
        '';
      };

      preinstallPlugins = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        description = ''
          Codex plugin derivations pre-installed as symlinks under ~/.codex/plugins/<name>
          and included in the local Codex marketplace.
        '';
      };

      marketplaceName = lib.mkOption {
        type = lib.types.str;
        default = "nix-pinned";
        description = "Name of the generated Codex marketplace.";
      };

      marketplaceOwner = lib.mkOption {
        type = lib.types.str;
        default = "nix";
        description = "Owner name written into the generated Codex marketplace manifest.";
      };
    };

    opencode = {
      enable = lib.mkEnableOption "OpenCode plugins linked into ~/.config/opencode/plugins/";

      plugins = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        description = ''
          Pre-bundled OpenCode plugin derivations (from lib.mkOpenCodePlugin) symlinked into
          ~/.config/opencode/plugins/<name>.<ext> (single-file) or ~/.config/opencode/plugins/<name> (directory).
        '';
      };

      manageConfig = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Whether to manage ~/.config/opencode/opencode.json. Disabled by default so user-owned
          OpenCode settings (models, providers, permissions) remain untouched.
        '';
      };

      extraConfig = lib.mkOption {
        type = lib.types.attrs;
        default = { };
        description = "JSON attributes written to ~/.config/opencode/opencode.json when manageConfig is true.";
      };
    };
  };

  mkHookModesOption = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.enum [
        "off"
        "remind"
        "deny"
      ]
    );
    default = { };
    example = {
      scratchpad-guard = "deny";
      reply-lint = "off";
    };
    description = ''
      Each hook's mode, by hook name: `deny` denies the action, `remind` adds context saying
      what it would have denied and lets it run, `off` does nothing. Written to a store file
      referenced by AGENT_HOOK_MODES; a hook reads it through lib/hook-mode.sh.
    '';
  };

  mkArtifacts =
    {
      self,
      pkgs,
      cfg,
    }:
    let
      pluginLib = self.lib;

      antigravityDups = internal.findDuplicateNames (
        map (p: p.antigravityPluginName) cfg.antigravity.plugins
      );

      codexPluginsDups = internal.findDuplicateNames (map (p: p.codexPluginName) cfg.codex.plugins);
      codexPreinstallDups = internal.findDuplicateNames (
        map (p: p.codexPluginName) cfg.codex.preinstallPlugins
      );
      codexPluginsByName = lib.listToAttrs (
        map (p: lib.nameValuePair p.codexPluginName p) cfg.codex.plugins
      );
      codexCrossConflicts = lib.unique (
        map (p: p.codexPluginName) (
          lib.filter (
            p:
            codexPluginsByName ? ${p.codexPluginName}
            && toString codexPluginsByName.${p.codexPluginName} != toString p
          ) cfg.codex.preinstallPlugins
        )
      );
      codexAllDups = lib.unique (codexPluginsDups ++ codexPreinstallDups ++ codexCrossConflicts);
      codexMarketplacePlugins =
        cfg.codex.plugins
        ++ (lib.filter (p: !(codexPluginsByName ? ${p.codexPluginName})) cfg.codex.preinstallPlugins);

      opencodeDups = internal.findDuplicateNames (map (p: p.openCodePluginName) cfg.opencode.plugins);

      antigravityPluginDir = pluginLib.mkAntigravityPluginDir pkgs {
        plugins = cfg.antigravity.plugins;
      };
      antigravityPluginsJson = pkgs.writeText "antigravity-plugins.json" (
        builtins.toJSON (
          lib.optionalAttrs (cfg.antigravity.inherits != [ ]) {
            inherit (cfg.antigravity) inherits;
          }
          // {
            entries = [
              { path = "${antigravityPluginDir}"; }
            ]
            ++ cfg.antigravity.extraEntries;
          }
        )
      );

      codexMarketplace = pluginLib.mkCodexMarketplace pkgs {
        name = cfg.codex.marketplaceName;
        owner = cfg.codex.marketplaceOwner;
        plugins = codexMarketplacePlugins;
        pathPrefix = "./.agents/plugins/plugins";
      };

      opencodeConfigJson = pkgs.writeText "opencode.json" (builtins.toJSON cfg.opencode.extraConfig);

      antigravityFiles = lib.optionalAttrs cfg.antigravity.enable {
        ".gemini/config/plugins.json".source = antigravityPluginsJson;
      };

      codexFiles = lib.optionalAttrs cfg.codex.enable (
        {
          ".agents/plugins/marketplace.json".source = "${codexMarketplace}/marketplace.json";
          ".agents/plugins/plugins".source = "${codexMarketplace}/plugins";
        }
        // lib.listToAttrs (
          map (
            p: lib.nameValuePair ".codex/plugins/${p.codexPluginName}" { source = p; }
          ) cfg.codex.preinstallPlugins
        )
      );

      opencodeFiles = lib.optionalAttrs cfg.opencode.enable (
        lib.listToAttrs (
          map (
            p:
            if (p.openCodePluginKind or "directory") == "file" then
              lib.nameValuePair ".config/opencode/plugins/${p.openCodePluginFile}" {
                source = "${p}/${p.openCodePluginFile}";
              }
            else
              lib.nameValuePair ".config/opencode/plugins/${p.openCodePluginName}" {
                source = p;
              }
          ) cfg.opencode.plugins
        )
        // lib.optionalAttrs cfg.opencode.manageConfig {
          ".config/opencode/opencode.json".source = opencodeConfigJson;
        }
      );
    in
    {
      anyEnabled = cfg.antigravity.enable || cfg.codex.enable || cfg.opencode.enable;
      files = antigravityFiles // codexFiles // opencodeFiles;
      assertions =
        lib.optional cfg.antigravity.enable {
          assertion = antigravityDups == [ ];
          message = "services.agent-plugins.antigravity: duplicate plugin name(s): ${lib.concatStringsSep ", " antigravityDups}";
        }
        ++ lib.optional cfg.codex.enable {
          assertion = codexAllDups == [ ];
          message = "services.agent-plugins.codex: duplicate plugin name(s): ${lib.concatStringsSep ", " codexAllDups}";
        }
        ++ lib.optional cfg.opencode.enable {
          assertion = opencodeDups == [ ];
          message = "services.agent-plugins.opencode: duplicate plugin name(s): ${lib.concatStringsSep ", " opencodeDups}";
        };
    };
}
