---
state: implemented
needs:
  - shared-builder-primitives
  - claude-code-builders
  - claude-plugin-flake-module
---

# Core library primitives and Claude Code baseline

Shared internal builder mechanics in `lib/` plus the Claude Code builders (`lib.mkClaudePlugin`, `lib.mkMarketplace`, `lib.mkSafetyNetHome`) and `flakeModules.claudePlugin` migrated from `agent-plugins-nixpkgs` onto that shared core.

## Subsystem contract

- **`lib/internal.nix`**: Centralizes shared builder mechanics:
  - `lib.fileset` `include` filtering.
  - `excludeSkills` removal with unknown-name failure.
  - JSON manifest validation.
  - Symlink-free collection copying.
  - Opt-in `lib/hook-mode.sh` injection.
- **Claude Code builders**: `lib.mkClaudePlugin`, `lib.mkMarketplace`, and `lib.mkSafetyNetHome` preserve exact call signatures, `passthru` attributes (`claudePluginName`, `version`), and override behavior from `agent-plugins-nixpkgs`.
- **`flakeModules.claudePlugin`**: Exposes `perSystem.agent-plugins.claudePlugin` and adds the `plugin-build` devshell command only when `options ? devshells`.

## Why it splits into leaves

1. `shared-builder-primitives` builds and verifies the common internal helpers so all four runtime builders share one implementation.
2. `claude-code-builders` implements `lib.mkClaudePlugin`, `lib.mkMarketplace`, and `lib.mkSafetyNetHome` on top of the shared primitives with fixture-based checks.
3. `claude-plugin-flake-module` implements `flakeModules.claudePlugin` and its consumer evaluation check.

## Non-Goals

- Antigravity, Codex, or OpenCode builders (owned by `antigravity/`, `codex/`, and `opencode/`).
- Home Manager or nix-darwin module wiring (owned by `modules/`).
- Vendored or first-party plugin packages (owned by `agent-plugins-nixpkgs`).

## Desired state

- Core library and module files are implemented and exported from `flake.nix`:
  - `lib/internal.nix` and `lib/hook-mode.sh`.
  - `lib/claude.nix` and `lib/default.nix`.
  - `modules/claude-plugin.nix`.
- All Claude Code builder and flake-module checks pass using inline fixtures with zero external plugin inputs.

### Check

- `nix build --no-link .#checks.<system>.mk-claude-plugin .#checks.<system>.exclude-skills-unknown-name .#checks.<system>.marketplace .#checks.<system>.safety-net-home .#checks.<system>.hook-mode .#checks.<system>.claude-plugin-flake-module` succeeds.
