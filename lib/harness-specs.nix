# Pure Nix projection of harness runtime paths, plugin surface filenames, and
# canonical hook modes from `inputs.agent-harness-specs.lib.registry` (loaded
# via `builtins.fromJSON` with zero IFD).
{
  lib,
  registry,
}:
let
  rootEnvOverrides = registry.canonical.discovery.root_env_overrides;

  # Build `$ENV_VAR/` -> `<replaces>/` rewrite pairs from the canonical
  # `root_env_overrides` table plus XDG and platform root placeholders.
  placeholderPrefixes =
    lib.mapAttrsToList (varName: spec: {
      from = "\$${varName}/";
      to = "${spec.replaces}/";
    }) rootEnvOverrides
    ++ [
      {
        from = "$XDG_CONFIG_HOME/";
        to = "$HOME/.config/";
      }
      {
        from = "$MACOS_APP_SUPPORT/";
        to = "/Library/Application Support/";
      }
    ];

  # Two expansion passes normalize chained replacements such as
  # `$OPENCODE_CONFIG_DIR/` -> `$XDG_CONFIG_HOME/opencode/` -> `$HOME/.config/opencode/`.
  expandOnce =
    path:
    lib.foldl' (
      acc: pair: if lib.hasPrefix pair.from acc then pair.to + lib.removePrefix pair.from acc else acc
    ) path placeholderPrefixes;

  expandPlaceholders = path: expandOnce (expandOnce path);

  # Strip trailing directory placeholders (`/<plugin>/`) and trailing slashes.
  stripDirTrailing =
    path:
    let
      noSlash = lib.removeSuffix "/" path;
      segments = lib.splitString "/" noSlash;
      lastSeg = lib.last segments;
    in
    if lib.hasPrefix "<" lastSeg && lib.hasSuffix ">" lastSeg then
      lib.concatStringsSep "/" (lib.init segments)
    else
      noSlash;

  # Find the unique location in `artifact.plugins_registry` for a harness,
  # scope, and structured role.
  pluginRegistryLocation =
    {
      harness,
      scope,
      role,
      requirePrimary ? true,
    }:
    let
      locations = registry.harnesses.${harness}.discovery.artifacts."artifact.plugins_registry".locations;
      matches = builtins.filter (
        loc: loc.scope == scope && (loc.role or null) == role && (!requirePrimary || (loc.primary or false))
      ) locations;
    in
    if builtins.length matches == 1 then
      builtins.head matches
    else
      throw "harness-specs: expected exactly one artifact.plugins_registry location for ${harness} (${scope}, role=${role}), found ${toString (builtins.length matches)}";

  # Convert a personal `artifact.plugins_registry` location to a `$HOME`-relative path.
  personalRegistryRelPath =
    {
      harness,
      role,
      requirePrimary ? true,
    }:
    let
      loc = pluginRegistryLocation {
        inherit harness role requirePrimary;
        scope = "scope.personal";
      };
      expanded = expandPlaceholders (stripDirTrailing loc.path);
    in
    if lib.hasPrefix "$HOME/" expanded then
      lib.removePrefix "$HOME/" expanded
    else
      throw "harness-specs: expected personal registry path under `$HOME/` for ${harness} (role=${role}), got ${builtins.toJSON loc.path} (expanded: ${builtins.toJSON expanded})";

  # Read the non-empty list of paths declared for a plugin surface.
  surfacePaths =
    harness: surface:
    let
      paths = registry.harnesses.${harness}.plugins.surfaces.${surface}.paths or null;
    in
    if builtins.isList paths && paths != [ ] then
      paths
    else
      throw "harness-specs: expected non-empty paths list for ${harness} surface ${surface}";

  uniqueSurfacePath =
    harness: surface:
    let
      paths = surfacePaths harness surface;
    in
    if builtins.length paths == 1 then
      builtins.head paths
    else
      throw "harness-specs: expected unique path for ${harness} surface ${surface}, got ${builtins.toJSON paths}";

  firstPathSegment =
    p:
    let
      trimmed = lib.removeSuffix "/" p;
    in
    builtins.head (lib.splitString "/" trimmed);

  # Canonical hook modes (`off`, `remind`, `review`, `block`) and 1-cascade legacy alias map.
  hookModes = registry.canonical.lifecycle.hook_modes;
  legacyHookModeAliases = {
    deny = "block";
  };
  acceptedHookModes = hookModes ++ builtins.attrNames legacyHookModeAliases;

  # Canonical side-effect profiles and per-harness (event, mode) hook capabilities.
  sideEffectProfiles = registry.projections.side_effect_profiles;
  hookCapabilities = registry.projections.hook_capabilities;

  # ── Antigravity CLI ──────────────────────────────────────────────────
  antigravityHooksPath = uniqueSurfacePath "antigravity-cli" "plugin.hooks";
  antigravityMcpPaths = lib.unique (
    surfacePaths "antigravity-cli" "plugin.mcp_servers"
    ++ [
      "mcp.json"
      "com.google.antigravity/mcp_config.json"
    ]
  );

  # ── Claude Code ──────────────────────────────────────────────────────
  claudeManifestPath = uniqueSurfacePath "claude-code" "plugin.push_channels";
  claudeManifestDir = dirOf claudeManifestPath;
  claudeOrgMacLocations = builtins.filter (
    loc: loc.scope == "scope.org" && lib.hasPrefix "$MACOS_APP_SUPPORT/" loc.path
  ) registry.harnesses."claude-code".discovery.artifacts."artifact.plugins_registry".locations;
  claudeDarwinManagedDir =
    if builtins.length claudeOrgMacLocations == 1 then
      "${dirOf (expandPlaceholders (builtins.head claudeOrgMacLocations).path)}/managed-settings.d"
    else
      throw "harness-specs: expected unique macOS scope.org location for claude-code";

  # ── OpenAI Codex ─────────────────────────────────────────────────────
  codexMarketplaceManifestPath = personalRegistryRelPath {
    harness = "codex";
    role = "marketplace_manifest";
  };
  codexMarketplaceDir = dirOf codexMarketplaceManifestPath;
  codexMarketplacePluginsDir = "${codexMarketplaceDir}/plugins";

  # ── OpenCode ─────────────────────────────────────────────────────────
  opencodeConfigPath = personalRegistryRelPath {
    harness = "opencode";
    role = "plugins_manifest";
  };
  opencodeHookEntryPaths = surfacePaths "opencode" "plugin.hooks";
  opencodeSingleFileExtensions = lib.unique (
    map (p: lib.last (lib.splitString "." p)) opencodeHookEntryPaths ++ [ "js" ]
  );
