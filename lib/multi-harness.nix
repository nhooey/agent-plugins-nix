# Unified multi-harness plugin builder (`mkMultiHarnessPlugin`).
# Compiles one declarative plugin spec (metadata, optional shared assets, parameterized
# MCP servers, side-effect profile tool metadata, and canonical lifecycle hooks) into
# native plugin derivations for Antigravity CLI, Claude Code, Codex, and OpenCode
# without per-harness template duplication or Import From Derivation (IFD).
{
  lib,
  harnessSpecs,
}:
let
  internal = import ./internal.nix { inherit lib; };

  validProfileNames = builtins.attrNames harnessSpecs.sideEffectProfiles;

  # Validate a list of canonical side-effect profile names.
  validateProfiles =
    context: profiles:
    let
      unknown = lib.filter (p: !(harnessSpecs.sideEffectProfiles ? ${p})) profiles;
    in
    if !builtins.isList profiles then
      throw "mkMultiHarnessPlugin: ${context}: sideEffectProfiles must be a list"
    else if unknown != [ ] then
      throw "mkMultiHarnessPlugin: ${context}: unknown sideEffectProfiles ${builtins.toJSON unknown}; valid profiles are ${builtins.toJSON validProfileNames}"
    else
      profiles;

  # Resolve canonical side-effect profiles to unique harness-native tool names.
  resolveProfileTools =
    registryHarness: profiles:
    lib.unique (
      lib.concatMap (
        profile: harnessSpecs.sideEffectProfiles.${profile}.by_harness.${registryHarness} or [ ]
      ) profiles
    );

  # Validate and normalize a hook's declared modes list against canonical hook modes
  # plus the 1-cascade `deny` -> `block` compatibility shim.
  normalizeDeclaredHookModes =
    hookName: modes:
    if !builtins.isList modes then
      throw "mkMultiHarnessPlugin: hook '${hookName}': modes must be a list"
    else
      map (
        mode:
        if !(builtins.elem mode harnessSpecs.acceptedHookModes) then
          throw "mkMultiHarnessPlugin: hook '${hookName}': invalid mode ${builtins.toJSON mode}; expected one of ${builtins.toJSON harnessSpecs.acceptedHookModes}"
        else if harnessSpecs.legacyHookModeAliases ? ${mode} then
          let
            replacement = harnessSpecs.legacyHookModeAliases.${mode};
          in
          lib.warn "mkMultiHarnessPlugin: hook '${hookName}': mode \"${mode}\" is deprecated and normalized to \"${replacement}\"; migrate to \"${replacement}\" before the next bump cascade." replacement
        else
          mode
      ) modes;

  # Validate a list of non-empty mode strings for parameterized MCP servers/tools.
  validateStringList =
    context: items:
    if !builtins.isList items then
      throw "mkMultiHarnessPlugin: ${context} must be a list"
    else if lib.any (x: !builtins.isString x || x == "") items then
      throw "mkMultiHarnessPlugin: ${context} entries must be non-empty strings"
    else
      items;

  # Data table driving all four harnesses from `harnessSpecs`.
  harnessTable = {
    antigravity = {
      registryHarness = "antigravity-cli";
      drvPrefix = "antigravity-plugin";
      manifestPath = builtins.head harnessSpecs.antigravity.manifestCandidates;
      mcpManifestPath = harnessSpecs.antigravity.mcpManifestPath;
      hooksManifestPath = harnessSpecs.antigravity.hooksManifestPath;
      hooksFormat = "named-groups";
      skillsDir = harnessSpecs.antigravity.skillsDir;
      alwaysInjectHookModeHelper = false;
      isOpenCode = false;
      mkPassthru = name: version: lowered: {
        antigravityPluginName = name;
        inherit version;
        multiHarness = lowered;
      };
    };
    claude = {
      registryHarness = "claude-code";
      drvPrefix = "claude-plugin";
      manifestPath = harnessSpecs.claude.manifestPath;
      mcpManifestPath = harnessSpecs.claude.mcpManifestPath;
      hooksManifestPath = harnessSpecs.claude.hooksManifestPath;
      hooksFormat = "wrapped-events";
      skillsDir = harnessSpecs.claude.skillsDir;
      alwaysInjectHookModeHelper = true;
      isOpenCode = false;
      mkPassthru = name: version: lowered: {
        claudePluginName = name;
        inherit version;
        multiHarness = lowered;
      };
    };
    codex = {
      registryHarness = "codex";
      drvPrefix = "codex-plugin";
      manifestPath = builtins.head harnessSpecs.codex.manifestCandidates;
      mcpManifestPath = harnessSpecs.codex.mcpManifestPath;
      hooksManifestPath = harnessSpecs.codex.hooksManifestPath;
      hooksFormat = "wrapped-events";
      skillsDir = harnessSpecs.codex.skillsDir;
      alwaysInjectHookModeHelper = false;
      isOpenCode = false;
      mkPassthru = name: version: lowered: {
        codexPluginName = name;
        inherit version;
        multiHarness = lowered;
      };
    };
    opencode = {
      registryHarness = "opencode";
      drvPrefix = "opencode-plugin";
      manifestPath = "package.json";
      mcpManifestPath = null;
      hooksManifestPath = null;
      hooksFormat = "metadata-only";
      skillsDir = "skills";
      alwaysInjectHookModeHelper = false;
      isOpenCode = true;
      mkPassthru = name: version: lowered: {
        openCodePluginName = name;
        openCodePluginKind = "directory";
        openCodePluginEntry = harnessSpecs.opencode.defaultEntry;
        inherit version;
        multiHarness = lowered;
      };
    };
  };

  allHarnessKeys = builtins.attrNames harnessTable;

  # Lower one MCP server spec into runtime JSON config + rich side-effect/modes metadata.
  lowerMcpServer =
    registryHarness: serverName: serverSpec:
    let
      hasCommand =
        serverSpec ? command && builtins.isString serverSpec.command && serverSpec.command != "";
      hasUrl = serverSpec ? url && builtins.isString serverSpec.url && serverSpec.url != "";
      modes = validateStringList "mcpServers.${serverName}.modes" (serverSpec.modes or [ ]);
      profiles = validateProfiles "mcpServers.${serverName}" (serverSpec.sideEffectProfiles or [ ]);
      resolvedTools = resolveProfileTools registryHarness profiles;
      modeFlag = serverSpec.modeFlag or null;
      modeEnv = serverSpec.modeEnv or null;
      baseArgs = serverSpec.args or [ ];
      expandedArgs =
        baseArgs
        ++ lib.optionals (modeFlag != null && modes != [ ]) (
          lib.concatMap (m: [
            modeFlag
            m
          ]) modes
        );
      baseEnv = serverSpec.env or { };
      expandedEnv =
        baseEnv
        // lib.optionalAttrs (modeEnv != null && modes != [ ]) {
          ${modeEnv} = lib.concatStringsSep "," modes;
        };
      loweredTools = lib.mapAttrs (
        toolName: toolSpec:
        let
          toolProfiles = validateProfiles "mcpServers.${serverName}.tools.${toolName}" (
            toolSpec.sideEffectProfiles or [ ]
          );
          toolModes = validateStringList "mcpServers.${serverName}.tools.${toolName}.modes" (
            toolSpec.modes or [ ]
          );
        in
        {
          sideEffectProfiles = toolProfiles;
          resolvedTools = resolveProfileTools registryHarness toolProfiles;
        }
        // lib.optionalAttrs (toolModes != [ ]) { modes = toolModes; }
        // lib.optionalAttrs ((toolSpec.description or "") != "") {
          inherit (toolSpec) description;
        }
      ) (serverSpec.tools or { });

      runtimeConfig =
        if !hasCommand && !hasUrl then
          throw "mkMultiHarnessPlugin: mcpServers.${serverName} must set non-empty 'command' or 'url'"
        else
          lib.optionalAttrs hasCommand {
            inherit (serverSpec) command;
          }
          // lib.optionalAttrs (expandedArgs != [ ]) {
            args = expandedArgs;
          }
          // lib.optionalAttrs hasUrl {
            inherit (serverSpec) url;
          }
          // lib.optionalAttrs ((serverSpec.headers or { }) != { }) {
            inherit (serverSpec) headers;
          }
          // lib.optionalAttrs (expandedEnv != { }) {
            env = expandedEnv;
          };

      metadataEntry =
        runtimeConfig
        // lib.optionalAttrs (modes != [ ]) { inherit modes; }
        // lib.optionalAttrs (profiles != [ ]) {
          sideEffectProfiles = profiles;
          inherit resolvedTools;
        }
        // lib.optionalAttrs (loweredTools != { }) {
          tools = loweredTools;
        };
    in
    {
      inherit runtimeConfig metadataEntry;
    };

  # Lower one canonical hook spec for a target harness.
  lowerHook =
    registryHarness: hookSpec:
    let
      hookName =
        if hookSpec ? name && builtins.isString hookSpec.name && hookSpec.name != "" then
          hookSpec.name
        else
          throw "mkMultiHarnessPlugin: each hook must set a non-empty string 'name'";
      event =
        if hookSpec ? event && builtins.isString hookSpec.event && hookSpec.event != "" then
          hookSpec.event
        else
          throw "mkMultiHarnessPlugin: hook '${hookName}' must set a non-empty canonical 'event'";
      command =
        if hookSpec ? command && builtins.isString hookSpec.command && hookSpec.command != "" then
          hookSpec.command
        else
          throw "mkMultiHarnessPlugin: hook '${hookName}' must set a non-empty 'command'";
      harnessEvents = harnessSpecs.hookCapabilities.${registryHarness};
      eventCap =
        if harnessEvents ? ${event} then
          harnessEvents.${event}
        else
          throw "mkMultiHarnessPlugin: hook '${hookName}': unknown canonical event '${event}'";
      profiles = validateProfiles "hooks.${hookName}" (hookSpec.sideEffectProfiles or [ ]);
      resolvedTools = resolveProfileTools registryHarness profiles;
      explicitMatcher = hookSpec.matcher or null;
      matcher =
        if explicitMatcher != null then
          explicitMatcher
        else if resolvedTools != [ ] then
          lib.concatStringsSep "|" resolvedTools
        else
          null;
      args = hookSpec.args or [ ];
      commandLine =
        if args == [ ] then
          command
        else
          lib.concatStringsSep " " ([ command ] ++ map lib.escapeShellArg args);
      declaredModes = normalizeDeclaredHookModes hookName (hookSpec.modes or [ ]);
      supportedModes = lib.filter (
        mode: eventCap.modes.${mode}.supported or false
      ) harnessSpecs.hookModes;
      nativeEvent = eventCap.native_name;
      supported = nativeEvent != null;
      timeout = hookSpec.timeout or null;
      hookAction = {
        type = "command";
        command = commandLine;
      }
      // lib.optionalAttrs (timeout != null) { inherit timeout; };
      matcherGroup = lib.optionalAttrs (matcher != null && matcher != "") { inherit matcher; } // {
        hooks = [ hookAction ];
      };
    in
    {
      inherit
        hookName
        event
        nativeEvent
        supported
        matcher
        matcherGroup
        ;
      metadataEntry = {
        name = hookName;
        inherit
          event
          nativeEvent
          supported
          supportedModes
          ;
        command = commandLine;
      }
      // lib.optionalAttrs (profiles != [ ]) {
        sideEffectProfiles = profiles;
        inherit resolvedTools;
      }
      // lib.optionalAttrs (matcher != null && matcher != "") {
        inherit matcher;
      }
      // lib.optionalAttrs (declaredModes != [ ]) {
        modes = declaredModes;
      }
      // lib.optionalAttrs (timeout != null) {
        inherit timeout;
      };
    };

  # Assemble the harness-native hooks JSON payload from lowered hooks.
  buildHooksJson =
    format: loweredHooks:
    let
      supportedHooks = lib.filter (h: h.supported) loweredHooks;
    in
    if supportedHooks == [ ] || format == "metadata-only" then
      null
    else if format == "named-groups" then
      lib.listToAttrs (
        map (
          h:
          lib.nameValuePair h.hookName {
            ${h.nativeEvent} = [ h.matcherGroup ];
          }
        ) supportedHooks
      )
    else if format == "wrapped-events" then
      {
        hooks = lib.mapAttrs (_: hs: map (h: h.matcherGroup) hs) (
          lib.groupBy (h: h.nativeEvent) supportedHooks
        );
      }
    else
      throw "mkMultiHarnessPlugin: unknown hooksFormat '${format}'";
