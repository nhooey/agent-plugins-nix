# Validates versioned JSON Schema 2020-12 contracts offline with check-jsonschema:
# - checks every schema against its Draft 2020-12 metaschema
# - validates fixture manifests and generated builder/module JSON outputs
# - asserts canonical hook-modes schema enum matches agent-harness-specs
# - verifies deprecated legacy `deny` still validates during the 1-cascade window
# - asserts each malformed fixture under tests/fixtures/invalid-json/ is rejected
{
  self,
  pkgs,
  helpers,
}:
let
  inherit (pkgs) lib;
  schemasDir = ../../schemas;
  harnessRegistry = self.inputs.agent-harness-specs.lib.registry;
  hookModesSchema = lib.importJSON "${schemasDir}/hook-modes.v1.schema.json";
  canonicalHookModesEnum = (builtins.head hookModesSchema.additionalProperties.oneOf).enum;
  legacyDenyBranch = builtins.elemAt hookModesSchema.additionalProperties.oneOf 1;

  claudeA = self.lib.mkClaudePlugin pkgs { src = ../fixtures/claude-plugin; };
  claudeB = self.lib.mkClaudePlugin pkgs { src = ../fixtures/claude-plugin-b; };
  agA = self.lib.mkAntigravityPlugin pkgs { src = ../fixtures/antigravity-plugin; };
  cxA = self.lib.mkCodexPlugin pkgs { src = ../fixtures/codex-plugin; };
  multi = self.lib.mkMultiHarnessPlugin pkgs {
    name = "schema-multi-fixture";
    version = "1.0.0";
    description = "Multi-harness fixture for schema validation";
  };

  claudeMarket = self.lib.mkMarketplace pkgs {
    name = "schema-check-claude";
    owner = "schema-owner";
    plugins = [
      claudeA
      claudeB
    ];
  };

  codexMarket = self.lib.mkCodexMarketplace pkgs {
    name = "schema-check-codex";
    owner = "schema-owner";
    plugins = [ cxA ];
  };

  safetyNetHome = self.lib.mkSafetyNetHome pkgs {
    rulebooks = [
      {
        name = "no-force-push";
        rules = [
          {
            command = "git";
            args = [
              "push"
              "--force"
            ];
          }
        ];
      }
    ];
    transparentWrappers = [ "nix" ];
  };

  hmEval =
    (lib.evalModules {
      modules = [
        self.homeManagerModules.default
        {
          options = {
            home.file = lib.mkOption {
              type = lib.types.attrsOf (
                lib.types.submodule {
                  options.source = lib.mkOption {
                    type = lib.types.path;
                  };
                }
              );
              default = { };
            };
            home.sessionVariables = lib.mkOption {
              type = lib.types.attrsOf lib.types.str;
              default = { };
            };
            assertions = lib.mkOption {
              type = lib.types.listOf lib.types.unspecified;
              default = [ ];
            };
          };
          config = {
            _module.args.pkgs = pkgs;
            services.agent-plugins = {
              antigravity = {
                enable = true;
                plugins = [ agA ];
                inherits = [ { path = "~/shared-plugins.json"; } ];
                extraEntries = [ { path = "~/local-plugins"; } ];
              };
              hookModes = {
                scratchpad-guard = "block";
                review-gate = "review";
                audit-hint = "remind";
                reply-lint = "off";
              };
            };
          };
        }
      ];
    }).config;

  legacyDenyFixture = pkgs.writeText "hook-modes-legacy-deny.json" (
    builtins.toJSON {
      scratchpad-guard = "deny";
    }
  );

  cases = [
    {
      name = "plugin-manifest";
      schema = "${schemasDir}/plugin-manifest.v1.schema.json";
      valid = [
        ../fixtures/claude-plugin/.claude-plugin/plugin.json
        ../fixtures/claude-plugin-b/.claude-plugin/plugin.json
        ../fixtures/antigravity-plugin/plugin.json
        ../fixtures/antigravity-plugin-b/plugin.json
        ../fixtures/antigravity-plugin-spec/.antigravity-plugin/plugin.json
        ../fixtures/codex-plugin/plugin.json
        ../fixtures/codex-plugin-nested/.codex-plugin/plugin.json
        "${multi.antigravity}/.antigravity-plugin/plugin.json"
        "${multi.claude}/.claude-plugin/plugin.json"
        "${multi.codex}/plugin.json"
      ];
      invalid = [ ../fixtures/invalid-json/plugin-manifest-missing-version.json ];
    }
    {
      name = "claude-marketplace";
      schema = "${schemasDir}/claude-marketplace.v1.schema.json";
      valid = [ "${claudeMarket}/.claude-plugin/marketplace.json" ];
      invalid = [ ../fixtures/invalid-json/claude-marketplace-missing-owner.json ];
    }
    {
      name = "codex-marketplace";
      schema = "${schemasDir}/codex-marketplace.v1.schema.json";
      valid = [ "${codexMarket}/marketplace.json" ];
      invalid = [ ../fixtures/invalid-json/codex-marketplace-bad-source.json ];
    }
    {
      name = "antigravity-plugins";
      schema = "${schemasDir}/antigravity-plugins.v1.schema.json";
      valid = [ hmEval.home.file.".gemini/config/plugins.json".source ];
      invalid = [ ../fixtures/invalid-json/antigravity-plugins-missing-entries.json ];
    }
    {
      name = "hook-modes";
      schema = "${schemasDir}/hook-modes.v1.schema.json";
      valid = [
        hmEval.home.sessionVariables.AGENT_HOOK_MODES
        legacyDenyFixture
      ];
      invalid = [ ../fixtures/invalid-json/hook-modes-invalid-enum.json ];
    }
    {
      name = "safety-net-rule";
      schema = "${schemasDir}/safety-net-rule.v1.schema.json";
      valid = [ "${safetyNetHome}/rules/rule.json" ];
      invalid = [ ../fixtures/invalid-json/safety-net-rule-bad-version.json ];
    }
  ];

  renderCase =
    c:
    ''
      check-jsonschema --check-metaschema ${lib.escapeShellArg c.schema} \
        || fail "${c.name}: schema failed metaschema validation"
    ''
    + lib.concatMapStrings (f: ''
      check-jsonschema --schemafile ${lib.escapeShellArg c.schema} ${lib.escapeShellArg (toString f)} \
        || fail "${c.name}: valid fixture ${toString f} failed schema validation"
    '') c.valid
    + lib.concatMapStrings (f: ''
      if check-jsonschema --schemafile ${lib.escapeShellArg c.schema} ${lib.escapeShellArg (toString f)} >/dev/null 2>&1; then
        fail "${c.name}: malformed fixture ${toString f} unexpectedly passed schema validation"
      fi
    '') c.invalid;
in
assert lib.assertMsg (canonicalHookModesEnum == harnessRegistry.canonical.lifecycle.hook_modes)
  "hook-modes.v1.schema.json canonical enum must match agent-harness-specs canonical.lifecycle.hook_modes";
assert lib.assertMsg (
  legacyDenyBranch.const == "deny" && legacyDenyBranch.deprecated == true
) "hook-modes.v1.schema.json must mark legacy deny branch deprecated = true";
pkgs.runCommand "check-json-schemas" { nativeBuildInputs = [ pkgs.check-jsonschema ]; } ''
  source ${helpers}

  ${lib.concatMapStrings renderCase cases}

  touch $out
''
