# agent-plugins-nix

Pure Nix plugin builder library and Home Manager / nix-darwin module flake for AI coding agents (Claude Code, Antigravity, Codex, OpenCode).

This repository is the plugin counterpart to [`agent-skills-nix`](https://github.com/nhooey/agent-skills-nix), separating reusable plugin builders and system modules from the package set in [`agent-plugins-nixpkgs`](https://github.com/nhooey/agent-plugins-nixpkgs).
It carries no plugin package pins of its own.

## Status

Bootstrapped flake skeleton; plugin builders, flake-parts modules, and Home Manager / nix-darwin modules are being planned under `plans/`.

## Development

Enter the development shell with `nix develop` to install the project's agent skills into `.agents/skills/`.
Run `nix fmt` to format files and `nix flake check` to verify formatting and checks.
