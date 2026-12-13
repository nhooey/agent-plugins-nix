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
        systems.follows = "systems";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        document-skills.inputs = {
          nixpkgs.follows = "nixpkgs";
          systems.follows = "systems";
          flake-parts.follows = "flake-parts";
          treefmt-nix.follows = "treefmt-nix";
          agent-skills-nix.follows = "agent-skills-nix";
        };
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
        inputs.agent-skills-nix.flakeModules.devshellSkills
        inputs.treefmt-nix.flakeModule
      ];

      agent-skills-nix.devshellSkills.name = "agent-plugins-nix";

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

      perSystem =
        { pkgs, ... }:
        {
          checks = import ./tests {
            inherit
              self
              inputs
              pkgs
              ;
          };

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
          devshells.default.commands = [
            {
              category = "test";
              name = "harness-integration-test";
              help = "Run headless plugin integration tests against Claude Code, Antigravity, Codex, and OpenCode";
              command = ''"$PRJ_ROOT/scripts/harness-integration-test.sh" "$@"'';
            }
          ];
        };
    };
}
