{
  inputs,
  self,
  ...
}:
{
  imports = [
    inputs.agent-skills-nix.flakeModules.devshellSkills
    inputs.treefmt-nix.flakeModule
  ];

  agent-skills-nix.devshellSkills.name = "agent-plugins-nix";

  perSystem =
    { pkgs, ... }:
    {
      checks = import ../tests {
        inherit
          self
          inputs
          pkgs
          ;
      };

      treefmt = {
        projectRootFile = "flake.nix";
        programs = {
          nixfmt.enable = true;
          shfmt.enable = true;
        };
        settings.global.excludes = [
          ".agents/**"
          ".claude/**"
          "*.bats"
        ];
      };

      devshells.default = {
        packages = [
          pkgs.git
          pkgs.jq
        ];
        commands = [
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
