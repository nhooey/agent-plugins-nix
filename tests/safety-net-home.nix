# Verifies lib.mkSafetyNetHome: rule.json and rulebook.json output as real files,
# accepting both a plain list of rulebooks and an attrset with transparentWrappers.
{
  self,
  pkgs,
  helpers,
}:
let
  rulebookA = {
    name = "no-force-push";
    rules = [
      {
        command = "git";
        args = [
          "push"
          "--force"
        ];
      }
    ];
  };
  rulebookB = {
    name = "no-rm-rf";
    rules = [
      {
        command = "rm";
        args = [ "-rf" ];
      }
    ];
  };
  fromList = self.lib.mkSafetyNetHome pkgs [ rulebookA ];
  fromAttrs = self.lib.mkSafetyNetHome pkgs {
    rulebooks = [
      rulebookA
      rulebookB
    ];
    transparentWrappers = [ "nix" ];
  };
in
pkgs.runCommand "check-safety-net-home" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  assert_no_symlinks ${fromList} "fromList has no symlinks"
  assert_json ${fromList}/rules/rule.json \
    '.version == 1 and .rules == ["no-force-push"] and (has("transparent_wrappers") | not)' \
    "fromList rule.json omits transparent_wrappers when empty"
  assert_json ${fromList}/rules/no-force-push/rulebook.json \
    '.name == "no-force-push"' \
    "fromList rulebook.json"

  assert_no_symlinks ${fromAttrs} "fromAttrs has no symlinks"
  assert_json ${fromAttrs}/rules/rule.json \
    '.version == 1 and .rules == ["no-force-push", "no-rm-rf"] and .transparent_wrappers == ["nix"]' \
    "fromAttrs rule.json includes transparent_wrappers"
  assert_json ${fromAttrs}/rules/no-rm-rf/rulebook.json \
    '.name == "no-rm-rf"' \
    "fromAttrs second rulebook.json"

  touch $out
''
