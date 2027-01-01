{
  description = "agent-plugins-nix: pure Nix plugin builder library and Home Manager / nix-darwin module flake for AI coding agents";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    systems.url = "github:nix-systems/default";

    agent-harness-specs = {
      url = "github:nhooey/agent-harness-specs";
      inputs = {
        flake-parts.follows = "flake-parts";
        nixpkgs.follows = "nixpkgs";
        systems.follows = "systems";
      };
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-parts,
      systems,
      ...
    }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import systems;

      imports = [
        inputs.flake-parts.flakeModules.partitions
      ];

      partitionedAttrs = {
        checks = "dev";
        devShells = "dev";
        formatter = "dev";
      };

      partitions.dev = {
        extraInputsFlake = ./dev;
        module = {
          imports = [ ./dev/flake-module.nix ];
        };
      };

      flake = {
        lib = import ./lib {
          inherit (nixpkgs) lib;
          harnessRegistry = inputs.agent-harness-specs.lib.registry;
        };
        darwinModules.default = import ./modules/darwin { inherit self; };
        homeManagerModules.default = import ./modules/home-manager { inherit self; };
        flakeModules = {
          claudePlugin = import ./modules/flake-parts/claude-plugin.nix { inherit self; };
          antigravityPlugin = import ./modules/flake-parts/antigravity-plugin.nix { inherit self; };
          codexPlugin = import ./modules/flake-parts/codex-plugin.nix { inherit self; };
          openCodePlugin = import ./modules/flake-parts/opencode-plugin.nix { inherit self; };
        };
      };
    };
}