in
{
  mkMultiHarnessPlugin =
    pkgs:
    lib.makeOverridable (
      {
        name,
        version,
        description ? "",
        src ? null,
        include ? null,
        excludeSkills ? [ ],
        mcpServers ? { },
        hooks ? [ ],
        hookModeHelper ? (hooks != [ ]),
        harnesses ? allHarnessKeys,
        postPatch ? { },
      }:
      let
        unknownHarnesses = lib.filter (h: !(harnessTable ? ${h})) harnesses;
        validatedName =
          if builtins.isString name && name != "" then
            name
          else
            throw "mkMultiHarnessPlugin: 'name' must be a non-empty string";
        validatedVersion =
          if builtins.isString version && version != "" then
            version
          else
            throw "mkMultiHarnessPlugin: 'version' must be a non-empty string";
        validatedHarnesses =
          if !builtins.isList harnesses || harnesses == [ ] then
            throw "mkMultiHarnessPlugin: 'harnesses' must be a non-empty list"
          else if unknownHarnesses != [ ] then
            throw "mkMultiHarnessPlugin: unknown harness(es) ${builtins.toJSON unknownHarnesses}; valid harnesses are ${builtins.toJSON allHarnessKeys}"
          else
            lib.unique harnesses;
        hookDups = internal.findDuplicateNames (map (h: h.name or "") hooks);
        validatedHooks =
          if !builtins.isList hooks then
            throw "mkMultiHarnessPlugin: 'hooks' must be a list"
          else if hookDups != [ ] then
            throw "mkMultiHarnessPlugin: duplicate hook name(s): ${lib.concatStringsSep ", " hookDups}"
          else
            hooks;

        filteredSrc =
          if src == null then
            null
          else
            internal.filterSource {
              caller = "mkMultiHarnessPlugin";
              inherit pkgs src include;
            };

        compileHarness =
          harnessKey:
          let
            h = harnessTable.${harnessKey};
            loweredMcp = lib.mapAttrs (lowerMcpServer h.registryHarness) mcpServers;
            loweredHooks = map (lowerHook h.registryHarness) validatedHooks;

            manifestData = {
              name = validatedName;
              version = validatedVersion;
            }
            // lib.optionalAttrs (description != "") { inherit description; }
            // lib.optionalAttrs h.isOpenCode {
              main = harnessSpecs.opencode.defaultEntry;
              type = "module";
            };

            mcpJsonData =
              if h.mcpManifestPath != null && mcpServers != { } then
                {
                  mcpServers = lib.mapAttrs (_: s: s.runtimeConfig) loweredMcp;
                }
              else
                null;

            hooksJsonData = buildHooksJson h.hooksFormat loweredHooks;

            metadataData = {
              schemaVersion = "1";
              harness = h.registryHarness;
              plugin = {
                name = validatedName;
                version = validatedVersion;
              }
              // lib.optionalAttrs (description != "") { inherit description; };
              mcpServers = lib.mapAttrs (_: s: s.metadataEntry) loweredMcp;
              hooks = map (lh: lh.metadataEntry) loweredHooks;
            };

            generatedFiles = [
              {
                relPath = h.manifestPath;
                file = pkgs.writeText "${harnessKey}-manifest.json" (builtins.toJSON manifestData);
              }
              {
                relPath = "multi-harness-metadata.json";
                file = pkgs.writeText "${harnessKey}-multi-harness-metadata.json" (builtins.toJSON metadataData);
              }
            ]
            ++ lib.optional (mcpJsonData != null) {
              relPath = h.mcpManifestPath;
              file = pkgs.writeText "${harnessKey}-mcp.json" (builtins.toJSON mcpJsonData);
            }
            ++ lib.optional (hooksJsonData != null) {
              relPath = h.hooksManifestPath;
              file = pkgs.writeText "${harnessKey}-hooks.json" (builtins.toJSON hooksJsonData);
            }
            ++ lib.optional h.isOpenCode {
              relPath = harnessSpecs.opencode.defaultEntry;
              file = ./opencode-multi-harness-entry.js;
            };

            injectHookModeHelper = !h.isOpenCode && (h.alwaysInjectHookModeHelper || hookModeHelper);
            harnessPostPatch = postPatch.${harnessKey} or "";
          in
          pkgs.runCommand "${h.drvPrefix}-${validatedName}-${validatedVersion}"
            {
              nativeBuildInputs = [ pkgs.jq ];
              postPatch = harnessPostPatch;
              passthru = h.mkPassthru validatedName validatedVersion metadataData;
            }
            ''
              ${
                if filteredSrc != null then
                  ''
                    cp -r ${filteredSrc} $out
                    chmod -R u+w $out
                  ''
                else
                  ''
                    mkdir -p $out
                  ''
              }
              cd $out
              ${internal.excludeSkillsShellFor h.skillsDir excludeSkills}
              ${lib.concatMapStrings (entry: ''
                mkdir -p "$(dirname ${lib.escapeShellArg entry.relPath})"
                cp ${entry.file} ${lib.escapeShellArg entry.relPath}
                chmod u+w ${lib.escapeShellArg entry.relPath}
              '') generatedFiles}
              ${lib.optionalString injectHookModeHelper (
                internal.hookModeHelperShell {
                  inherit pkgs;
                  caller = "mkMultiHarnessPlugin(${harnessKey})";
                  pluginName = validatedName;
                }
              )}
              runHook postPatch
              jq empty ${lib.escapeShellArg h.manifestPath}
              jq empty multi-harness-metadata.json
              ${lib.optionalString (mcpJsonData != null) ''
                jq empty ${lib.escapeShellArg h.mcpManifestPath}
              ''}
              ${lib.optionalString (hooksJsonData != null) ''
                jq empty ${lib.escapeShellArg h.hooksManifestPath}
              ''}
              ${lib.optionalString (harnessKey == "antigravity" && hooksJsonData != null) ''
                if jq -e 'has("hooks")' ${lib.escapeShellArg h.hooksManifestPath} >/dev/null; then
                  echo "mkMultiHarnessPlugin(antigravity): hooks.json must not use a Claude-style top-level hooks wrapper" >&2
                  exit 1
                fi
              ''}
            '';
      in
      builtins.deepSeq [
        validatedName
        validatedVersion
        validatedHarnesses
        validatedHooks
      ] (lib.genAttrs validatedHarnesses compileHarness)
    );
}
