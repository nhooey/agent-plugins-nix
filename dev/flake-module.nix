{
  inputs,
  self,
  ...
}:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
    inputs.nix-dev-modules.flakeModules.treefmt-presets
    inputs.nix-dev-modules.flakeModules.plans-check
  ];

  perSystem =
    { pkgs, system, ... }:
    {
      nixDevModules = {
        treefmtPresets = {
          enable = true;
          markdown = false;
          shfmtIndent = 0;
        };
        plansCheck = {
          enable = true;
          root = ../.;
          plansPackage = inputs.declarative-plans.packages.${system}.plans;
        };
      };
      checks = import ../tests {
        inherit
          self
          inputs
          pkgs
          ;
      };

      treefmt = {
        # tests/integration/harness-fixtures.nix uses impure builtins.getFlake for
        # headless integration runs, which nixf-diagnose flags as unknown.
        programs.nixf-diagnose.excludes = [ "tests/integration/harness-fixtures.nix" ];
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
