{
  description = "agent-plugins-nix: pure Nix plugin builder library and Home Manager / nix-darwin module flake for AI coding agents";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    systems.url = "github:nix-systems/default";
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
        lib = import ./lib { inherit (nixpkgs) lib; };
        darwinModules.default = import ./modules/darwin.nix { inherit self; };
        homeManagerModules.default = import ./modules/home-manager.nix { inherit self; };
        flakeModules = {
          claudePlugin = import ./modules/claude-plugin.nix { inherit self; };
          antigravityPlugin = import ./modules/antigravity-plugin.nix { inherit self; };
          codexPlugin = import ./modules/codex-plugin.nix { inherit self; };
          openCodePlugin = import ./modules/opencode-plugin.nix { inherit self; };
        };
      };
    };
}
