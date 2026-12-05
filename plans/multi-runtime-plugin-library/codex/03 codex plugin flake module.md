---
state: implemented
needs:
  - mk-codex-plugin
touches:
  - modules/codex-plugin.nix
  - flake.nix
  - tests/codex-plugin-flake-module.nix
observed-commit: ab5241f
---

# Codex plugin flake module

## Observed state

`flake.nix` exports no flake-parts consumer module for Codex plugin repositories.

## Desired state

- `modules/codex-plugin.nix` defines `perSystem.agent-plugins.codexPlugin` with the following options:

| Option | Default | Role |
| --- | --- | --- |
| `enable` | `false` | Enable building the repository's Codex plugin package |
| `src` | Required (`types.path`) | Plugin root containing `plugin.json` or `.codex-plugin/plugin.json` |
| `include` | `[ "plugin.json" ".codex-plugin/plugin.json" ".mcp.json" "skills" "scripts" ]` | Relative paths copied into the plugin derivation |
| `hookModeHelper` | `false` | Inject `lib/hook-mode.sh` with pinned `jq` |
| `postPatch` | `""` | Shell commands run after copying the plugin |
| `packageName` | `"codex-plugin"` | Output attribute name under `packages.<packageName>` |

- When enabled, the module builds `packages.${cfg.packageName}` with `self.lib.mkCodexPlugin` and, only when `options ? devshells`, registers a `codex-plugin-build` devshell command.
- `flake.nix` exports `flakeModules.codexPlugin = import ./modules/codex-plugin.nix { inherit self; }`.
- `tests/codex-plugin-flake-module.nix` evaluates the module through `flake-parts.lib.mkFlake` with and without `devshell` imported and builds the resulting package.

## Transition

- Create `modules/codex-plugin.nix`.
- Export `flakeModules.codexPlugin` from `flake.nix`.
- Add fixture-based consumer evaluation in `tests/codex-plugin-flake-module.nix`.
