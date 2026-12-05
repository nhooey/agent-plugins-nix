---
state: implemented
needs:
  - core-goal
  - antigravity-goal
  - codex-goal
  - opencode-goal
  - modules-goal
touches:
  - flake.nix
  - tests/default.nix
  - README.md
  - AGENTS.md
observed-commit: ab5241f
---

# Documentation and full check wiring

## Observed state

`flake.nix` defines no `checks` output beyond `treefmt-nix`, and `README.md` still describes the repository as a bootstrapped skeleton.

## Desired state

- `tests/default.nix` aggregates all builder, flake-parts module, Home Manager module, and nix-darwin module checks, wired into `perSystem.checks` in `flake.nix` alongside the `treefmt` formatting check.
- `flake.lock` contains zero third-party or first-party plugin package inputs.
- `README.md` documents:
  - Public outputs (`lib.*`, `flakeModules.*`, `homeManagerModules.default`, `darwinModules.default`).
  - Option namespaces under `services.agent-plugins.*` and `perSystem.agent-plugins.*`.
  - Minimal consumer examples for Claude Code, Antigravity, Codex, and OpenCode.
- `AGENTS.md` documents the repository layout (`lib/`, `modules/`, `tests/`, `plans/`), build and check commands, and the zero-plugin-pin invariant.

## Transition

- Create `tests/default.nix` aggregating all checks and wire it into `flake.nix`.
- Update `README.md` and `AGENTS.md` with the public API and development workflow.
- Run `nix fmt` and `nix flake check` to verify every check and formatting rule passes cleanly.
