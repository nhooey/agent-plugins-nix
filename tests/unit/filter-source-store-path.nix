# Verifies filterSource and all runtime plugin builders accept store-path strings,
# flake-input attrsets (`outPath`), and derivations with `include != null` while
# preserving Nix string context without `builtins.unsafeDiscardStringContext`.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  internal = import ../../lib/internal.nix { inherit lib; };

  # Store-path string with string context (same shape as `"${inputs.foo-src}"`).
  claudeStoreRoot = "${builtins.path {
    path = ../fixtures/claude-plugin;
    name = "claude-plugin-store-src";
  }}";

  # Store-path subdirectory string with string context (same shape as `"${inputs.repo-src}/plugin"`).
  fixturesStoreRoot = "${builtins.path {
    path = ../fixtures;
    name = "agent-plugins-fixtures-store";
  }}";
  claudeStoreSubdir = "${fixturesStoreRoot}/claude-plugin";

  # Flake-input-shaped attrset with `outPath` (same shape as `inputs.foo-src`).
  claudeFlakeInput = {
    outPath = builtins.path {
      path = ../fixtures/claude-plugin;
      name = "claude-plugin-flake-input";
    };
  };

  claudeFromStoreRoot = self.lib.mkClaudePlugin pkgs {
    src = claudeStoreRoot;
    include = [
      ".claude-plugin/plugin.json"
      "skills"
      "does-not-exist"
    ];
    excludeSkills = [ "beta" ];
  };

  claudeFromStoreSubdir = self.lib.mkClaudePlugin pkgs {
    src = claudeStoreSubdir;
    include = [
      ".claude-plugin/plugin.json"
      "skills"
    ];
  };

  claudeFromFlakeInput = self.lib.mkClaudePlugin pkgs {
    src = claudeFlakeInput;
    include = [
      ".claude-plugin/plugin.json"
      "skills"
    ];
  };

  antigravityFromStore = self.lib.mkAntigravityPlugin pkgs {
    src = "${fixturesStoreRoot}/antigravity-plugin";
    include = [
      "plugin.json"
      "skills"
    ];
  };

  codexFromStore = self.lib.mkCodexPlugin pkgs {
    src = "${fixturesStoreRoot}/codex-plugin";
    include = [
      "plugin.json"
      "skills"
    ];
  };

  # Real derivation source to prove build-time dependency edges and string context
  # are preserved (and IFD is never required).
  drvSrc = pkgs.runCommand "synthetic-plugin-drv-src" { } ''
    mkdir -p "$out/bin" "$out/nested"
    printf 'export default {};\n' > "$out/index.js"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$out/bin/run-hook"
    chmod +x "$out/bin/run-hook"
    printf 'helper\n' > "$out/bin/helper.txt"
    printf 'ignored\n' > "$out/extra-ignored.txt"
    printf 'nested-ignored\n' > "$out/nested/sub.txt"
  '';

  opencodeFromDrv = self.lib.mkOpenCodePlugin pkgs {
    src = drvSrc;
    name = "drv-opencode-plugin";
    version = "0.1.0";
    entry = "index.js";
    include = [
      "index.js"
      "bin"
      "does-not-exist"
    ];
  };

  # Overlapping and duplicate include entries on a real derivation source.
  filteredDrv = internal.filterSource {
    inherit pkgs;
    caller = "testFilterSource";
    src = drvSrc;
    include = [
      "bin/run-hook"
      "bin/"
      "./bin"
      "does-not-exist"
    ];
  };

  invalidRelativeSrc = builtins.tryEval (
    internal.filterSource {
      inherit pkgs;
      caller = "testFilterSource";
      src = "relative/non-store-path";
      include = [ "plugin.json" ];
    }
  );

  invalidTraversalInclude = builtins.tryEval (
    internal.filterSource {
      inherit pkgs;
      caller = "testFilterSource";
      src = drvSrc;
      include = [ "../escape" ];
    }
  );

  invalidAbsoluteInclude = builtins.tryEval (
    internal.filterSource {
      inherit pkgs;
      caller = "testFilterSource";
      src = drvSrc;
      include = [ "/etc/passwd" ];
    }
  );
in
assert lib.assertMsg (builtins.hasContext claudeStoreRoot)
  "claudeStoreRoot must have string context";
assert lib.assertMsg (builtins.hasContext claudeStoreSubdir)
  "claudeStoreSubdir must have string context";
assert lib.assertMsg (builtins.hasContext "${
  filteredDrv
}") "filteredDrv must preserve string context";
assert lib.assertMsg (builtins.hasContext "${
  opencodeFromDrv
}") "opencodeFromDrv must preserve string context";
assert lib.assertMsg (!invalidRelativeSrc.success) "non-store string src must be rejected";
assert lib.assertMsg (
  !invalidTraversalInclude.success
) "path traversal in include must be rejected";
assert lib.assertMsg (!invalidAbsoluteInclude.success) "absolute path in include must be rejected";
pkgs.runCommand "check-filter-source-store-path"
  {
    HELPERS = helpers;
    CLAUDE_STORE_ROOT = claudeFromStoreRoot;
    CLAUDE_STORE_SUBDIR = claudeFromStoreSubdir;
    CLAUDE_FLAKE_INPUT = claudeFromFlakeInput;
    ANTIGRAVITY_STORE = antigravityFromStore;
    CODEX_STORE = codexFromStore;
    OPENCODE_DRV = opencodeFromDrv;
    FILTERED_DRV = filteredDrv;
  }
  ''
    bash ${./filter-source-store-path.sh}
    touch "$out"
  ''
