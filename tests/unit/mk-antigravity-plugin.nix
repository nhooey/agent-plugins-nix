# Verifies lib.mkAntigravityPlugin: .antigravity-plugin/plugin.json precedence over root
# plugin.json, passthru metadata, include filtering, excludeSkills, optional JSON manifest
# validation (mcp_config.json, mcp.json, com.google.antigravity/mcp_config.json, hooks.json,
# agents.json, skills.json, rules.json, auth.json), opt-in hookModeHelper, and build failures
# on misplaced hooks/hooks.json, Claude-style hooks.json wrappers, or invalid JSON.
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  defaultBuild = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin;
  };
  specBuild = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin-spec;
  };
  filteredWithHookHelper = self.lib.mkAntigravityPlugin pkgs {
    src = ../fixtures/antigravity-plugin;
    include = [
      "plugin.json"
      "mcp_config.json"
      "hooks.json"
      "skills"
    ];
    excludeSkills = [ "beta" ];
    hookModeHelper = true;
    postPatch = "echo patched > patched.txt";
  };
  missingManifestEval = builtins.tryEval (
    builtins.deepSeq (self.lib.mkAntigravityPlugin pkgs {
      src = ../fixtures/opencode-dir;
    }) true
  );
  failingCases = [
    {
      name = "misplaced-hooks";
      expected = "hooks/hooks.json";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin;
        postPatch = ''
          rm -f hooks.json
          mkdir -p hooks
          echo '{}' > hooks/hooks.json
        '';
      };
    }
    {
      name = "claude-wrapped-hooks";
      expected = "Claude-style";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin;
        postPatch = ''
          printf '{"hooks":{"PreToolUse":[]}}\n' > hooks.json
        '';
      };
    }
    {
      name = "non-object-hooks";
      expected = "JSON object";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin;
        postPatch = ''
          printf '[]\n' > hooks.json
        '';
      };
    }
    {
      name = "non-object-hook-group";
      expected = "hook group objects";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin;
        postPatch = ''
          printf '{"description":"not-a-hook-group"}\n' > hooks.json
        '';
      };
    }
    {
      name = "invalid-mcp-config-json";
      expected = "";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin;
        postPatch = ''
          echo '{invalid' > mcp_config.json
        '';
      };
    }
    {
      name = "invalid-mcp-json";
      expected = "";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin-spec;
        postPatch = ''
          echo '{invalid' > mcp.json
        '';
      };
    }
    {
      name = "invalid-antigravity-override-mcp-json";
      expected = "";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin-spec;
        postPatch = ''
          echo '{invalid' > com.google.antigravity/mcp_config.json
        '';
      };
    }
    {
      name = "invalid-agents-json";
      expected = "";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin-spec;
        postPatch = ''
          echo '{invalid' > agents.json
        '';
      };
    }
    {
      name = "invalid-skills-json";
      expected = "";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin-spec;
        postPatch = ''
          echo '{invalid' > skills.json
        '';
      };
    }
    {
      name = "invalid-rules-json";
      expected = "";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin-spec;
        postPatch = ''
          echo '{invalid' > rules.json
        '';
      };
    }
    {
      name = "invalid-auth-json";
      expected = "";
      drv = self.lib.mkAntigravityPlugin pkgs {
        src = ../fixtures/antigravity-plugin-spec;
        postPatch = ''
          echo '{invalid' > auth.json
        '';
      };
    }
  ];
  renderFailingCase = c: ''
    set +e
    (
      export out="$TMPDIR/fail-${c.name}"
      export postPatch=${lib.escapeShellArg c.drv.postPatch}
      set -e
      eval ${lib.escapeShellArg c.drv.buildCommand}
    ) >"$TMPDIR/${c.name}.log" 2>&1
    rc=$?
    set -e
    if [ "$rc" -eq 0 ]; then
      fail "expected ${c.name} build to fail"
    fi
    ${lib.optionalString (c.expected != "") ''
      grep -Fq ${lib.escapeShellArg c.expected} "$TMPDIR/${c.name}.log" \
        || fail "${c.name}: expected '${c.expected}' in error output: $(cat "$TMPDIR/${c.name}.log")"
    ''}
  '';
in
assert lib.assertMsg (
  defaultBuild.antigravityPluginName == "agent-plugins-nix-antigravity-fixture"
) "antigravityPluginName mismatch";
assert lib.assertMsg (defaultBuild.version == "2.0.0") "version mismatch";
assert lib.assertMsg (
  defaultBuild.name == "antigravity-plugin-agent-plugins-nix-antigravity-fixture-2.0.0"
) "derivation name mismatch";
assert lib.assertMsg (
  specBuild.antigravityPluginName == "agent-plugins-nix-antigravity-spec-fixture"
) ".antigravity-plugin/plugin.json should take precedence over root plugin.json";
assert lib.assertMsg (specBuild.version == "1.0.0") "specBuild version mismatch";
assert lib.assertMsg (
  specBuild.name == "antigravity-plugin-agent-plugins-nix-antigravity-spec-fixture-1.0.0"
) "specBuild derivation name mismatch";
assert lib.assertMsg (!missingManifestEval.success)
  "mkAntigravityPlugin should fail when neither .antigravity-plugin/plugin.json nor plugin.json exists";
pkgs.runCommand "check-mk-antigravity-plugin" { nativeBuildInputs = [ pkgs.jq ]; } ''
  source ${helpers}

  assert_exists ${defaultBuild}/plugin.json "default plugin.json"
  assert_exists ${defaultBuild}/mcp_config.json "default mcp_config.json"
  assert_exists ${defaultBuild}/hooks.json "default root hooks.json"
  assert_missing ${defaultBuild}/lib/hook-mode.sh "hookModeHelper defaults to false"

  assert_exists ${specBuild}/.antigravity-plugin/plugin.json "spec nested manifest"
  assert_exists ${specBuild}/mcp.json "spec Agent Plugins mcp.json"
  assert_exists ${specBuild}/com.google.antigravity/mcp_config.json "spec Antigravity MCP override"
  assert_exists ${specBuild}/hooks.json "spec root hooks.json"
  assert_exists ${specBuild}/agents.json "spec agents.json"
  assert_exists ${specBuild}/skills.json "spec skills.json"
  assert_exists ${specBuild}/rules.json "spec rules.json"
  assert_exists ${specBuild}/auth.json "spec auth.json"
  assert_exists ${specBuild}/assets/logo.svg "spec logo asset"
  assert_exists ${specBuild}/sidecars/helper.txt "spec sidecar"
  assert_exists ${specBuild}/themes/dark.json "spec theme"

  assert_exists ${filteredWithHookHelper}/skills/alpha/SKILL.md "filtered keeps alpha"
  assert_missing ${filteredWithHookHelper}/skills/beta "excludeSkills removed beta"
  assert_missing ${filteredWithHookHelper}/extra-ignored.txt "include excluded extra-ignored.txt"
  assert_exists ${filteredWithHookHelper}/patched.txt "postPatch ran"
  assert_exists ${filteredWithHookHelper}/lib/hook-mode.sh "opt-in hookModeHelper injected"
  if grep -q '@jq@' ${filteredWithHookHelper}/lib/hook-mode.sh; then
    fail "hook-mode.sh still contains @jq@"
  fi

  ${lib.concatMapStrings renderFailingCase failingCases}

  touch $out
''
