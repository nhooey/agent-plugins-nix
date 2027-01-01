# Builder for pre-bundled OpenCode JS/TS plugins (single-file or directory).
# Takes `pkgs` first so it works for any system. Does not inject lib/hook-mode.sh.
{
  lib,
  harnessSpecs,
}:
let
  internal = import ./internal.nix { inherit lib; };
  spec = harnessSpecs.opencode;
in
{
  mkOpenCodePlugin =
    pkgs:
    lib.makeOverridable (
      {
        src,
        name ? null,
        version ? null,
        entry ? null,
        include ? null,
        postPatch ? "",
      }:
      let
        fileName = if lib.isDerivation src && src ? name then src.name else baseNameOf (toString src);
        matchedExt = lib.findFirst (ext: lib.hasSuffix ".${ext}" fileName) null spec.singleFileExtensions;
        isSingleFile = matchedExt != null;
      in
      if isSingleFile then
        let
          ext = matchedExt;
          pluginName = if name != null then name else lib.removeSuffix ".${ext}" fileName;
          pluginVersion = if version != null then version else "0.0.0";
          targetFile = "${pluginName}.${ext}";
        in
        pkgs.runCommand "opencode-plugin-${pluginName}-${pluginVersion}"
          {
            inherit postPatch;
            passthru = {
              openCodePluginName = pluginName;
              openCodePluginKind = "file";
              openCodePluginFile = targetFile;
              version = pluginVersion;
            };
          }
          ''
            mkdir -p $out
            cp ${src} $out/${lib.escapeShellArg targetFile}
            chmod u+w $out/${lib.escapeShellArg targetFile}
            cd $out
            runHook postPatch
            if [ ! -f ${lib.escapeShellArg targetFile} ]; then
              echo "mkOpenCodePlugin: expected single-file entry '${targetFile}' not found in $out" >&2
              exit 1
            fi
          ''
      else
        let
          pkgJsonPath = if builtins.isPath src then src + "/package.json" else "${src}/package.json";
          hasPkgJson = builtins.pathExists pkgJsonPath;
          pkgJson = if hasPkgJson then lib.importJSON pkgJsonPath else { };
          pluginName =
            if name != null then
              name
            else if pkgJson ? name && builtins.isString pkgJson.name && pkgJson.name != "" then
              pkgJson.name
            else
              throw "mkOpenCodePlugin: package.json is missing 'name' and no explicit 'name' argument was provided";
          pluginVersion =
            if version != null then
              version
            else if pkgJson ? version && builtins.isString pkgJson.version && pkgJson.version != "" then
              pkgJson.version
            else
              "0.0.0";
          resolvedEntry =
            if entry != null then
              entry
            else if pkgJson ? main && builtins.isString pkgJson.main && pkgJson.main != "" then
              pkgJson.main
            else
              spec.defaultEntry;
          copied = internal.filterSource {
            caller = "mkOpenCodePlugin";
            inherit pkgs src include;
          };
        in
        pkgs.runCommand "opencode-plugin-${pluginName}-${pluginVersion}"
          {
            inherit postPatch;
            passthru = {
              openCodePluginName = pluginName;
              openCodePluginKind = "directory";
              openCodePluginEntry = resolvedEntry;
              version = pluginVersion;
            };
          }
          ''
            cp -r ${copied} $out
            chmod -R u+w $out
            cd $out
            runHook postPatch
            if [ ! -f ${lib.escapeShellArg resolvedEntry} ]; then
              echo "mkOpenCodePlugin: declared entry point '${resolvedEntry}' not found in $out" >&2
              exit 1
            fi
          ''
    );
}
