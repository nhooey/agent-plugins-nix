# Verifies lib.mkAntigravityPluginDir: flat one-level layout, symlink-free output,
# and duplicate-name rejection.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  pluginA = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin;
    postPatch = ''
      ln -s rules/AGENTS.md agents-link.md
    '';
  };
  pluginB = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin-b;
  };
  dir = self.lib.mkAntigravityPluginDir pkgs {
    plugins = [
      pluginA
      pluginB
    ];
  };
  dupEval = builtins.tryEval (
    builtins.deepSeq (self.lib.mkAntigravityPluginDir pkgs {
      plugins = [
        pluginA
        pluginA
      ];
    }) true
  );
in
assert lib.assertMsg (
  !dupEval.success
) "mkAntigravityPluginDir should reject duplicate plugin names";
pkgs.runCommand "check-antigravity-plugin-dir" { } ''
  source ${helpers}

  assert_exists ${dir}/agent-plugins-nix-antigravity-fixture/plugin.json "pluginA at top level"
  assert_exists ${dir}/agent-plugins-nix-antigravity-fixture/agents-link.md "symlink dereferenced"
  assert_exists ${dir}/agent-plugins-nix-antigravity-fixture-b/plugin.json "pluginB at top level"
  assert_no_symlinks ${dir} "antigravity plugin dir has no symlinks"

  touch $out
''
