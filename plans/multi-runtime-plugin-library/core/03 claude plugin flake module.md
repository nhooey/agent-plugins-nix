---
state: implemented
needs:
  - claude-code-builders
touches:
  - modules/claude-plugin.nix
  - flake.nix
  - tests/claude-plugin-flake-module.nix
observed-commit: ab5241f
---

# Claude plugin flake module

## Observed state

`flake.nix` exports `flakeModules = { }` with no consumer flake-parts module for Claude Code plugins.

## Desired state

- `modules/claude-plugin.nix` defines `perSystem.agent-plugins.claudePlugin` with the following options:

| Option | Default | Role |
| --- | --- | --- |
| `enable` | `false` | Enable building the repository's Claude Code plugin package |
| `src` | Required (`types.path`) | Plugin root containing `.claude-plugin/plugin.json` |
| `include` | `[ ".claude-plugin/plugin.json" "defaults" "hooks" "src" "types" ]` | Relative paths copied into the plugin derivation |
| `postPatch` | `""` | Shell commands run after `lib/hook-mode.sh` injection |
| `packageName` | `"plugin"` | Output attribute name under `packages.<packageName>` |

- When enabled, the module builds `packages.${cfg.packageName}` with `self.lib.mkClaudePlugin` and, only when `options ? devshells`, registers a `plugin-build` command in `devshells.default.commands`.
- `flake.nix` exports `flakeModules.claudePlugin = import ./modules/claude-plugin.nix { inherit self; }`.
- `tests/claude-plugin-flake-module.nix` evaluates `flakeModules.claudePlugin` through `flake-parts.lib.mkFlake` both with and without `devshell` imported and builds the resulting package.

## Transition

- Create `modules/claude-plugin.nix` matching the option interface from `agent-plugins-nixpkgs`.
- Export `flakeModules.claudePlugin` from `flake.nix`.
- Add `tests/claude-plugin-flake-module.nix` exercising consumer evaluation against an inline fixture plugin.
