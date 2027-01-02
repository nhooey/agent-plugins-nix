# Aggregates all fixture-based checks wired into perSystem.checks in flake.nix.
{
  self,
  inputs,
  pkgs,
}:
let
  helpers = ./helpers/helpers.sh;
  darwinActivation = import ./helpers/darwin-activation.nix { inherit self pkgs; };
in
{
  mk-claude-plugin = import ./unit/mk-claude-plugin.nix { inherit self pkgs helpers; };
  filter-source-store-path = import ./unit/filter-source-store-path.nix {
    inherit self pkgs helpers;
  };
  exclude-skills-unknown-name = import ./unit/exclude-skills-unknown-name.nix {
    inherit self pkgs helpers;
  };
  marketplace = import ./unit/marketplace.nix { inherit self pkgs helpers; };
  safety-net-home = import ./unit/safety-net-home.nix { inherit self pkgs helpers; };
  hook-mode = import ./unit/hook-mode.nix { inherit self pkgs helpers; };
  claude-plugin-flake-module = import ./unit/claude-plugin-flake-module.nix {
    inherit
      self
      inputs
      pkgs
      helpers
      ;
  };

  mk-antigravity-plugin = import ./unit/mk-antigravity-plugin.nix { inherit self pkgs helpers; };
  antigravity-plugin-dir = import ./unit/antigravity-plugin-dir.nix { inherit self pkgs helpers; };
  antigravity-plugin-flake-module = import ./unit/antigravity-plugin-flake-module.nix {
    inherit
      self
      inputs
      pkgs
      helpers
      ;
  };

  mk-codex-plugin = import ./unit/mk-codex-plugin.nix { inherit self pkgs helpers; };
  codex-marketplace = import ./unit/codex-marketplace.nix { inherit self pkgs helpers; };
  codex-plugin-flake-module = import ./unit/codex-plugin-flake-module.nix {
    inherit
      self
      inputs
      pkgs
      helpers
      ;
  };

  mk-opencode-plugin = import ./unit/mk-opencode-plugin.nix { inherit self pkgs helpers; };
  opencode-plugin-flake-module = import ./unit/opencode-plugin-flake-module.nix {
    inherit
      self
      inputs
      pkgs
      helpers
      ;
  };

  home-manager-module = import ./unit/home-manager-module.nix { inherit self pkgs helpers; };
  darwin-module = import ./unit/darwin-module.nix {
    inherit self pkgs helpers;
    inherit (darwinActivation) evalConfig activationText;
  };
  harness-specs = import ./unit/harness-specs.nix { inherit self pkgs; };
  json-schemas = import ./unit/json-schemas.nix { inherit self pkgs helpers; };
  mk-multi-harness-plugin = import ./unit/mk-multi-harness-plugin.nix {
    inherit self pkgs helpers;
  };
}
