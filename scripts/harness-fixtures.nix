# Builds the fixture plugins, Home Manager generated files, and (optionally)
# the Nix-pinned headless harness CLIs (claude-code, codex, opencode) for
# scripts/harness-integration-test.sh.
{
  flakePath ? ../.,
  system ? builtins.currentSystem,
  includeNixClis ? true,
}:
let
  flake = builtins.getFlake (toString flakePath);
  pkgs = import flake.inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
  };
  inherit (pkgs) lib;

  claudePlugin = flake.lib.mkClaudePlugin pkgs { src = ../tests/fixtures/claude-plugin; };
  claudeMarketplace = flake.lib.mkMarketplace pkgs {
    name = "integration-claude";
    owner = "nix";
    plugins = [ claudePlugin ];
  };
  antigravityPlugin = flake.lib.mkAntigravityPlugin pkgs {
    src = ../tests/fixtures/antigravity-plugin;
  };
  codexPlugin = flake.lib.mkCodexPlugin pkgs { src = ../tests/fixtures/codex-plugin; };
  opencodeSingle = flake.lib.mkOpenCodePlugin pkgs {
    src = ../tests/fixtures/opencode-single.js;
    name = "agent-plugins-nix-opencode-single-fixture";
    version = "0.1.0";
  };
  opencodeDir = flake.lib.mkOpenCodePlugin pkgs { src = ../tests/fixtures/opencode-dir; };

  hmEval =
    (lib.evalModules {
      modules = [
        flake.homeManagerModules.default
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
            assertions = lib.mkOption {
              type = lib.types.listOf lib.types.unspecified;
              default = [ ];
            };
          };
          config = {
            _module.args.pkgs = pkgs;
            services.agent-plugins = {
              antigravity = {
                enable = true;
                plugins = [ antigravityPlugin ];
              };
              codex = {
                enable = true;
                plugins = [ codexPlugin ];
                preinstallPlugins = [ codexPlugin ];
                marketplaceName = "integration-codex";
                marketplaceOwner = "nix";
              };
              opencode = {
                enable = true;
                plugins = [
                  opencodeSingle
                  opencodeDir
                ];
              };
            };
          };
        }
      ];
    }).config;

  hmHome = pkgs.linkFarm "integration-hm-home" (
    lib.mapAttrsToList (name: val: {
      inherit name;
      path = val.source;
    }) hmEval.home.file
  );

  nixClis = pkgs.symlinkJoin {
    name = "integration-harness-clis";
    paths = [
      pkgs.claude-code
      pkgs.codex
      pkgs.opencode
    ];
  };
in
pkgs.linkFarm "agent-plugins-nix-integration-bundle" (
  [
    {
      name = "claude-plugin";
      path = claudePlugin;
    }
    {
      name = "claude-marketplace";
      path = claudeMarketplace;
    }
    {
      name = "antigravity-plugin";
      path = antigravityPlugin;
    }
    {
      name = "hm-home";
      path = hmHome;
    }
  ]
  ++ lib.optional includeNixClis {
    name = "nix-clis";
    path = nixClis;
  }
)
