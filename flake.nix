{
  description = "agent-plugins-nix: pure Nix plugin builder library and Home Manager / nix-darwin module flake for AI coding agents";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    systems.url = "github:nix-systems/default";

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Builder library for dev-shell skill reconciliation.
    # The dev shell's skills live in the `skills-devshell/` sub-flake, invoked
    # at runtime, so this flake carries no skill inputs.
    agent-skills-nix = {
      url = "github:nhooey/agent-skills-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        treefmt-nix.follows = "treefmt-nix";
      };
    };
  };

  outputs =
    {
      flake-parts,
      systems,
      ...
    }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import systems;

      imports = [
        inputs.agent-skills-nix.flakeModules.devshellSkills
        inputs.treefmt-nix.flakeModule
      ];

      agent-skills-nix.devshellSkills.name = "agent-plugins-nix";

      flake = {
        lib = { };
        darwinModules = { };
        homeManagerModules = { };
        flakeModules = { };
      };

      perSystem =
        { pkgs, ... }:
        {
          treefmt = {
            projectRootFile = "flake.nix";
            programs.nixfmt.enable = true;
            programs.shfmt.enable = true;
            settings.global.excludes = [
              ".agents/**"
              ".claude/**"
              "*.bats"
            ];
          };

          devshells.default.packages = [
            pkgs.git
            pkgs.jq
          ];
        };
    };
}
