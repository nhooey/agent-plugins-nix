---
state: implemented
needs:
  - shared-builder-primitives
touches:
  - lib/codex.nix
  - lib/default.nix
  - tests/mk-codex-plugin.nix
observed-commit: ab5241f
---

# Codex plugin builder

## Observed state

`agent-plugins-nix` has no builder for OpenAI Codex CLI plugins.

## Desired state

- `lib.mkCodexPlugin pkgs { src, excludeSkills ? [], include ? null, hookModeHelper ? false, postPatch ? "" }` builds an overridable derivation named `codex-plugin-${manifest.name}-${manifest.version}` with `passthru.codexPluginName` and `passthru.version`.
- Manifest and config handling enforces Codex's native layout:
  - **Manifest discovery**: Reads `plugin.json` at the root with `.codex-plugin/plugin.json` fallback and validates `name` and `version`.
  - **MCP config**: Validates `.mcp.json` with `jq` when present.
  - **Shared mechanics**: Delegates `include`, `excludeSkills`, and opt-in `hookModeHelper` to `lib/internal.nix`.
- `tests/mk-codex-plugin.nix` verifies:
  - Root `plugin.json` and `.codex-plugin/plugin.json` fallback.
  - `.mcp.json` JSON validation.
  - `include` filtering and `excludeSkills` removal.
  - Opt-in `hookModeHelper` injection.

## Transition

- Implement `mkCodexPlugin` in `lib/codex.nix` using `lib/internal.nix`.
- Export `mkCodexPlugin` from `lib/default.nix`.
- Add fixture-based verification in `tests/mk-codex-plugin.nix`.
