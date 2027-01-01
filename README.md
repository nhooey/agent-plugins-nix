# agent-plugins-nix

Pure Nix plugin builder library and Home Manager / nix-darwin module flake for AI coding agents (Claude Code, Antigravity, OpenAI Codex, and OpenCode).

This repository is the plugin counterpart to [`agent-skills-nix`](https://github.com/nhooey/agent-skills-nix), separating reusable plugin builders and activation modules from the package set in [`agent-plugins-nixpkgs`](https://github.com/nhooey/agent-plugins-nixpkgs).
Its `flake.lock` carries zero third-party or first-party plugin package pins; all checks build against inline fixtures in `tests/fixtures/`.

## Public outputs

### Builders (`lib.*`)

Every builder takes `pkgs` first so it evaluates for any system.
Single-plugin builders return overridable derivations via `lib.makeOverridable`.

| Runtime | Builder | Output contract |
| --- | --- | --- |
| Claude Code | `lib.mkClaudePlugin` | Reads `.claude-plugin/plugin.json`; sets `passthru.{claudePluginName,version}`; injects `lib/hook-mode.sh` with pinned `jq` |
| Claude Code | `lib.mkMarketplace` | Writes `.claude-plugin/marketplace.json` and symlink-free plugin copies |
| Claude Code | `lib.mkSafetyNetHome` | Writes `rules/rule.json` and `rules/<name>/rulebook.json` as real files |
| Antigravity | `lib.mkAntigravityPlugin` | Reads `.antigravity-plugin/plugin.json` (falling back to root `plugin.json`); validates optional JSON manifests (`mcp_config.json`, `mcp.json`, `com.google.antigravity/mcp_config.json`, `hooks.json`, `agents.json`, `skills.json`, `rules.json`, `auth.json`); rejects `hooks/hooks.json` without root `hooks.json` and Claude-style top-level `"hooks"` wrappers; opt-in `hookModeHelper` |
| Antigravity | `lib.mkAntigravityPluginDir` | Builds a flat one-level symlink-free store directory for `~/.gemini/config/plugins.json` |
| OpenAI Codex | `lib.mkCodexPlugin` | Reads `plugin.json` (with `.codex-plugin/plugin.json` fallback); validates optional `mcp.json` and `.mcp.json`; opt-in `hookModeHelper` |
| OpenAI Codex | `lib.mkCodexMarketplace` | Writes `marketplace.json` (`source.source = "local"`, `./plugins/<name>`) and symlink-free copies under `plugins/` |
| OpenCode | `lib.mkOpenCodePlugin` | Packages single-file (`.js`/`.ts`) or directory (`package.json`) JS/TS plugins; verifies entry point; does not inject `lib/hook-mode.sh` |

### Consumer flake-parts modules (`flakeModules.*`)

Each flake module exposes options under `perSystem.agent-plugins.*`, builds `packages.<packageName>`, and registers a `<runtime>-build` command in `devshells.default.commands` when `numtide/devshell` is imported:

| Flake module | Option namespace | Default `packageName` |
| --- | --- | --- |
| `flakeModules.claudePlugin` | `perSystem.agent-plugins.claudePlugin` | `"plugin"` |
| `flakeModules.antigravityPlugin` | `perSystem.agent-plugins.antigravityPlugin` | `"antigravity-plugin"` |
| `flakeModules.codexPlugin` | `perSystem.agent-plugins.codexPlugin` | `"codex-plugin"` |
| `flakeModules.openCodePlugin` | `perSystem.agent-plugins.openCodePlugin` | `"opencode-plugin"` |

### Activation modules (`homeManagerModules.default`, `darwinModules.default`)

Both modules configure options under `services.agent-plugins` with runtime paths, plugin surface locations, and canonical hook modes projected from [`agent-harness-specs`](https://github.com/nhooey/agent-harness-specs) (`inputs.agent-harness-specs.lib.registry`, IFD-free):

- **`homeManagerModules.default`**: Manages per-user files via `home.file` and `home.sessionVariables.AGENT_HOOK_MODES`:
  - `services.agent-plugins.antigravity.{enable,plugins,linkIntoPluginsDir,inherits,extraEntries}` -> `~/.gemini/config/plugins/<name>` (by default, via `linkIntoPluginsDir = true`) and `~/.gemini/config/plugins.json` (leaves `~/.gemini/config/config.json` user-owned).
  - `services.agent-plugins.codex.{enable,plugins,preinstallPlugins,marketplaceName,marketplaceOwner}` -> `~/.agents/plugins/marketplace.json`, `~/.agents/plugins/plugins`, and optional `~/.codex/plugins/<name>` (leaves `~/.codex/config.toml` user-owned).
  - `services.agent-plugins.opencode.{enable,plugins,manageConfig,extraConfig}` -> `~/.config/opencode/plugins/<name>.<ext>` or `<name>/` (leaves `~/.config/opencode/opencode.json` user-owned unless `manageConfig = true`).
  - `services.agent-plugins.hookModes` -> `home.sessionVariables.AGENT_HOOK_MODES` (`off`, `remind`, `block`; legacy `deny` emits a deprecation warning and normalizes to `block`).
- **`darwinModules.default`**: Manages root-owned Claude Code settings at `/Library/Application Support/ClaudeCode/managed-settings.d/` (`enable`, `managedPlugins`, `userPlugins`, `marketplaceName`, `marketplaceOwner`, `ccSafetyNet.{rulebooks,transparentWrappers}`, `hookModes`, `extraSettings`, `dropInName`), plus optional per-user `antigravity`, `codex`, and `opencode` submodules for macOS hosts without Home Manager (configured with `user` or `system.primaryUser`).

## Consumer examples

### Packaging a plugin in a flake-parts repository

```nix
{
  imports = [ inputs.agent-plugins-nix.flakeModules.claudePlugin ];

  perSystem = {
    agent-plugins.claudePlugin = {
      enable = true;
      src = ./.;
    };
  };
}
```

Swap `claudePlugin` for `antigravityPlugin`, `codexPlugin`, or `openCodePlugin` for the other runtimes.

### Installing per-user plugins with Home Manager

```nix
{
  imports = [ inputs.agent-plugins-nix.homeManagerModules.default ];

  services.agent-plugins = {
    antigravity = {
      enable = true;
      plugins = [ myAntigravityPlugin ];
    };
    codex = {
      enable = true;
      plugins = [ myCodexPlugin ];
      preinstallPlugins = [ myCodexPlugin ];
    };
    opencode = {
      enable = true;
      plugins = [ myOpenCodePlugin ];
    };
    hookModes.scratchpad-guard = "block";
  };
}
```

### Installing managed Claude Code plugins with nix-darwin

```nix
{
  imports = [ inputs.agent-plugins-nix.darwinModules.default ];

  services.agent-plugins = {
    enable = true;
    managedPlugins = [ myClaudePlugin ];
    hookModes.scratchpad-guard = "block";
  };
}
```

## Deprecation policy

Before removing or renaming any public flake library output (`lib.*`), flake-parts, Home Manager, or nix-darwin module option, or plugin manifest or config JSON key, keep a compatibility shim for at least one full input-bump cascade across downstream consumers.

- **Library outputs (`lib.*`):** keep the old attribute as a wrapper emitting `lib.warn` or `builtins.warn` and delegating to the replacement.
- **Module options (`flakeModules.*`, `homeManagerModules.default`, `darwinModules.default`):** keep the old option via `lib.mkRenamedOptionModule` (or an explicit `warnings` entry) so existing evaluations continue to work while warning consumers to migrate.
- **JSON manifests and configs (`schemas/*.v1.schema.json`):** keep retiring keys accepted by the versioned JSON Schema 2020-12 contract with `"deprecated": true` for the full cascade window, and remove them only after all downstream consumers have migrated.

## Development

- `nix develop`: enters the dev shell.
- `nix fmt`: formats Nix and shell files with treefmt.
- `nix flake check`: runs all fixture-based builder, flake-module, Home Manager, nix-darwin, JSON Schema validation, and formatting checks.
- `tests/integration/harness-integration-test.sh`: runs headless integration tests against Nix-built `claude-code`, `codex`, and `opencode` CLIs plus `agy` from `PATH` (pass `--use-path` to use host-installed CLIs).
