# agent-plugins-nix

Pure Nix plugin builder library and Home Manager / nix-darwin module flake for AI coding agents (Claude Code, Antigravity, Codex, OpenCode).
Counterpart to `agent-skills-nix`; plugin package pins live in `agent-plugins-nixpkgs`, not here.

## Zero-plugin-pin invariant

The root flake carries no skill inputs, no third-party or first-party plugin package pins, and no `home-manager` or `nix-darwin` test inputs in `flake.lock`.
All checks in `tests/` build against minimal fixtures in `tests/fixtures/` and evaluate modules through standalone `nixpkgs.lib.evalModules` stubs.
Development skills are declared in `.agents/skills.yaml` and reconciled into `.agents/skills/` with `nix run github:nhooey/agent-skills-nix#reconcile` (or automatically via `direnv`).

## Repository layout

- `lib/`: Pure Nix builders and harness-spec projections (`harness-specs.nix`, `internal.nix`, `hook-mode.sh`, `claude.nix`, `antigravity.nix`, `codex.nix`, `opencode.nix`, `default.nix`).
- `modules/`: Typed module directories: `flake-parts/` consumer modules (`claude-plugin.nix`, `antigravity-plugin.nix`, `codex-plugin.nix`, `opencode-plugin.nix`), shared per-user runtime helpers (`lib/user-runtimes.nix`), `home-manager/default.nix`, and `darwin/default.nix`.
- `schemas/`: Versioned JSON Schema 2020-12 files (`*.v1.schema.json`) validating plugin manifests and generated config contracts offline.
- `tests/`: Fixture-based check derivations (`default.nix`, `helpers/helpers.sh`, `helpers/darwin-activation.nix`, `fixtures/`, `integration/`, and `unit/` per-feature check files).
- `plans/`: Declarative plan graph validated with `plans check`.

## Deprecation policy

Before removing or renaming any public flake library output (`lib.*`), flake-parts, Home Manager, or nix-darwin module option, or plugin manifest or config JSON key, keep a compatibility shim for at least one full input-bump cascade across downstream consumers.
Emit a deprecation warning from every shim using `lib.warn` or `builtins.warn` for library functions and `lib.mkRenamedOptionModule` (or `warnings`) for module options, and mark retiring JSON Schema properties with `"deprecated": true` during their deprecation window.
Delete a compatibility shim or retiring schema key only after all downstream consumers have migrated and a full bump cascade has completed.

## Build and test

- `nix develop`: enters the dev shell.
- `nix fmt`: formats Nix and shell files with treefmt.
- `nix flake check`: evaluates all outputs and checks, including builder, module, schema validation, and treefmt formatting checks.
