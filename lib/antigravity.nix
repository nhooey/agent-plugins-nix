# Builders for native Antigravity plugins and flat one-level plugin directories.
# Each takes `pkgs` first so it works for any system.
{ lib }:
let
  internal = import ./internal.nix { inherit lib; };
in
{
  # A native Antigravity plugin directory (holding plugin.json at the root, plus optional
  # mcp_config.json, root hooks.json, rules/, skills/, scripts/) copied into the store.
  mkAntigravityPlugin =
    pkgs:
    lib.makeOverridable (
      {
        src,
        excludeSkills ? [ ],
        include ? null,
        hookModeHelper ? false,
        postPatch ? "",
      }:
      let
        manifest = internal.readJsonManifest {
          caller = "mkAntigravityPlugin";
          inherit src;
          relPath = "plugin.json";
        };
        copied = internal.filterSource {
          caller = "mkAntigravityPlugin";
          inherit pkgs src include;
        };
      in
      pkgs.runCommand "antigravity-plugin-${manifest.name}-${manifest.version}"
        {
          nativeBuildInputs = [ pkgs.jq ];
          inherit postPatch;
          passthru = {
            antigravityPluginName = manifest.name;
            inherit (manifest) version;
          };
        }
        ''
          cp -r ${copied} $out
          chmod -R u+w $out
          cd $out
          ${internal.excludeSkillsShell excludeSkills}
          ${lib.optionalString hookModeHelper (
            internal.hookModeHelperShell {
              inherit pkgs;
              caller = "mkAntigravityPlugin";
              pluginName = manifest.name;
            }
          )}
          runHook postPatch
          if [ -e hooks/hooks.json ] && [ ! -e hooks.json ]; then
            echo "mkAntigravityPlugin: ${manifest.name} has hooks/hooks.json without root hooks.json; Antigravity loads hooks.json from the plugin root" >&2
            exit 1
          fi
          jq empty plugin.json
          if [ -e mcp_config.json ]; then
            jq empty mcp_config.json
          fi
          if [ -e hooks.json ]; then
            jq empty hooks.json
          fi
        ''
    );

  # A flat one-level store directory holding each Antigravity plugin at $out/<name> as a real
  # symlink-free copy, scanned by Antigravity via ~/.gemini/config/plugins.json entries.
  mkAntigravityPluginDir =
    pkgs:
    {
      name ? "antigravity-plugins",
      plugins,
    }:
    assert internal.assertNoDuplicateNames {
      caller = "mkAntigravityPluginDir";
      names = map (p: p.antigravityPluginName) plugins;
    };
    pkgs.runCommand name { } ''
      mkdir -p $out
      ${lib.concatMapStrings (p: ''
        cp -RL ${p} $out/${lib.escapeShellArg p.antigravityPluginName}
      '') plugins}
      ${internal.assertNoSymlinksShell "mkAntigravityPluginDir"}
    '';
}
