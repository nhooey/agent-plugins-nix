# Home Manager module: declaratively registers per-user plugins for Antigravity,
# OpenAI Codex, and OpenCode, plus shared AGENT_HOOK_MODES, without touching user-owned
# interactive config files (~/.gemini/config/config.json, ~/.codex/config.toml, or
# ~/.config/opencode/opencode.json unless manageConfig = true).
{ self }:
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  cfg = config.services.agent-plugins;
  userRuntimes = import ../lib/user-runtimes.nix {
    inherit lib;
    harnessRegistry = self.inputs.agent-harness-specs.lib.registry;
  };
  artifacts = userRuntimes.mkArtifacts {
    inherit self pkgs cfg;
  };
  hookModesEnabled = cfg.hookModes != { } || artifacts.anyEnabled;
  hookModesResolved = userRuntimes.resolveHookModes cfg.hookModes;
  hookModesFile = pkgs.writeText "hook-modes.json" (builtins.toJSON hookModesResolved.value);
in
{
  options.services.agent-plugins = userRuntimes.mkOptions // {
    hookModes = userRuntimes.mkHookModesOption;
  };

  config = lib.mkMerge [
    {
      assertions = artifacts.assertions;
    }
    (lib.optionalAttrs (options ? warnings) {
      warnings = hookModesResolved.warnings;
    })
    (lib.mkIf artifacts.anyEnabled {
      home.file = artifacts.files;
    })
    (lib.mkIf hookModesEnabled {
      home.sessionVariables.AGENT_HOOK_MODES = "${hookModesFile}";
    })
  ];
}
