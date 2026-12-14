# Aggregates all fixture-based checks wired into perSystem.checks in flake.nix.
{
  self,
  inputs,
  pkgs,
}:
let
  helpers = ./lib/helpers.sh;
  darwinActivation = import ./lib/darwin-activation.nix { inherit self pkgs; };
in
{
  mk-claude-plugin = import ./mk-claude-plugin.nix { inherit self pkgs helpers; };
  exclude-skills-unknown-name = import ./exclude-skills-unknown-name.nix {
    inherit self pkgs helpers;
  };
  marketplace = import ./marketplace.nix { inherit self pkgs helpers; };
  safety-net-home = import ./safety-net-home.nix { inherit self pkgs helpers; };
  hook-mode = import ./hook-mode.nix { inherit self pkgs helpers; };
  claude-plugin-flake-module = import ./claude-plugin-flake-module.nix {
    inherit
      self
      inputs
      pkgs
      helpers
      ;
  };

  mk-antigravity-plugin = import ./mk-antigravity-plugin.nix { inherit self pkgs helpers; };
  antigravity-plugin-dir = import ./antigravity-plugin-dir.nix { inherit self pkgs helpers; };
  antigravity-plugin-flake-module = import ./antigravity-plugin-flake-module.nix {
    inherit
      self
      inputs
      pkgs
      helpers
      ;
  };

  mk-codex-plugin = import ./mk-codex-plugin.nix { inherit self pkgs helpers; };
  codex-marketplace = import ./codex-marketplace.nix { inherit self pkgs helpers; };
  codex-plugin-flake-module = import ./codex-plugin-flake-module.nix {
    inherit
      self
      inputs
      pkgs
      helpers
      ;
  };

  mk-opencode-plugin = import ./mk-opencode-plugin.nix { inherit self pkgs helpers; };
  opencode-plugin-flake-module = import ./opencode-plugin-flake-module.nix {
    inherit
      self
      inputs
      pkgs
      helpers
      ;
  };

  home-manager-module = import ./home-manager-module.nix { inherit self pkgs helpers; };
  darwin-module = import ./darwin-module.nix {
    inherit self pkgs helpers;
    inherit (darwinActivation) evalConfig activationText;
  };
  json-schemas = import ./json-schemas.nix { inherit self pkgs helpers; };
}
