# agent-plugins-nix

Pure Nix plugin builder library and Home Manager / nix-darwin module flake for AI coding agents (Claude Code, Antigravity, Codex, OpenCode).
Counterpart to `agent-skills-nix`; plugin package pins live in `agent-plugins-nixpkgs`, not here.

The root flake carries no skill inputs or plugin package pins.
Development skills live in the `skills-devshell/` sub-flake and are reconciled into `.agents/skills/` on `nix develop`.

## Build and test

- `nix develop`: enters the dev shell and reconciles project skills into `.agents/skills/`.
- `nix fmt`: formats Nix and shell files with treefmt.
- `nix flake check`: evaluates all outputs and checks, including treefmt formatting.
