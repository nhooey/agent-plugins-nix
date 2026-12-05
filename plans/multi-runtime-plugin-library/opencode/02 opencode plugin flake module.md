---
state: implemented
needs:
  - mk-opencode-plugin
touches:
  - modules/opencode-plugin.nix
  - flake.nix
  - tests/opencode-plugin-flake-module.nix
observed-commit: ab5241f
---

# OpenCode plugin flake module

## Observed state

`flake.nix` exports no flake-parts consumer module for OpenCode plugin repositories.

## Desired state

- `modules/opencode-plugin.nix` defines `perSystem.agent-plugins.openCodePlugin` with the following options:

| Option | Default | Role |
| --- | --- | --- |
| `enable` | `false` | Enable building the repository's OpenCode plugin package |
| `src` | Required (`types.path`) | Single `.js`/`.ts` file or directory containing `package.json` |
| `name` | `null` | Override plugin name instead of reading `package.json` or filename |
| `version` | `null` | Override plugin version instead of reading `package.json` |
| `entry` | `null` | Override entry point instead of reading `package.json` `main` |
| `include` | `null` | Relative paths copied into a directory plugin derivation |
| `postPatch` | `""` | Shell commands run after copying the plugin |
| `packageName` | `"opencode-plugin"` | Output attribute name under `packages.<packageName>` |

- When enabled, the module builds `packages.${cfg.packageName}` with `self.lib.mkOpenCodePlugin` and, only when `options ? devshells`, registers an `opencode-plugin-build` devshell command.
- `flake.nix` exports `flakeModules.openCodePlugin = import ./modules/opencode-plugin.nix { inherit self; }`.
- `tests/opencode-plugin-flake-module.nix` evaluates the module through `flake-parts.lib.mkFlake` with and without `devshell` imported and builds the resulting package.

## Transition

- Create `modules/opencode-plugin.nix`.
- Export `flakeModules.openCodePlugin` from `flake.nix`.
- Add fixture-based consumer evaluation in `tests/opencode-plugin-flake-module.nix`.
