---
state: implemented
needs:
  - shared-builder-primitives
touches:
  - lib/opencode.nix
  - lib/default.nix
  - tests/mk-opencode-plugin.nix
observed-commit: ab5241f
---

# OpenCode plugin builder

## Observed state

`agent-plugins-nix` has no builder for OpenCode JS/TS plugins.

## Desired state

- `lib.mkOpenCodePlugin pkgs { src, name ? null, version ? null, entry ? null, include ? null, postPatch ? "" }` builds an overridable derivation named `opencode-plugin-${pluginName}-${pluginVersion}` with `passthru.openCodePluginName`, `passthru.openCodePluginKind` (`"file"` or `"directory"`), and `passthru.version`.
- Packaging supports both OpenCode plugin shapes without injecting `lib/hook-mode.sh`:
  - **Directory plugin**: Reads `package.json` for `name`, `version`, and `main` (each overridable via explicit arguments) and verifies the resolved entry point exists inside `$out`.
  - **Single-file plugin**: Copies a `.js` or `.ts` entry file into `$out/${pluginName}.${ext}` (or preserves the filename).
- `tests/mk-opencode-plugin.nix` verifies:
  - Single-file `.js` and `.ts` plugins.
  - Directory plugins with `package.json`.
  - `postPatch` injection of pre-bundled JS/TS assets.
  - Build failure when the declared entry point is missing.

## Transition

- Implement `mkOpenCodePlugin` in `lib/opencode.nix` using `lib/internal.nix`.
- Export `mkOpenCodePlugin` from `lib/default.nix`.
- Add fixture-based verification in `tests/mk-opencode-plugin.nix`.
