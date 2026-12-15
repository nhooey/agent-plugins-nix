# Verifies lib.mkOpenCodePlugin: single-file .js and .ts plugins, directory plugins with
# package.json, postPatch asset injection, no lib/hook-mode.sh injection, and build failure
# when the declared entry point is missing.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  singleJs = self.lib.mkOpenCodePlugin pkgs {
    src = ../fixtures/opencode-single.js;
    version = "0.5.0";
  };
  singleTs = self.lib.mkOpenCodePlugin pkgs {
    src = ../fixtures/opencode-single.ts;
    name = "renamed-ts-plugin";
    version = "0.6.0";
  };
  dirPlugin = self.lib.mkOpenCodePlugin pkgs {
    src = ../fixtures/opencode-dir;
    include = [
      "package.json"
      "index.js"
    ];
  };
  dirBundled = self.lib.mkOpenCodePlugin pkgs {
    src = ../fixtures/opencode-dir;
    entry = "dist/bundle.js";
    postPatch = ''
      mkdir -p dist
      echo 'export default () => ({});' > dist/bundle.js
    '';
  };
  missingEntry = self.lib.mkOpenCodePlugin pkgs {
    src = ../fixtures/opencode-dir;
    entry = "dist/missing.js";
  };
in
assert lib.assertMsg (singleJs.openCodePluginName == "opencode-single") "singleJs name";
assert lib.assertMsg (singleJs.openCodePluginKind == "file") "singleJs kind";
assert lib.assertMsg (singleJs.version == "0.5.0") "singleJs version";
assert lib.assertMsg (singleTs.openCodePluginName == "renamed-ts-plugin") "singleTs name";
assert lib.assertMsg (singleTs.openCodePluginKind == "file") "singleTs kind";
assert lib.assertMsg (
  dirPlugin.openCodePluginName == "agent-plugins-nix-opencode-dir-fixture"
) "dirPlugin name";
assert lib.assertMsg (dirPlugin.openCodePluginKind == "directory") "dirPlugin kind";
assert lib.assertMsg (dirPlugin.version == "1.4.0") "dirPlugin version";
pkgs.runCommand "check-mk-opencode-plugin" { } ''
  source ${helpers}

  assert_exists ${singleJs}/opencode-single.js "singleJs output file"
  assert_missing ${singleJs}/lib/hook-mode.sh "no hook-mode.sh in singleJs"

  assert_exists ${singleTs}/renamed-ts-plugin.ts "singleTs renamed output file"
  assert_missing ${singleTs}/lib/hook-mode.sh "no hook-mode.sh in singleTs"

  assert_exists ${dirPlugin}/package.json "dirPlugin package.json"
  assert_exists ${dirPlugin}/index.js "dirPlugin index.js"
  assert_missing ${dirPlugin}/extra-ignored.txt "dirPlugin include filter applied"
  assert_missing ${dirPlugin}/lib/hook-mode.sh "no hook-mode.sh in dirPlugin"

  assert_exists ${dirBundled}/dist/bundle.js "postPatch injected dist/bundle.js"

  set +e
  (
    export out="$TMPDIR/bad-opencode"
    export postPatch=""
    set -e
    eval ${lib.escapeShellArg missingEntry.buildCommand}
  ) >"$TMPDIR/missing-entry.log" 2>&1
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    fail "expected missing entry point build to fail"
  fi
  grep -q "dist/missing.js" "$TMPDIR/missing-entry.log" || fail "missing entry error message absent: $(cat "$TMPDIR/missing-entry.log")"

  touch $out
''
