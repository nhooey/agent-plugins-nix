# Builders for Claude Code plugins, marketplaces, and CC Safety Net homes.
# Each takes `pkgs` first so it works for any system.
{
  lib,
  harnessSpecs,
}:
let
  internal = import ./internal.nix { inherit lib; };
  spec = harnessSpecs.claude;
in
{
  # A plugin directory (holding `.claude-plugin/plugin.json`) copied into the store, with
  # optional patches, and the hook-mode helper added as lib/hook-mode.sh (see ./hook-mode.sh).
  # The name and version come from the plugin's own manifest. The result is overridable, so a
  # consumer can drop skills it doesn't want from a plugin it loads whole:
  #   packages.superpowers.override { excludeSkills = [ "diagnosing-superpowers" ]; }
  mkClaudePlugin =
    pkgs:
    lib.makeOverridable (
      {
        src,
        # Names of directories under skills/ to leave out. A name the plugin doesn't have is an
        # error, so a rename upstream can't silently bring a skill back.
        excludeSkills ? [ ],
        # Paths relative to `src` to copy, leaving the rest of a repository out; null copies
        # all of `src`. A path that doesn't exist is skipped. Accepts Nix paths, store-path
        # strings, derivations, and flake inputs.
        include ? null,
        # Shell run in the copy, e.g. to point a hook at a store path.
        postPatch ? "",
      }:
      let
        manifest = internal.readJsonManifest {
          caller = "mkClaudePlugin";
          inherit src;
          relPath = spec.manifestPath;
        };
        copied = internal.filterSource {
          caller = "mkClaudePlugin";
          inherit pkgs src include;
        };
      in
      pkgs.runCommand "claude-plugin-${manifest.name}-${manifest.version}"
        {
          inherit postPatch;
          passthru = {
            claudePluginName = manifest.name;
            inherit (manifest) version;
          };
        }
        ''
          cp -r ${copied} $out
          chmod -R u+w $out
          cd $out
          ${internal.excludeSkillsShellFor spec.skillsDir excludeSkills}
          ${internal.hookModeHelperShell {
            inherit pkgs;
            caller = "mkClaudePlugin";
            pluginName = manifest.name;
          }}
          runHook postPatch
        ''
    );

  # A local plugin marketplace listing `plugins` (from mkClaudePlugin, or any derivation with
  # passthru.claudePluginName) by relative path. Claude Code reads plugins straight from it,
  # so pointing managed settings at its store path installs exactly these builds. Each plugin
  # is a real copy, not a symlink: Claude Code refuses a mod module (hooks.json `modules`)
  # whose real path is outside the marketplace directory.
  mkMarketplace =
    pkgs:
    {
      name,
      owner,
      plugins,
    }:
    let
      entries = map (p: {
        name = p.claudePluginName;
        source = "./${p.claudePluginName}";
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
      caller = "mkMarketplace";
      names = map (p: p.claudePluginName) plugins;
    };
    pkgs.runCommand "claude-plugin-marketplace-${name}" { } ''
      mkdir -p $out/${lib.escapeShellArg spec.manifestDir}
      cp ${manifest} $out/${lib.escapeShellArg spec.marketplaceManifestPath}
      ${lib.concatMapStrings (p: ''
        cp -RL ${p} $out/${lib.escapeShellArg p.claudePluginName}
      '') plugins}
      ${internal.assertNoSymlinksShell "mkMarketplace"}
    '';

  # A CC Safety Net home folder (what CC_SAFETY_NET_HOME points at) holding rules/rule.json and
  # one rules/<name>/rulebook.json per rulebook, as real files: Safety Net refuses symlinked
  # config files. The second argument is either the list of rulebooks (rulebook.json contents
  # as attribute sets) or `{ rulebooks; transparentWrappers ? [ ]; }`, where each transparent
  # wrapper, such as "nix", is a command whose protected child commands the rulebooks' rules
  # also apply to (rule.json's `transparent_wrappers`).
  mkSafetyNetHome =
    pkgs: arg:
    let
      inherit
        (
          {
            transparentWrappers = [ ];
          }
          // (if builtins.isList arg then { rulebooks = arg; } else arg)
        )
        rulebooks
        transparentWrappers
        ;
      ruleConfig = pkgs.writeText "rule.json" (
        builtins.toJSON (
          {
            version = 1;
            rules = map (r: r.name) rulebooks;
          }
          // lib.optionalAttrs (transparentWrappers != [ ]) {
            transparent_wrappers = transparentWrappers;
          }
        )
      );
    in
    pkgs.runCommand "cc-safety-net-home" { } ''
      mkdir -p $out/rules
      cp ${ruleConfig} $out/rules/rule.json
      ${lib.concatMapStrings (r: ''
        mkdir -p $out/rules/${lib.escapeShellArg r.name}
        cp ${pkgs.writeText "rulebook.json" (builtins.toJSON r)} $out/rules/${lib.escapeShellArg r.name}/rulebook.json
      '') rulebooks}
    '';
}
