---
state: implemented
needs:
  - shared-builder-primitives
touches:
  - lib/claude.nix
  - lib/default.nix
  - flake.nix
  - tests/mk-claude-plugin.nix
  - tests/exclude-skills-unknown-name.nix
  - tests/marketplace.nix
  - tests/safety-net-home.nix
  - tests/hook-mode.nix
observed-commit: ab5241f
---

# Claude Code builders

## Observed state

`flake.nix` exports `lib = { }` with no Claude Code builders or checks.

## Desired state

- `lib/claude.nix` implements three builders on top of `lib/internal.nix`:
  - **`lib.mkClaudePlugin`**: Overridable derivation reading `.claude-plugin/plugin.json`, setting `passthru.claudePluginName` and `passthru.version`, injecting `lib/hook-mode.sh`, and running `postPatch`.
  - **`lib.mkMarketplace`**: Writes `.claude-plugin/marketplace.json`, copies each plugin dereferencing symlinks (`cp -RL`), and fails if any symlink remains under `$out`.
  - **`lib.mkSafetyNetHome`**: Accepts a list of rulebook attrsets or `{ rulebooks, transparentWrappers ? [] }`, writing `rules/rule.json` and `rules/<name>/rulebook.json` as real files.
- `lib/default.nix` exports all three builders and `flake.nix` wires `flake.lib = import ./lib { inherit (nixpkgs) lib; }`.
- Fixture-based checks in `tests/` verify each builder without upstream plugin inputs:

| Check | Verifies |
| --- | --- |
| `tests/mk-claude-plugin.nix` | Manifest metadata, `include` filtering, `excludeSkills`, and `postPatch` |
| `tests/exclude-skills-unknown-name.nix` | Build failure when `excludeSkills` names an absent skill |
| `tests/marketplace.nix` | Generated `marketplace.json` and symlink-free plugin copies |
| `tests/safety-net-home.nix` | `rule.json` and `rulebook.json` output with and without `transparentWrappers` |
| `tests/hook-mode.nix` | `lib/hook-mode.sh` mode lookup (`off`, `remind`, `deny`) with pinned `jq` |

## Transition

- Implement `lib/claude.nix` using helpers from `lib/internal.nix`.
- Create `lib/default.nix` exporting the Claude Code builders and wire `flake.lib` in `flake.nix`.
- Add the five fixture-based check derivations in `tests/`.
