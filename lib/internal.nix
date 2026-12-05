# Shared internal primitives for all runtime plugin builders.
{ lib }:
rec {
  # Filter `src` with lib.fileset when `include` is provided; null copies all of `src`.
  # A path in `include` that does not exist under `src` is skipped.
  filterSource =
    {
      caller,
      src,
      include,
    }:
    if include == null then
      src
    else if !builtins.isPath src then
      throw "${caller}: `include` needs `src` as a path, such as ./., not ${builtins.typeOf src}"
    else
      lib.fileset.toSource {
        root = src;
        fileset = lib.fileset.unions (lib.filter builtins.pathExists (map (p: src + "/${p}") include));
      };

  # Read a JSON manifest in place when `src` is a Nix path (avoiding copying the whole
  # source tree into the store) or from "${src}/${relPath}" otherwise, validating required keys.
  readJsonManifest =
    {
      caller,
      src,
      relPath,
      requiredKeys ? [
        "name"
        "version"
      ],
    }:
    let
      manifestPath = if builtins.isPath src then src + "/${relPath}" else "${src}/${relPath}";
      manifest =
        if builtins.pathExists manifestPath then
          lib.importJSON manifestPath
        else
          throw "${caller}: missing manifest ${relPath} in ${toString src}";
      missingKeys = lib.filter (
        k: !(manifest ? ${k}) || !(builtins.isString manifest.${k}) || manifest.${k} == ""
      ) requiredKeys;
    in
    if missingKeys != [ ] then
      throw "${caller}: ${relPath} is missing required non-empty string key(s): ${lib.concatStringsSep ", " missingKeys}"
    else
      manifest;

  # Shell snippet removing each named skill directory under skills/, failing if any is absent.
  excludeSkillsShell =
    excludeSkills:
    lib.concatMapStrings (name: ''
      if [ ! -e ${lib.escapeShellArg "skills/${name}"} ]; then
        echo "excludeSkills: skill '${name}' not found under skills/" >&2
        exit 1
      fi
      rm -r ${lib.escapeShellArg "skills/${name}"}
    '') excludeSkills;

  # Shell snippet injecting lib/hook-mode.sh with @jq@ substituted to the pinned store path.
  hookModeHelperShell =
    {
      pkgs,
      caller,
      pluginName,
    }:
    ''
      if test -e lib/hook-mode.sh; then
        echo "${pluginName} already has lib/hook-mode.sh, where ${caller} puts its helper" >&2
        exit 1
      fi
      mkdir -p lib
      substitute ${./hook-mode.sh} lib/hook-mode.sh --subst-var-by jq ${pkgs.jq}/bin/jq
    '';

  # Shell snippet failing the build if any symlink remains under $out.
  assertNoSymlinksShell = caller: ''
    if links=$(find $out -type l) && [ -n "$links" ]; then
      echo "${caller}: symlinks left in output:" >&2
      echo "$links" >&2
      exit 1
    fi
  '';

  # Return unique names that appear more than once in `names`.
  findDuplicateNames = names: lib.unique (lib.filter (n: lib.count (m: m == n) names > 1) names);

  # Throw an evaluation error if `names` contains duplicates.
  assertNoDuplicateNames =
    {
      caller,
      names,
    }:
    let
      dups = findDuplicateNames names;
    in
    if dups != [ ] then
      throw "${caller}: duplicate plugin name(s): ${lib.concatStringsSep ", " dups}"
    else
      true;
}
