---
state: implemented
needs:
  - mk-antigravity-plugin
touches:
  - lib/antigravity.nix
  - lib/default.nix
  - tests/antigravity-plugin-dir.nix
observed-commit: ab5241f
---

# Antigravity plugin directory builder

## Observed state

`agent-plugins-nix` has no collection builder for Antigravity's `plugins.json` entries.

## Desired state

- `lib.mkAntigravityPluginDir pkgs { name ? "antigravity-plugins", plugins }` copies each plugin derivation into `$out/${p.antigravityPluginName}` dereferencing symlinks (`cp -RL`), fails on duplicate `antigravityPluginName` values, and asserts zero remaining symlinks via `lib/internal.nix`.
- `tests/antigravity-plugin-dir.nix` verifies flat one-level layout, symlink-free output, and duplicate-name rejection.

## Transition

- Implement `mkAntigravityPluginDir` in `lib/antigravity.nix`.
- Export `mkAntigravityPluginDir` from `lib/default.nix`.
- Add fixture-based verification in `tests/antigravity-plugin-dir.nix`.
