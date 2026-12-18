# Builders for OpenAI Codex CLI plugins and local marketplaces.
# Each takes `pkgs` first so it works for any system.
{ lib }:
let
  internal = import ./internal.nix { inherit lib; };
in
{
  # A Codex plugin directory (holding plugin.json at the root, or .codex-plugin/plugin.json
  # as fallback, plus optional .mcp.json, skills/, scripts/) copied into the store.
  mkCodexPlugin =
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
        rootManifest = if builtins.isPath src then src + "/plugin.json" else "${src}/plugin.json";
        nestedManifest =
          if builtins.isPath src then
            src + "/.codex-plugin/plugin.json"
          else
            "${src}/.codex-plugin/plugin.json";
        manifestRelPath =
          if builtins.pathExists rootManifest then
            "plugin.json"
          else if builtins.pathExists nestedManifest then
            ".codex-plugin/plugin.json"
          else
            throw "mkCodexPlugin: neither plugin.json nor .codex-plugin/plugin.json exists in ${toString src}";
        manifest = internal.readJsonManifest {
          caller = "mkCodexPlugin";
          inherit src;
          relPath = manifestRelPath;
        };
        copied = internal.filterSource {
          caller = "mkCodexPlugin";
          inherit pkgs src include;
        };
      in
      pkgs.runCommand "codex-plugin-${manifest.name}-${manifest.version}"
        {
          nativeBuildInputs = [ pkgs.jq ];
          inherit postPatch;
          passthru = {
            codexPluginName = manifest.name;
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
              caller = "mkCodexPlugin";
              pluginName = manifest.name;
            }
          )}
          runHook postPatch
          jq empty ${lib.escapeShellArg manifestRelPath}
          if [ -e .mcp.json ]; then
            jq empty .mcp.json
          fi
        ''
    );

  # A local Codex marketplace holding $out/marketplace.json and symlink-free plugin copies
  # under $out/plugins/<name>, referenced via source.source = "local" and relative paths.
  mkCodexMarketplace =
    pkgs:
    {
      name,
      owner,
      plugins,
      pathPrefix ? "./plugins",
    }:
    let
      entries = map (p: {
        name = p.codexPluginName;
        source = {
          source = "local";
          path = "${pathPrefix}/${p.codexPluginName}";
        };
        version = p.version or "0";
      }) plugins;
      manifest = pkgs.writeText "marketplace.json" (
        builtins.toJSON {
          inherit name;
          owner.name = owner;
          plugins = entries;
        }
      );
    in
    assert internal.assertNoDuplicateNames {
      caller = "mkCodexMarketplace";
      names = map (p: p.codexPluginName) plugins;
    };
    pkgs.runCommand "codex-plugin-marketplace-${name}" { } ''
      mkdir -p $out/plugins
      cp ${manifest} $out/marketplace.json
      ${lib.concatMapStrings (p: ''
        cp -RL ${p} $out/plugins/${lib.escapeShellArg p.codexPluginName}
      '') plugins}
      ${internal.assertNoSymlinksShell "mkCodexMarketplace"}
    '';
}
