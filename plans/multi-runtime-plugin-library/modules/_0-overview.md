---
state: implemented
needs:
  - home-manager-module
  - darwin-module
---

# Home Manager and nix-darwin module wiring

Declarative installation of Nix-built Antigravity, Codex, and OpenCode plugins via Home Manager, plus nix-darwin integration combining Claude Code root-owned managed settings with optional per-user multi-runtime activation.

## Subsystem contract

- `homeManagerModules.default` exposes `services.agent-plugins.{antigravity,codex,opencode}` and optional `services.agent-plugins.hookModes`, managing per-user files via `home.file` and `home.sessionVariables.AGENT_HOOK_MODES`.
- `darwinModules.default` preserves all Claude Code `services.agent-plugins.*` options and root-owned `/Library/Application Support/ClaudeCode/managed-settings.d/` behavior unchanged, and adds optional per-user `services.agent-plugins.{antigravity,codex,opencode}` activation for macOS hosts without Home Manager.

## Why it splits into leaves

1. `home-manager-module` defines the canonical `services.agent-plugins.{antigravity,codex,opencode}` option schemas, generated files, duplicate-name assertions, and standalone `nixpkgs.lib.evalModules` harness.
2. `darwin-module` ports Claude Code managed settings from `agent-plugins-nixpkgs` and reuses the per-user runtime artifacts inside `modules/darwin.nix`.

## Non-Goals

- Writing `~/.gemini/config/config.json` (Antigravity interactive toggles) or `~/.codex/config.toml`.
- Managing Claude Code root-owned managed settings inside `homeManagerModules.default`.

## Desired state

- `homeManagerModules.default` and `darwinModules.default` are exported from `flake.nix`.
- Both modules are verified via standalone `nixpkgs.lib.evalModules` checks without adding `home-manager` or `nix-darwin` to `flake.lock`.

### Check

- `nix build --no-link .#checks.<system>.home-manager-module .#checks.<system>.darwin-module` succeeds.
