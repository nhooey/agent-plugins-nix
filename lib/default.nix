# Public builder library exported as flake.lib.
{
  lib,
  harnessRegistry,
}:
let
  harnessSpecs = import ./harness-specs.nix {
    inherit lib;
    registry = harnessRegistry;
  };
  claude = import ./claude.nix { inherit lib harnessSpecs; };
  antigravity = import ./antigravity.nix { inherit lib harnessSpecs; };
  codex = import ./codex.nix { inherit lib harnessSpecs; };
  opencode = import ./opencode.nix { inherit lib harnessSpecs; };
  multiHarness = import ./multi-harness.nix { inherit lib harnessSpecs; };
in
{
  inherit (claude)
    mkClaudePlugin
    mkMarketplace
    mkSafetyNetHome
    ;
  inherit (antigravity)
    mkAntigravityPlugin
    mkAntigravityPluginDir
    ;
  inherit (codex)
    mkCodexPlugin
    mkCodexMarketplace
    ;
  inherit (opencode)
    mkOpenCodePlugin
    ;
  inherit (multiHarness)
    mkMultiHarnessPlugin
    ;
}
