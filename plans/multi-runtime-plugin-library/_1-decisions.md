# Multi-runtime plugin library decisions

Design choices and alternatives considered for `agent-plugins-nix`, aligned with the cross-repo decisions recorded in `agent-plugins-nixpkgs`'s `multi-runtime-plugin-support` plan.

## Zero plugin pins in `flake.lock`

**Decision**: Keep `agent-plugins-nix` strictly free of third-party and first-party plugin inputs (mirroring `agent-skills-nix`), testing every builder and module against minimal inline fixtures in `tests/`.

**Alternatives considered**:

- **Import a few first-party plugins as test inputs**: Reintroduces circular flake dependencies when those plugins import `agent-plugins-nix`, and couples library CI to upstream plugin churn.

## Per-runtime builders over shared internal primitives

**Decision**: Expose explicit per-runtime builders (`mkClaudePlugin`, `mkAntigravityPlugin`, `mkCodexPlugin`, `mkOpenCodePlugin`) over shared internal helpers in `lib/internal.nix`:

- `lib.fileset` `include` filtering.
- `excludeSkills` removal with unknown-name failure.
- JSON manifest validation.
- Symlink-free collection copying.
- Opt-in `lib/hook-mode.sh` injection.

**Alternatives considered**:

- **Single `mkPlugin { runtime = "..."; ... }` function**: Hides runtime-specific arguments, manifest paths, and `passthru` attributes behind runtime-conditional branches, worsening option discovery and error messages.

## Antigravity registration: `plugins.json` vs symlinks in `~/.gemini/config/plugins/`

**Decision**: Build a flat one-level store collection (`lib.mkAntigravityPluginDir`) and register it in `~/.gemini/config/plugins.json` via `entries`.

**Alternatives considered**:

- **Symlink each plugin directly into `~/.gemini/config/plugins/<name>`**: Mixes Nix-managed entries into the directory where users develop local plugins and where `agy plugin install` writes mutable state.
  Using `plugins.json` with `inherits` and `extraEntries` keeps `~/.gemini/config/plugins/` clean for local work.

## Codex registration: `~/.agents/plugins/marketplace.json` vs direct `~/.codex/plugins/` symlinks

**Decision**: Build a store collection and manifest (`lib.mkCodexMarketplace`) and wire `~/.agents/plugins/marketplace.json`, with optional `~/.codex/plugins/<name>` links for pre-installed plugins.

**Alternatives considered**:

- **Symlink into `~/.codex/plugins/` without `marketplace.json`**: Bypasses Codex's marketplace discovery and `codex plugin list` / `codex plugin install <name>@<marketplace>` workflow.
- **Write `marketplace.json` with no pre-install option**: Requires a manual `codex plugin install` after every rebuild when declarative activation is desired.

## OpenCode registration: `~/.config/opencode/plugins/` symlinks vs `opencode.json`

**Decision**: Symlink pre-bundled Nix-built plugins into `~/.config/opencode/plugins/<name>.js` (or `<name>/`) via `home.file`, leaving `~/.config/opencode/opencode.json` user-owned unless explicitly opted in.

**Alternatives considered**:

- **Write `~/.config/opencode/opencode.json` unconditionally**: Clobbers user-managed settings (models, providers, permissions) because OpenCode stores all configuration in one JSON/JSONC file.

## Module ownership and option namespace

**Decision**: Expose `homeManagerModules.default` as the primary per-user module for Antigravity, Codex, and OpenCode under `services.agent-plugins.{antigravity,codex,opencode}`, and add matching optional per-user submodules to `darwinModules.default` alongside Claude Code's root-owned managed settings.

**Alternatives considered**:

- **Use `programs.agent-plugins.*` in Home Manager**: Splits option paths between `darwinModules.default` (`services.agent-plugins`) and `homeManagerModules.default` (`programs.agent-plugins`).
- **Support nix-darwin only**: Excludes NixOS and Linux Home Manager users even though Antigravity, Codex, and OpenCode store global plugin config under `$HOME`.

## Hook-mode helper: opt-in for non-Claude runtimes

**Decision**: Keep `lib/hook-mode.sh` injection enabled by default in `lib.mkClaudePlugin` (preserving backwards compatibility), opt-in (`hookModeHelper ? false`) in `lib.mkAntigravityPlugin` and `lib.mkCodexPlugin`, and absent in `lib.mkOpenCodePlugin` (which executes JS/TS modules rather than shell hooks).

**Alternatives considered**:

- **Always inject `lib/hook-mode.sh` into every runtime**: Pollutes non-shell plugins (MCP-only, skill-only, or JS/TS) with an unused shell script and risks colliding with a plugin's own `lib/` directory.
