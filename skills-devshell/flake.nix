{
  description = "agent-plugins-nix dev-shell skill set — an isolated sub-flake invoked at runtime by the root devShell, never a root input, so skill sources live only in this flake's lock.";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    systems.url = "github:nix-systems/default";

    # The builder lib; it carries no skill inputs.
    agent-skills-nix = {
      url = "github:nhooey/agent-skills-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # agent-skills-nixpkgs' per-family combinations.
    agent-skills-nixpkgs-combinations = {
      url = "github:nhooey/agent-skills-nixpkgs?dir=sources/combinations";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      agent-skills-nix,
      ...
    }@inputs:
    agent-skills-nix.lib.mkDevshellSkillsFlake {
      inherit nixpkgs;
      systems = import inputs.systems;
      name = "agent-plugins-nix-devshell";
      sources = [
        { source = inputs.agent-skills-nixpkgs-combinations.combinations.skill-packaging; }
      ];
    };
}
