---
state: implemented
needs:
  - mk-antigravity-plugin
touches:
  - modules/antigravity-plugin.nix
  - flake.nix
  - tests/antigravity-plugin-flake-module.nix
observed-commit: ab5241f
---

# Antigravity plugin flake module

## Observed state

`flake.nix` exports no flake-parts consumer module for Antigravity plugin repositories.

## Desired state

- `modules/antigravity-plugin.nix` defines `perSystem.agent-plugins.antigravityPlugin` with the following options:

| Option | Default | Role |
| --- | --- | --- |
| `enable` | `false` | Enable building the repository's Antigravity plugin package |
| `src` | Required (`types.path`) | Plugin root containing `plugin.json` |
| `include` | `[ "plugin.json" "mcp_config.json" "hooks.json" "rules" "skills" "scripts" ]` | Relative paths copied into the plugin derivation |
| `hookModeHelper` | `false` | Inject `lib/hook-mode.sh` with pinned `jq` |
| `postPatch` | `""` | Shell commands run after copying the plugin |
| `packageName` | `"antigravity-plugin"` | Output attribute name under `packages.<packageName>` |

- When enabled, the module builds `packages.${cfg.packageName}` with `self.lib.mkAntigravityPlugin` and, only when `options ? devshells`, registers an `antigravity-plugin-build` devshell command.
- `flake.nix` exports `flakeModules.antigravityPlugin = import ./modules/antigravity-plugin.nix { inherit self; }`.
- `tests/antigravity-plugin-flake-module.nix` evaluates the module through `flake-parts.lib.mkFlake` with and without `devshell` imported and builds the resulting package.

## Transition

- Create `modules/antigravity-plugin.nix`.
- Export `flakeModules.antigravityPlugin` from `flake.nix`.
- Add fixture-based consumer evaluation in `tests/antigravity-plugin-flake-module.nix`.
