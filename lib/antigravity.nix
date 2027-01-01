# Builders for native Antigravity plugins and flat one-level plugin directories.
# Each takes `pkgs` first so it works for any system.
{
  lib,
  harnessSpecs,
}:
let
  internal = import ./internal.nix { inherit lib; };
  spec = harnessSpecs.antigravity;
  claudeHooksPath = harnessSpecs.claude.hooksManifestPath;
in
{
  # A native Antigravity plugin directory (holding .antigravity-plugin/plugin.json with
  # precedence over root plugin.json, plus optional MCP, hooks, component, auth, and asset
  # files) copied into the store.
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
        resolvePath = relPath: if builtins.isPath src then src + "/${relPath}" else "${src}/${relPath}";
        matchedManifestRelPath = lib.findFirst (
          relPath: builtins.pathExists (resolvePath relPath)
        ) null spec.manifestCandidates;
        manifestRelPath =
          if matchedManifestRelPath != null then
            matchedManifestRelPath
          else
            throw "mkAntigravityPlugin: neither ${lib.concatStringsSep " nor " spec.manifestCandidates} exists in ${toString src}";
        manifest = internal.readJsonManifest {
          caller = "mkAntigravityPlugin";
          inherit src;
          relPath = manifestRelPath;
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
          ${internal.excludeSkillsShellFor spec.skillsDir excludeSkills}
          ${lib.optionalString hookModeHelper (
            internal.hookModeHelperShell {
              inherit pkgs;
              caller = "mkAntigravityPlugin";
              pluginName = manifest.name;
            }
          )}
          runHook postPatch
          if [ -e ${lib.escapeShellArg claudeHooksPath} ] && [ ! -e ${lib.escapeShellArg spec.hooksManifestPath} ]; then
            echo "mkAntigravityPlugin: ${manifest.name} has ${claudeHooksPath} without root ${spec.hooksManifestPath}; Antigravity loads ${spec.hooksManifestPath} from the plugin root" >&2
            exit 1
          fi
          jq empty ${lib.escapeShellArg manifestRelPath}
          for manifest_file in ${lib.escapeShellArgs spec.optionalJsonManifests}; do
            if [ -e "$manifest_file" ]; then
              jq empty "$manifest_file"
            fi
          done
          if [ -e ${lib.escapeShellArg spec.hooksManifestPath} ]; then
            if ! jq -e 'type == "object"' ${lib.escapeShellArg spec.hooksManifestPath} >/dev/null; then
              printf '%s\n' ${lib.escapeShellArg "mkAntigravityPlugin: ${manifest.name} ${spec.hooksManifestPath} must be a JSON object mapping named hook groups to event specs"} >&2
              exit 1
            fi
            if jq -e 'has("hooks")' ${lib.escapeShellArg spec.hooksManifestPath} >/dev/null; then
              printf '%s\n' ${lib.escapeShellArg ''mkAntigravityPlugin: ${manifest.name} ${spec.hooksManifestPath} uses a Claude-style top-level "hooks" wrapper; name each hook group at the top level instead (e.g. {"my-hook": {"PreToolUse": [...]}})''} >&2
              exit 1
            fi
            if ! jq -e 'all(.[]; type == "object")' ${lib.escapeShellArg spec.hooksManifestPath} >/dev/null; then
              printf '%s\n' ${lib.escapeShellArg "mkAntigravityPlugin: ${manifest.name} ${spec.hooksManifestPath} top-level entries must be hook group objects"} >&2
              exit 1
            fi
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
