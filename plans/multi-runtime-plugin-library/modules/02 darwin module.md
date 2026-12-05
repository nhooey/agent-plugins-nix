---
state: implemented
needs:
  - claude-code-builders
  - home-manager-module
touches:
  - modules/darwin.nix
  - flake.nix
  - tests/darwin-module.nix
  - tests/lib/darwin-activation.nix
observed-commit: ab5241f
---

# nix-darwin module

## Observed state

`flake.nix` exports `darwinModules = { }` with no nix-darwin module implementation or activation test harness.

## Desired state

- `modules/darwin.nix` preserves the Claude Code interface from `agent-plugins-nixpkgs` under `services.agent-plugins`, writing the root-owned `/Library/Application Support/ClaudeCode/managed-settings.d/` drop-in:

| Option | Role |
| --- | --- |
| `enable` | Enable the Claude Code managed-settings drop-in |
| `managedPlugins` | Plugins installed and locked on in managed `enabledPlugins` (alias: `plugins`) |
| `userPlugins` | Plugins installed in the marketplace without locking them on |
| `marketplaceName` | Generated marketplace name (`"nix-pinned"`) |
| `marketplaceOwner` | Marketplace owner name (`"nix"`) |
| `ccSafetyNet.rulebooks` | Rulebook attrsets built via `lib.mkSafetyNetHome` into `CC_SAFETY_NET_HOME` |
| `ccSafetyNet.transparentWrappers` | Commands written to `rule.json` `transparent_wrappers` |
| `hookModes` | Per-hook mode map written to `AGENT_HOOK_MODES` |
| `extraSettings` | Additional managed settings merged into the drop-in |

- `modules/darwin.nix` adds optional per-user `services.agent-plugins.{antigravity,codex,opencode}` submodules reusing the same store artifacts and schemas as `modules/home-manager.nix`, writing into the configured primary user's home directory only when enabled.
- `flake.nix` exports `darwinModules.default = import ./modules/darwin.nix { inherit self; }`.
- `tests/lib/darwin-activation.nix` and `tests/darwin-module.nix` evaluate the module via standalone `nixpkgs.lib.evalModules` stubs covering:
  - Claude Code managed-settings drop-in generation.
  - Duplicate plugin name and `extraSettings` conflict assertions.
  - Optional per-user Antigravity, Codex, and OpenCode activation.

## Transition

- Port `modules/darwin.nix` from `agent-plugins-nixpkgs` and integrate the optional per-user Antigravity, Codex, and OpenCode submodules.
- Export `darwinModules.default` from `flake.nix`.
- Add `tests/lib/darwin-activation.nix` and `tests/darwin-module.nix` covering both Claude Code and multi-runtime per-user wiring.
