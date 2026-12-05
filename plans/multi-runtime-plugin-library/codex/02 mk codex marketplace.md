---
state: implemented
needs:
  - mk-codex-plugin
touches:
  - lib/codex.nix
  - lib/default.nix
  - tests/codex-marketplace.nix
observed-commit: ab5241f
---

# Codex marketplace builder

## Observed state

`agent-plugins-nix` has no marketplace builder for Codex's `~/.agents/plugins/marketplace.json`.

## Desired state

- `lib.mkCodexMarketplace pkgs { name, owner, plugins }` writes `$out/marketplace.json` with each plugin referenced via `source.source = "local"` and `source.path = "./plugins/${p.codexPluginName}"`, copies each plugin dereferencing symlinks into `$out/plugins/${p.codexPluginName}`, rejects duplicate `codexPluginName` values, and verifies zero symlinks remain under `$out`.
- `tests/codex-marketplace.nix` verifies `marketplace.json` schema, relative `./plugins/<name>` resolution, symlink-free output, and duplicate-name rejection.

## Transition

- Implement `mkCodexMarketplace` in `lib/codex.nix`.
- Export `mkCodexMarketplace` from `lib/default.nix`.
- Add fixture-based verification in `tests/codex-marketplace.nix`.
