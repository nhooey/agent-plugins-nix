---
state: implemented
needs:
  - core-goal
  - antigravity-goal
  - codex-goal
  - opencode-goal
  - modules-goal
  - docs-and-checks
---

# Multi-runtime plugin library

`agent-plugins-nix` is the pure Nix plugin builder library and module flake counterpart to `agent-skills-nix`.
Separating plugin builders and Home Manager / nix-darwin modules from the package aggregator in `agent-plugins-nixpkgs` eliminates circular flake dependencies for first-party plugin repositories and keeps `flake.lock` free of plugin package pins.
This plan builds the builder library, consumer flake-parts modules, declarative Home Manager and nix-darwin modules, and fixture-based check suite for four coding-agent runtimes.

## Runtime matrix

| Runtime | Manifest | Builders | Flake module | Registration target | Hook-mode helper |
| --- | --- | --- | --- | --- | --- |
| [Claude Code](core/_0-overview.md) | `.claude-plugin/plugin.json` | `mkClaudePlugin`<br/>`mkMarketplace`<br/>`mkSafetyNetHome` | `claudePlugin` | `/Library/Application Support/ClaudeCode/managed-settings.d/` | Default on |
| [Antigravity](antigravity/_0-overview.md) | `plugin.json` | `mkAntigravityPlugin`<br/>`mkAntigravityPluginDir` | `antigravityPlugin` | `~/.gemini/config/plugins.json` | Opt-in (`false`) |
| [OpenAI Codex](codex/_0-overview.md) | `plugin.json` or `.codex-plugin/plugin.json` | `mkCodexPlugin`<br/>`mkCodexMarketplace` | `codexPlugin` | `~/.agents/plugins/marketplace.json`<br/>Optional `~/.codex/plugins/<name>` | Opt-in (`false`) |
| [OpenCode](opencode/_0-overview.md) | `package.json` or `.js`/`.ts` file | `mkOpenCodePlugin` | `openCodePlugin` | `~/.config/opencode/plugins/` | None (JS/TS) |

Shared by all four: overridable derivations via `lib.makeOverridable`, `lib.fileset` `include` filtering, `postPatch` hook, optional `devshells.default` build command, and fixture-based checks with zero plugin pins in `flake.lock`.

## Architecture and domain split

```mermaid
flowchart LR
  core["core/ (internal primitives + Claude Code)"]
  ag["antigravity/"]
  cx["codex/"]
  oc["opencode/"]
  mods["modules/ (Home Manager + nix-darwin)"]
  docs["docs/ (checks + docs)"]

  core --> ag
  core --> cx
  core --> oc
  core --> mods
  ag --> mods
  cx --> mods
  oc --> mods
  mods --> docs
```

- **Core (`core/`)**: Shared internal primitives in `lib/internal.nix` plus the Claude Code builders and `flakeModules.claudePlugin`.
- **Antigravity (`antigravity/`)**: Native plugin and flat directory builders plus `flakeModules.antigravityPlugin`.
- **Codex (`codex/`)**: Native plugin and local marketplace builders plus `flakeModules.codexPlugin`.
- **OpenCode (`opencode/`)**: Single-file and directory JS/TS plugin builder plus `flakeModules.openCodePlugin`.
- **Modules (`modules/`)**: `homeManagerModules.default` and `darwinModules.default` under `services.agent-plugins.*`.
- **Documentation (`docs/`)**: Flake check aggregation, `README.md` and `AGENTS.md` API docs, and full `nix flake check` verification.

See [_1-decisions.md](_1-decisions.md) for the alternatives considered behind each architectural choice.

## Non-Goals

- **Plugin package pins in `pkgs/`**: Packaging specific third-party or first-party plugins belongs in `agent-plugins-nixpkgs`.
- **Migrating downstream repositories**: Updating `agent-plugins-nixpkgs` and first-party plugin repositories to consume `agent-plugins-nix` is owned by `agent-plugins-nixpkgs`'s `multi-runtime-plugin-support` plan.
- **Cross-runtime plugin translation**: Each builder targets its runtime's native contract rather than converting between manifest formats.
- **Managing interactive user state files**: Leave user-owned mutable config files untouched:
  - Antigravity `~/.gemini/config/config.json` (enable/disable toggles).
  - Codex `~/.codex/config.toml`.
  - OpenCode `~/.config/opencode/opencode.json` (unless explicitly opted in).
- **Workspace-scoped plugin configs**: Project-level `.agents/plugins.json`, `.agents/plugins/marketplace.json`, and `.opencode/plugins/` live in individual repositories rather than global modules.

## Rabbit Holes

> [!WARNING]
> Avoid these four scope traps while implementing builders and modules; each creates brittle coupling or bloats `flake.lock`.

- **Universal `mkPlugin` schema**: The four runtimes differ in manifest paths, hook execution, and module format; forcing one generic builder leaks runtime conditionals into every call site.
- **Rewriting `mcp_config.json`, `.mcp.json`, or `hooks.json` inside builders**: Parsing arbitrary hook or MCP commands creates schema coupling; store-path substitutions belong in `postPatch`.
- **Pulling `home-manager` or `nix-darwin` into `flake.lock` for tests**: Standalone `nixpkgs.lib.evalModules` checks with minimal option stubs verify generated files and assertions without heavy test inputs.
- **Runtime npm installation at OpenCode startup**: Relying on Bun to fetch npm packages on launch breaks offline reproducibility; `lib.mkOpenCodePlugin` packages self-contained build-time artifacts.

## Desired state

- `agent-plugins-nix` exports all builders, flake-parts modules, and Home Manager / nix-darwin modules listed in the runtime matrix above.
- `flake.lock` contains zero third-party or first-party plugin package inputs; all checks build against inline fixtures.
- Every builder, flake-parts module, Home Manager module, and nix-darwin module has a passing check under `checks.<system>.*`.
- `README.md` and `AGENTS.md` document the public API, option namespaces, and check commands.

### Check

- `nix flake check` passes across all runtime builders, flake-parts modules, Home Manager and nix-darwin modules, and treefmt formatting checks.
