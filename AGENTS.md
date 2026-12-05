# agent-plugins-nix

Pure Nix plugin builder library and Home Manager / nix-darwin module flake for AI coding agents (Claude Code, Antigravity, Codex, OpenCode).
Counterpart to `agent-skills-nix`; plugin package pins live in `agent-plugins-nixpkgs`, not here.

## Zero-plugin-pin invariant

The root flake carries no skill inputs, no third-party or first-party plugin package pins, and no `home-manager` or `nix-darwin` test inputs in `flake.lock`.
All checks in `tests/` build against minimal fixtures in `tests/fixtures/` and evaluate modules through standalone `nixpkgs.lib.evalModules` stubs.
Development skills live in the `skills-devshell/` sub-flake and are reconciled into `.agents/skills/` on `nix develop`.

## Repository layout

- `lib/`: Pure Nix builders (`internal.nix`, `hook-mode.sh`, `claude.nix`, `antigravity.nix`, `codex.nix`, `opencode.nix`, `default.nix`).
- `modules/`: Flake-parts consumer modules (`claude-plugin.nix`, `antigravity-plugin.nix`, `codex-plugin.nix`, `opencode-plugin.nix`), shared per-user runtime helpers (`lib/user-runtimes.nix`), `home-manager.nix`, and `darwin.nix`.
- `tests/`: Fixture-based check derivations (`default.nix`, `lib/helpers.sh`, `lib/darwin-activation.nix`, `fixtures/`, and per-feature check files).
- `plans/`: Declarative plan graph validated with `plans check`.

## Build and test

- `nix develop`: enters the dev shell and reconciles project skills into `.agents/skills/`.
- `nix fmt`: formats Nix and shell files with treefmt.
- `nix flake check`: evaluates all outputs and checks, including builder, module, and treefmt formatting checks.
