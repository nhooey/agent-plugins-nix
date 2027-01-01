# Shared internal primitives for all runtime plugin builders.
{ lib }:
rec {
  # True when `src` refers to a Nix store path, derivation, or flake input (`outPath`).
  isStoreSource =
    src:
    lib.isDerivation src
    || (builtins.isAttrs src && src ? outPath)
    || (builtins.isString src && lib.hasPrefix "${builtins.storeDir}/" src);

  # Normalize and validate a relative path entry for `include`.
  normalizeIncludePath =
    caller: p:
    let
      trimmed = lib.removeSuffix "/" (lib.removePrefix "./" p);
      segments = lib.splitString "/" trimmed;
    in
    if !builtins.isString p || p == "" then
      throw "${caller}: `include` entries must be non-empty relative path strings"
    else if lib.hasPrefix "/" p || builtins.elem ".." segments then
      throw "${caller}: `include` path '${p}' must stay relative to `src`"
    else if trimmed == "" then
      "."
    else
      trimmed;

  # Filter `src` when `include` is provided; null returns `src` unchanged.
  # For Nix paths, uses lib.fileset.toSource so excluded files never enter the store.
  # For store paths, derivations, and flake inputs (`outPath`), copies selected subpaths
  # in a derivation so Nix string context and build dependencies stay intact.
  # A path in `include` that does not exist under `src` is skipped.
  filterSource =
    {
      caller,
      src,
      include,
      pkgs ? null,
    }:
    if include == null then
      src
    else
      let
        normalizedInclude = lib.unique (map (normalizeIncludePath caller) include);
      in
      builtins.deepSeq normalizedInclude (
        if builtins.isPath src then
          lib.fileset.toSource {
            root = src;
            fileset = lib.fileset.unions (
              lib.filter builtins.pathExists (map (p: src + "/${p}") normalizedInclude)
            );
          }
        else if isStoreSource src then
          if pkgs == null then
            throw "${caller}: filtering a store-path `src` with `include` requires `pkgs`"
          else
            pkgs.runCommand "${caller}-filtered-src"
              {
                srcPath = "${src}";
              }
              ''
                bash ${./filter-source.sh} "$srcPath" "$out" ${lib.escapeShellArgs normalizedInclude}
              ''
        else
          throw "${caller}: `include` needs `src` as a path, store path, derivation, or flake input, not ${builtins.typeOf src}"
      );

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

  # Shell snippet removing each named skill directory under `skillsDir`, failing if any is absent.
  excludeSkillsShellFor =
    skillsDir: excludeSkills:
    lib.concatMapStrings (name: ''
      if [ ! -e ${lib.escapeShellArg "${skillsDir}/${name}"} ]; then
        echo "excludeSkills: skill '${name}' not found under ${skillsDir}/" >&2
        exit 1
      fi
      rm -r ${lib.escapeShellArg "${skillsDir}/${name}"}
    '') excludeSkills;

  excludeSkillsShell = excludeSkillsShellFor "skills";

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
