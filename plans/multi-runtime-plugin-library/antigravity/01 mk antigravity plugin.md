---
state: implemented
needs:
  - shared-builder-primitives
touches:
  - lib/antigravity.nix
  - lib/default.nix
  - tests/mk-antigravity-plugin.nix
observed-commit: ab5241f
---

# Antigravity plugin builder

## Observed state

`agent-plugins-nix` has no builder for native Antigravity plugins.

## Desired state

- `lib.mkAntigravityPlugin pkgs { src, excludeSkills ? [], include ? null, hookModeHelper ? false, postPatch ? "" }` builds an overridable derivation named `antigravity-plugin-${manifest.name}-${manifest.version}` with `passthru.antigravityPluginName` and `passthru.version`.
- Manifest and schema validation enforces Antigravity's native layout:
  - **Root manifest**: Reads and validates `plugin.json` (`name`, `version`).
  - **Optional configs**: Validates `mcp_config.json` and root `hooks.json` with `jq` when present.
  - **Root hooks invariant**: Fails if a Claude-style `hooks/hooks.json` is present without a root `hooks.json`.
- `include` filtering, `excludeSkills` removal (failing on unknown skill names), and opt-in `lib/hook-mode.sh` injection (when `hookModeHelper = true`) delegate to `lib/internal.nix`.
- `tests/mk-antigravity-plugin.nix` verifies:
  - `passthru.antigravityPluginName` and `passthru.version`.
  - `include` filtering and `excludeSkills` removal.
  - Valid `mcp_config.json` and root `hooks.json`.
  - Opt-in `hookModeHelper` injection.
  - Build failure on invalid JSON or misplaced `hooks/hooks.json`.

## Transition

- Implement `mkAntigravityPlugin` in `lib/antigravity.nix` using `lib/internal.nix`.
- Export `mkAntigravityPlugin` from `lib/default.nix`.
- Add fixture-based verification in `tests/mk-antigravity-plugin.nix`.
