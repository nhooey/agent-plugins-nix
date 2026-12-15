# Verifies that mkClaudePlugin fails the build when excludeSkills names an absent skill.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  badPlugin = self.lib.mkClaudePlugin pkgs {
    src = ../fixtures/claude-plugin;
    excludeSkills = [ "does-not-exist" ];
  };
in
pkgs.runCommand "check-exclude-skills-unknown-name" { } ''
  source ${helpers}

  set +e
  (
    export out="$TMPDIR/bad-claude-plugin"
    export postPatch=""
    set -e
    eval ${lib.escapeShellArg badPlugin.buildCommand}
  ) >"$TMPDIR/build.log" 2>&1
  rc=$?
  set -e

  if [ "$rc" -eq 0 ]; then
    fail "expected mkClaudePlugin with unknown excludeSkills to fail, but it succeeded"
  fi
  grep -q "does-not-exist" "$TMPDIR/build.log" || fail "error log did not mention missing skill: $(cat "$TMPDIR/build.log")"

  touch $out
''
