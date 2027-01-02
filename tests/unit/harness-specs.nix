# Verifies pure IFD-free projection of runtime paths, plugin surface filenames,
# and canonical hook modes from `inputs.agent-harness-specs.lib.registry`, plus
# deterministic legacy `deny` -> `block` hook-mode normalization.
{
  self,
  pkgs,
}:
let
  inherit (pkgs) lib;
  harnessRegistry = self.inputs.agent-harness-specs.lib.registry;
  specs = import ../../lib/harness-specs.nix {
    inherit lib;
    registry = harnessRegistry;
  };
  userRuntimes = import ../../modules/lib/user-runtimes.nix {
    inherit lib harnessRegistry;
  };

  canonicalNorm = userRuntimes.normalizeHookModes {
    guard = "block";
    gate = "review";
    hint = "remind";
    quiet = "off";
  };
  legacyNorm = userRuntimes.normalizeHookModes {
    guard = "deny";
    quiet = "off";
  };
in
assert lib.assertMsg (
  specs.hookModes == [
    "off"
    "remind"
    "review"
    "block"
  ]
) "canonical hookModes mismatch: ${builtins.toJSON specs.hookModes}";
assert lib.assertMsg (
  specs.acceptedHookModes == [
    "off"
    "remind"
    "review"
    "block"
    "deny"
  ]
) "acceptedHookModes mismatch: ${builtins.toJSON specs.acceptedHookModes}";
assert lib.assertMsg
  (lib.all (p: specs.sideEffectProfiles ? ${p}) [
    "read_only"
    "workspace_mutate"
    "exec"
    "network"
    "orchestration"
    "meta"
  ])
  "sideEffectProfiles missing canonical profile(s): ${builtins.toJSON (builtins.attrNames specs.sideEffectProfiles)}";
assert lib.assertMsg (lib.all
  (h: specs.hookCapabilities ? ${h} && specs.hookCapabilities.${h} ? "tool.before_execute")
  [
    "antigravity-cli"
    "claude-code"
    "codex"
    "opencode"
  ]
) "hookCapabilities missing expected harness or tool.before_execute entry";
assert lib.assertMsg (
  specs.antigravity.pluginsManifestPath == ".gemini/config/plugins.json"
  && specs.antigravity.pluginsDir == ".gemini/config/plugins"
  && specs.antigravity.hooksManifestPath == "hooks.json"
  && specs.antigravity.skillsDir == "skills"
) "antigravity projection mismatch: ${builtins.toJSON specs.antigravity}";
assert lib.assertMsg (
  specs.claude.manifestPath == ".claude-plugin/plugin.json"
  && specs.claude.marketplaceManifestPath == ".claude-plugin/marketplace.json"
  && specs.claude.hooksManifestPath == "hooks/hooks.json"
  && specs.claude.skillsDir == "skills"
  &&
    specs.claude.darwinManagedSettingsDir
    == "/Library/Application Support/ClaudeCode/managed-settings.d"
) "claude projection mismatch: ${builtins.toJSON specs.claude}";
assert lib.assertMsg (
  specs.codex.marketplaceManifestPath == ".agents/plugins/marketplace.json"
  && specs.codex.marketplacePluginsDir == ".agents/plugins/plugins"
  && specs.codex.marketplacePathPrefix == "./.agents/plugins/plugins"
  && specs.codex.preinstallDir == ".codex/plugins"
  && specs.codex.enablementConfigPath == ".codex/config.toml"
  &&
    specs.codex.mcpManifestPaths == [
      "mcp.json"
      ".mcp.json"
    ]
  && specs.codex.skillsDir == "skills"
) "codex projection mismatch: ${builtins.toJSON specs.codex}";
assert lib.assertMsg (
  specs.opencode.pluginsDir == ".config/opencode/plugins"
  && specs.opencode.configPath == ".config/opencode/opencode.json"
  && specs.opencode.configFileName == "opencode.json"
  &&
    specs.opencode.singleFileExtensions == [
      "ts"
      "js"
    ]
) "opencode projection mismatch: ${builtins.toJSON specs.opencode}";
assert lib.assertMsg (
  canonicalNorm.normalized == {
    guard = "block";
    gate = "review";
    hint = "remind";
    quiet = "off";
  }
  && canonicalNorm.warnings == [ ]
) "canonical hookModes should normalize unchanged with zero warnings";
assert lib.assertMsg (
  legacyNorm.normalized == {
    guard = "block";
    quiet = "off";
  }
  && lib.length legacyNorm.warnings == 1
  && lib.hasInfix "deny" (builtins.head legacyNorm.warnings)
  && lib.hasInfix "block" (builtins.head legacyNorm.warnings)
) "legacy deny hookMode should normalize to block with one deprecation warning";
pkgs.runCommand "check-harness-specs" { } "touch $out"
