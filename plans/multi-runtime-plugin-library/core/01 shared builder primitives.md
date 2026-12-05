---
state: implemented
touches:
  - lib/internal.nix
  - lib/hook-mode.sh
  - tests/lib/helpers.sh
observed-commit: ab5241f
---

# Shared builder primitives

## Observed state

`agent-plugins-nix` has no `lib/` or `tests/` directory; `flake.nix` exports `lib = { }`.
In `agent-plugins-nixpkgs`, `lib/default.nix` inlines `lib.fileset` `include` filtering, `excludeSkills` removal, symlink-free copying, and `lib/hook-mode.sh` substitution directly inside `mkClaudePlugin` and `mkMarketplace`.

## Desired state

- `lib/internal.nix` provides pure, reusable helpers consumed by all runtime builders:
  - **Source filtering (`filterSource`)**: Accepts `src` and `include` (`null` copies all of `src`; a list of relative paths requires `builtins.isPath src`, skips absent paths, and filters via `lib.fileset.toSource`).
  - **Manifest reading (`readJsonManifest`)**: Reads a JSON manifest in place when `builtins.isPath src` (avoiding copying the whole source tree into the store) or from `"${src}/${relPath}"` otherwise, validating required keys.
  - **Skill exclusion (`excludeSkillsShell`)**: Emits shell commands removing each named directory under `skills/` and failing when a named skill is absent.
  - **Hook-mode helper injection (`hookModeHelperShell`)**: Copies `lib/hook-mode.sh` with `@jq@` substituted to `${pkgs.jq}/bin/jq`, failing if `lib/hook-mode.sh` is already present in the plugin.
  - **Symlink-free copy verification (`assertNoSymlinksShell`)**: Fails the build if `find $out -type l` finds any remaining symlink inside a copied collection.
- `lib/hook-mode.sh` is ported cleanly into `agent-plugins-nix`.
- `tests/lib/helpers.sh` provides shared shell assertion helpers for fixture-based checks.

## Transition

- Create `lib/hook-mode.sh` from `agent-plugins-nixpkgs/lib/hook-mode.sh`.
- Create `lib/internal.nix` implementing `filterSource`, `readJsonManifest`, `excludeSkillsShell`, `hookModeHelperShell`, and `assertNoSymlinksShell`.
- Create `tests/lib/helpers.sh` with shared assertion utilities for check derivations.