in
{
  inherit
    hookModes
    legacyHookModeAliases
    acceptedHookModes
    sideEffectProfiles
    hookCapabilities
    ;

  antigravity = {
    pluginsManifestPath = personalRegistryRelPath {
      harness = "antigravity-cli";
      role = "plugins_manifest";
    };
    pluginsDir = personalRegistryRelPath {
      harness = "antigravity-cli";
      role = "plugins_dir";
    };
    manifestCandidates = [
      ".antigravity-plugin/plugin.json"
      "plugin.json"
    ];
    hooksManifestPath = antigravityHooksPath;
    mcpManifestPath = builtins.head (surfacePaths "antigravity-cli" "plugin.mcp_servers");
    mcpManifestPaths = antigravityMcpPaths;
    optionalJsonManifests = lib.unique (
      antigravityMcpPaths
      ++ [
        antigravityHooksPath
        "agents.json"
        "skills.json"
        "rules.json"
        "auth.json"
      ]
    );
    skillsDir = firstPathSegment (builtins.head (surfacePaths "antigravity-cli" "plugin.skills"));
    installMode = registry.harnesses."antigravity-cli".plugins.install_mode;
  };

  claude = {
    manifestPath = claudeManifestPath;
    manifestDir = claudeManifestDir;
    marketplaceManifestPath = "${claudeManifestDir}/marketplace.json";
    hooksManifestPath = uniqueSurfacePath "claude-code" "plugin.hooks";
    mcpManifestPath = builtins.head (surfacePaths "claude-code" "plugin.mcp_servers");
    skillsDir = firstPathSegment (builtins.head (surfacePaths "claude-code" "plugin.skills"));
    darwinManagedSettingsDir = claudeDarwinManagedDir;
    installMode = registry.harnesses."claude-code".plugins.install_mode;
  };

  codex = {
    marketplaceManifestPath = codexMarketplaceManifestPath;
    marketplaceDir = codexMarketplaceDir;
    marketplaceManifestName = baseNameOf codexMarketplaceManifestPath;
    marketplacePluginsDir = codexMarketplacePluginsDir;
    marketplacePathPrefix = "./${codexMarketplacePluginsDir}";
    preinstallDir = personalRegistryRelPath {
      harness = "codex";
      role = "preinstall_dir";
    };
    enablementConfigPath = personalRegistryRelPath {
      harness = "codex";
      role = "plugins_enablement_config";
      requirePrimary = false;
    };
    manifestCandidates = [
      "plugin.json"
      ".codex-plugin/plugin.json"
    ];
    hooksManifestPath = uniqueSurfacePath "codex" "plugin.hooks";
    mcpManifestPath = builtins.head (surfacePaths "codex" "plugin.mcp_servers");
    mcpManifestPaths = surfacePaths "codex" "plugin.mcp_servers";
    skillsDir = firstPathSegment (builtins.head (surfacePaths "codex" "plugin.skills"));
    installMode = registry.harnesses.codex.plugins.install_mode;
  };

  opencode = {
    pluginsDir = personalRegistryRelPath {
      harness = "opencode";
      role = "plugins_dir";
    };
    configPath = opencodeConfigPath;
    configFileName = baseNameOf opencodeConfigPath;
    hookEntryPaths = opencodeHookEntryPaths;
    singleFileExtensions = opencodeSingleFileExtensions;
    defaultEntry = "index.js";
    installMode = registry.harnesses.opencode.plugins.install_mode;
  };
}
