# Public builder library exported as flake.lib.
{ lib }:
let
  claude = import ./claude.nix { inherit lib; };
  antigravity = import ./antigravity.nix { inherit lib; };
  codex = import ./codex.nix { inherit lib; };
  opencode = import ./opencode.nix { inherit lib; };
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
}
