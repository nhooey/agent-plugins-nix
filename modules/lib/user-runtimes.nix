# Shared option schemas, assertions, and store artifacts for per-user runtimes
# (Antigravity, Codex, OpenCode), reused by both homeManagerModules.default and darwinModules.default.
{
  lib,
  harnessRegistry,
}:
let
  internal = import ../../lib/internal.nix { inherit lib; };
  harnessSpecs = import ../../lib/harness-specs.nix {
    inherit lib;
    registry = harnessRegistry;
  };
  antigravitySpec = harnessSpecs.antigravity;
  codexSpec = harnessSpecs.codex;
  opencodeSpec = harnessSpecs.opencode;

  # Normalize a hook-modes attrset onto canonical modes (`off`, `remind`, `review`, `block`),
  # mapping deprecated aliases (such as legacy `deny` -> `block`) and returning
  # deterministic deprecation warnings alongside the normalized map.
  normalizeHookModes =
    hookModes:
    let
      warnings = lib.concatMap (
        hookName:
        let
          mode = hookModes.${hookName};
        in
        lib.optional (harnessSpecs.legacyHookModeAliases ? ${mode}) (
          let
            replacement = harnessSpecs.legacyHookModeAliases.${mode};
          in
          "services.agent-plugins.hookModes.${hookName}: mode \"${mode}\" is deprecated and normalized to \"${replacement}\"; migrate to \"${replacement}\" before the next bump cascade."
        )
      ) (builtins.attrNames hookModes);

      normalized = lib.mapAttrs (_: mode: harnessSpecs.legacyHookModeAliases.${mode} or mode) hookModes;
    in
    {
      inherit normalized warnings;
    };

  # Resolve hook modes with `lib.warn` attached to the normalized map so every
  # consumer (even minimal evalModules without `options.warnings`) sees the
  # deprecation warning at evaluation time.
  resolveHookModes =
    hookModes:
    let
      res = normalizeHookModes hookModes;
    in
    {
      inherit (res) normalized warnings;
      value = lib.foldr lib.warn res.normalized res.warnings;
    };
in
{
  inherit
    harnessSpecs
    normalizeHookModes
    resolveHookModes
    ;

  mkOptions = {
    antigravity = {
      enable = lib.mkEnableOption "Antigravity plugins linked into ~/${antigravitySpec.pluginsDir}/ and registered via ~/${antigravitySpec.pluginsManifestPath}";

      plugins = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        description = ''
          Antigravity plugin derivations (from lib.mkAntigravityPlugin, or any derivation with
          passthru.antigravityPluginName) combined into a flat store directory, symlinked into
          ~/${antigravitySpec.pluginsDir}/<name> when linkIntoPluginsDir is true, and registered in
          ~/${antigravitySpec.pluginsManifestPath}.
        '';
      };

      linkIntoPluginsDir = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Whether to symlink each plugin into ~/${antigravitySpec.pluginsDir}/<name> (pointing into
          the same store directory referenced by ~/${antigravitySpec.pluginsManifestPath} so both
          discovery paths resolve to the same canonical files and deduplicate cleanly). Enabled by
          default so `agy plugin list` and `/plugin` discover Nix-managed plugins while
          ~/.gemini/config/config.json stays user-owned.
        '';
      };

      inherits = lib.mkOption {
        type = lib.types.listOf lib.types.attrs;
        default = [ ];
        description = ''
          List of Antigravity path-entry objects (`{ path = "..."; include_only = [...]; exclude = [...]; }`)
          written to the `inherits` key of ~/${antigravitySpec.pluginsManifestPath}. Omitted when empty.
        '';
      };

      extraEntries = lib.mkOption {
        type = lib.types.listOf lib.types.attrs;
        default = [ ];
        description = "Additional path entry objects appended to `entries` in ~/${antigravitySpec.pluginsManifestPath}.";
      };
    };

    codex = {
      enable = lib.mkEnableOption "OpenAI Codex plugins registered via ~/${codexSpec.marketplaceManifestPath}";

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
          Codex plugin derivations pre-installed as symlinks under ~/${codexSpec.preinstallDir}/<name>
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
      enable = lib.mkEnableOption "OpenCode plugins linked into ~/${opencodeSpec.pluginsDir}/";

      plugins = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        description = ''
          Pre-bundled OpenCode plugin derivations (from lib.mkOpenCodePlugin) symlinked into
          ~/${opencodeSpec.pluginsDir}/<name>.<ext> (single-file) or ~/${opencodeSpec.pluginsDir}/<name> (directory).
        '';
      };

      manageConfig = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Whether to manage ~/${opencodeSpec.configPath}. Disabled by default so user-owned
          OpenCode settings (models, providers, permissions) remain untouched.
        '';
      };

      extraConfig = lib.mkOption {
        type = lib.types.attrs;
        default = { };
        description = "JSON attributes written to ~/${opencodeSpec.configPath} when manageConfig is true.";
      };
    };
  };

  mkHookModesOption = lib.mkOption {
    type = lib.types.attrsOf (lib.types.enum harnessSpecs.acceptedHookModes);
    default = { };
    example = {
      scratchpad-guard = "block";
      reply-lint = "off";
    };
    description = ''
      Each hook's mode, by hook name: `block` blocks the action, `review` prompts for interactive
      review/approval before running, `remind` adds context saying what it would have blocked and
      lets it run, `off` does nothing. Legacy `deny` is accepted during the 1-cascade deprecation
      window, emits a warning, and normalizes to `block`. Written to a store file referenced by
      AGENT_HOOK_MODES; a hook reads it through lib/hook-mode.sh.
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
        pathPrefix = codexSpec.marketplacePathPrefix;
      };

      opencodeConfigJson = pkgs.writeText opencodeSpec.configFileName (
        builtins.toJSON cfg.opencode.extraConfig
      );

      antigravityFiles = lib.optionalAttrs cfg.antigravity.enable (
        {
          ${antigravitySpec.pluginsManifestPath}.source = antigravityPluginsJson;
        }
        // lib.optionalAttrs cfg.antigravity.linkIntoPluginsDir (
          lib.listToAttrs (
            map (
              p:
              lib.nameValuePair "${antigravitySpec.pluginsDir}/${p.antigravityPluginName}" {
                source = "${antigravityPluginDir}/${p.antigravityPluginName}";
              }
            ) cfg.antigravity.plugins
          )
        )
      );

      codexFiles = lib.optionalAttrs cfg.codex.enable (
        {
          ${codexSpec.marketplaceManifestPath}.source =
            "${codexMarketplace}/${codexSpec.marketplaceManifestName}";
          ${codexSpec.marketplacePluginsDir}.source = "${codexMarketplace}/plugins";
        }
        // lib.listToAttrs (
          map (
            p: lib.nameValuePair "${codexSpec.preinstallDir}/${p.codexPluginName}" { source = p; }
          ) cfg.codex.preinstallPlugins
        )
      );

      opencodeFiles = lib.optionalAttrs cfg.opencode.enable (
        lib.listToAttrs (
          map (
            p:
            if (p.openCodePluginKind or "directory") == "file" then
              lib.nameValuePair "${opencodeSpec.pluginsDir}/${p.openCodePluginFile}" {
                source = "${p}/${p.openCodePluginFile}";
              }
            else
              lib.nameValuePair "${opencodeSpec.pluginsDir}/${p.openCodePluginName}" {
                source = p;
              }
          ) cfg.opencode.plugins
        )
        // lib.optionalAttrs cfg.opencode.manageConfig {
          ${opencodeSpec.configPath}.source = opencodeConfigJson;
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
