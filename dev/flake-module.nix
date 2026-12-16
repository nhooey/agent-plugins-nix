{
  inputs,
  self,
  ...
}:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
  ];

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
        name = "agent-plugins-nix";
        packages = [
          pkgs.git
          pkgs.jq
        ];
        commands = [
          {
            category = "test";
            name = "harness-integration-test";
            help = "Run headless plugin integration tests against Claude Code, Antigravity, Codex, and OpenCode";
            command = ''"$PRJ_ROOT/tests/integration/harness-integration-test.sh" "$@"'';
          }
        ];
      };
    };
}
