# Plans

Version-controlled declarative plan graphs for `agent-plugins-nix`.

## Active plans

No active plans.

## Ownership boundary with `agent-plugins-nixpkgs`

- **`agent-plugins-nix` owns:**
  - Zero-package-pin plugin builders (`lib.*`).
  - Consumer flake-parts modules (`flakeModules.*`).
  - User and system activation modules (`homeManagerModules.default`, `darwinModules.default`).
  - Fixture-based test suite (`tests/`).
- **`agent-plugins-nixpkgs` owns:**
  - Third-party and first-party plugin package pins (`pkgs/`).
  - CC Safety Net rulebook data (`safetyNetRulebooks`).
  - Consumer migration of downstream plugin repositories.

## Commands

```bash
plans status                 # totals and domain rollups
plans ready                  # unblocked transitions grouped into parallel waves
plans check --stale          # validate schema, links, lifecycle, and observed commits
plans graph --format mermaid # export DAG with directory subgraphs
```
