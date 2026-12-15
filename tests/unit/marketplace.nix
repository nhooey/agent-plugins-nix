# Verifies lib.mkMarketplace: generated marketplace.json, symlink-free plugin copies,
# and duplicate-name rejection.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  pluginA = self.lib.mkClaudePlugin pkgs {
    src = ../fixtures/claude-plugin;
    postPatch = ''
      ln -s skills/alpha/SKILL.md alpha-link.md
    '';
  };
  pluginB = self.lib.mkClaudePlugin pkgs {
    src = ../fixtures/claude-plugin-b;
  };
  market = self.lib.mkMarketplace pkgs {
    name = "test-market";
    owner = "test-owner";
    plugins = [
      pluginA
      pluginB
    ];
  };
  dupEval = builtins.tryEval (
    builtins.deepSeq (self.lib.mkMarketplace pkgs {
      name = "dup-market";
      owner = "test-owner";
      plugins = [
        pluginA
        pluginA
      ];
    }) true
  );
in
assert lib.assertMsg (!dupEval.success) "mkMarketplace should reject duplicate plugin names";
pkgs.runCommand "check-marketplace" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  assert_exists ${market}/.claude-plugin/marketplace.json "marketplace.json exists"
  assert_json ${market}/.claude-plugin/marketplace.json \
    '.name == "test-market" and .owner.name == "test-owner" and ([.plugins[].name] == ["agent-plugins-nix-fixture", "agent-plugins-nix-fixture-b"]) and (.plugins[0].source == "./agent-plugins-nix-fixture") and (.plugins[0].version == "1.2.3")' \
    "marketplace.json metadata and plugin entries"
  assert_exists ${market}/agent-plugins-nix-fixture/.claude-plugin/plugin.json "pluginA copied"
  assert_exists ${market}/agent-plugins-nix-fixture/alpha-link.md "symlink dereferenced into real file"
  assert_exists ${market}/agent-plugins-nix-fixture-b/.claude-plugin/plugin.json "pluginB copied"
  assert_no_symlinks ${market} "marketplace contains no symlinks"

  touch $out
''
