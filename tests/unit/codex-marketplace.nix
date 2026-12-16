# Verifies lib.mkCodexMarketplace: marketplace.json schema, relative ./plugins/<name>
# resolution, symlink-free output, and duplicate-name rejection.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  pluginA = self.lib.mkCodexPlugin pkgs {
    src = ../fixtures/codex-plugin;
    postPatch = ''
      ln -s skills/alpha/SKILL.md alpha-link.md
    '';
  };
  pluginB = self.lib.mkCodexPlugin pkgs {
    src = ../fixtures/codex-plugin-nested;
  };
  market = self.lib.mkCodexMarketplace pkgs {
    name = "codex-market";
    owner = "codex-owner";
    plugins = [
      pluginA
      pluginB
    ];
  };
  dupEval = builtins.tryEval (
    builtins.deepSeq (self.lib.mkCodexMarketplace pkgs {
      name = "dup-codex";
      owner = "codex-owner";
      plugins = [
        pluginA
        pluginA
      ];
    }) true
  );
in
assert lib.assertMsg (!dupEval.success) "mkCodexMarketplace should reject duplicate plugin names";
pkgs.runCommand "check-codex-marketplace" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  assert_exists ${market}/marketplace.json "marketplace.json exists"
  assert_json ${market}/marketplace.json \
    '.name == "codex-market" and .owner.name == "codex-owner" and ([.plugins[].name] == ["agent-plugins-nix-codex-fixture", "agent-plugins-nix-codex-fixture-nested"]) and (.plugins[0].source == {source: "local", path: "./plugins/agent-plugins-nix-codex-fixture"}) and (.plugins[1].source == {source: "local", path: "./plugins/agent-plugins-nix-codex-fixture-nested"})' \
    "codex marketplace.json schema"

  for rel in $(jq -r '.plugins[].source.path' ${market}/marketplace.json); do
    assert_exists "${market}/$rel" "relative plugin path $rel resolves"
  done
  assert_exists ${market}/plugins/agent-plugins-nix-codex-fixture/alpha-link.md "symlink dereferenced"
  assert_no_symlinks ${market} "codex marketplace has no symlinks"

  touch $out
''
