---
state: implemented
needs:
  - mk-antigravity-plugin-dir
  - mk-codex-marketplace
  - mk-opencode-plugin
touches:
  - modules/home-manager.nix
  - flake.nix
  - tests/home-manager-module.nix
observed-commit: ab5241f
---

# Home Manager module

## Observed state

`flake.nix` exports `homeManagerModules = { }` with no Home Manager module implementation or test harness.

## Desired state

- `modules/home-manager.nix` exposes `services.agent-plugins` with three runtime submodules and shared `hookModes`:

| Submodule | Options | Managed output | Left user-owned |
| --- | --- | --- | --- |
| `antigravity` | `enable`<br/>`plugins`<br/>`inherits` (`[ ]`)<br/>`extraEntries` | `.gemini/config/plugins.json` via `lib.mkAntigravityPluginDir` | `.gemini/config/config.json` |
| `codex` | `enable`<br/>`plugins`<br/>`preinstallPlugins`<br/>`marketplaceName`<br/>`marketplaceOwner` | `.agents/plugins/marketplace.json` via `lib.mkCodexMarketplace`<br/>`.codex/plugins/<name>` for `preinstallPlugins` | `.codex/config.toml` |
| `opencode` | `enable`<br/>`plugins`<br/>`manageConfig` (`false`) | `.config/opencode/plugins/<name>.js` (or `<name>/`) | `.config/opencode/opencode.json` (unless `manageConfig = true`) |
| `hookModes` | `attrsOf (enum [ "off" "remind" "deny" ])` | `home.sessionVariables.AGENT_HOOK_MODES` | — |

- Assertions reject duplicate plugin names within each runtime.
- `flake.nix` exports `homeManagerModules.default = import ./modules/home-manager.nix { inherit self; }`.
- `tests/home-manager-module.nix` evaluates the module via standalone `nixpkgs.lib.evalModules` with minimal `home.file`, `home.sessionVariables`, and `assertions` stubs.

## Transition

- Create `modules/home-manager.nix` with option definitions, assertions, and generated file wiring.
- Export `homeManagerModules.default` from `flake.nix`.
- Add standalone `evalModules` checks in `tests/home-manager-module.nix`.
