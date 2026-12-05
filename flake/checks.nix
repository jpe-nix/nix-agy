{ inputs, self, ... }:
{
  perSystem =
    { pkgs, lib, ... }:
    let
      homeManagerConfiguration =
        extraModules:
        inputs.home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            self.homeModules.default
            (_: {
              home = {
                username = "check";
                homeDirectory = "/home/check";
                stateVersion = "26.05";
              };
              programs.antigravity-cli.enable = true;
            })
          ]
          ++ extraModules;
        };

      defaultHome = homeManagerConfiguration [ ];
      defaultSettings = defaultHome.config.programs.antigravity-cli.generatedSettings;
      defaultSettingsJson = pkgs.writeText "nix-agy-default-settings.json" (
        builtins.toJSON defaultSettings
      );
      validator = self.lib.validateSettings {
        inherit pkgs;
        validateSchema = true;
      };

      permissionAssertionMessage = "Antigravity permissions must use action(target) syntax with a supported action.";
      hasPermissionAssertion =
        home: expected:
        lib.any (
          assertion: assertion.message == permissionAssertionMessage && assertion.assertion == expected
        ) home.config.assertions;

      validPermissions = homeManagerConfiguration [
        (_: {
          programs.antigravity-cli.settings.permissions.allow = [ "command(git status)" ];
        })
      ];
      invalidPermissions = homeManagerConfiguration [
        (_: {
          programs.antigravity-cli.settings.permissions.allow = [ "command (git status)" ];
        })
      ];

      mcpHome = homeManagerConfiguration [
        (_: {
          programs.antigravity-cli.mcpServers.remote = {
            httpUrl = "https://mcp.example.invalid/server";
            name = "fixture";
          };
        })
      ];
      mcpConfigJson = pkgs.writeText "nix-agy-mcp-config.json" (
        builtins.toJSON mcpHome.config.programs.antigravity-cli.generatedMcpConfig
      );

      hooksHome = homeManagerConfiguration [
        (_: {
          programs.antigravity-cli = {
            nativeConfigDir = ".fixture/config";
            nativeHooks.SessionStart = [ { name = "fixture"; } ];
          };
        })
      ];
      hooksFile = hooksHome.config.home.file.".fixture/config/hooks.json".source;

      minimalTemplateOutputs = (import ../templates/minimal/flake.nix).outputs {
        inherit (inputs)
          home-manager
          nixpkgs
          ;
        nix-agy = self;
      };
      flakePartsTemplateOutputs = (import ../templates/flake-parts/flake.nix).outputs (
        inputs
        // {
          nix-agy = self;
        }
      );
    in
    {
      checks = {
        settings-defaults =
          pkgs.runCommand "nix-agy-settings-defaults"
            {
              nativeBuildInputs = [
                pkgs.check-jsonschema
                pkgs.jq
              ];
              settingsJson = builtins.toJSON defaultSettings;
              passAsFile = [ "settingsJson" ];
            }
            ''
              jq -e '
                .["$schema"] == "https://antigravity.google/schemas/v1/settings.json" and
                .agentMode == "auto" and
                (has("model") | not) and
                (has("permissions") | not) and
                (has("trustedWorkspaces") | not) and
                (has("hooks") | not) and
                (has("enableTelemetry") | not) and
                (has("mcpServers") | not)
              ' "$settingsJsonPath"
              check-jsonschema --schemafile ${../schemas/settings.json} "$settingsJsonPath"
              touch "$out"
            '';

        settings-activation-merge =
          let
            runtimeSettings = pkgs.writeText "nix-agy-runtime-settings.json" (
              builtins.toJSON {
                agentMode = "plan";
                model = "Gemini 4 Hydrogen";
                runtimeState = {
                  sessionId = "runtime";
                };
                hooks = {
                  obsolete = true;
                };
                enableTelemetry = true;
                general = {
                  obsolete = true;
                };
                policyPaths = [ "obsolete.toml" ];
                tools = {
                  obsolete = true;
                };
                security = {
                  obsolete = true;
                };
                experimental = {
                  obsolete = true;
                };
                agents = {
                  obsolete = true;
                };
                context = {
                  obsolete = true;
                };
                mcpServers = {
                  obsolete = true;
                };
                statusLine = {
                  type = "command";
                  command = "echo ok";
                };
              }
            );
            # The CLI writes this empty status line itself; the schema rejects it.
            placeholderStatusLineSettings = pkgs.writeText "nix-agy-placeholder-status-line.json" (
              builtins.toJSON {
                statusLine = {
                  type = "";
                  command = "";
                  enabled = true;
                };
              }
            );
            invalidModelSettings = pkgs.writeText "nix-agy-invalid-model-settings.json" (
              builtins.toJSON {
                model = {
                  name = "not-a-string";
                };
              }
            );
          in
          pkgs.runCommand "nix-agy-settings-activation-merge"
            {
              nativeBuildInputs = [
                pkgs.coreutils
                pkgs.jq
              ];
            }
            ''
              set -euo pipefail
              target="$TMPDIR/settings.json"
              cp ${runtimeSettings} "$target"
              ${validator}/bin/validate-antigravity-settings ${defaultSettingsJson} "$target"

              jq -e '
                .agentMode == "auto" and
                .model == "Gemini 4 Hydrogen" and
                .runtimeState.sessionId == "runtime" and
                .statusLine.command == "echo ok" and
                (has("hooks") | not) and
                (has("enableTelemetry") | not) and
                (has("general") | not) and
                (has("policyPaths") | not) and
                (has("tools") | not) and
                (has("security") | not) and
                (has("experimental") | not) and
                (has("agents") | not) and
                (has("context") | not) and
                (has("mcpServers") | not)
              ' "$target"
              test "$(stat -c '%a' "$target")" = "600"

              cp ${invalidModelSettings} "$TMPDIR/invalid-model.json"
              if ${validator}/bin/validate-antigravity-settings ${defaultSettingsJson} "$TMPDIR/invalid-model.json"; then
                echo "object-valued model unexpectedly passed validation" >&2
                exit 1
              fi

              cp ${placeholderStatusLineSettings} "$TMPDIR/placeholder.json"
              ${validator}/bin/validate-antigravity-settings ${defaultSettingsJson} "$TMPDIR/placeholder.json"
              jq -e 'has("statusLine") | not' "$TMPDIR/placeholder.json"
              touch "$out"
            '';

        permission-rules =
          assert hasPermissionAssertion validPermissions true;
          # Home Manager throws on a failed assertion as soon as `config` is forced.
          assert !(builtins.tryEval invalidPermissions.config).success;
          pkgs.runCommand "nix-agy-permission-rules" { } ''
            touch "$out"
          '';

        mcp-config =
          pkgs.runCommand "nix-agy-mcp-config"
            {
              nativeBuildInputs = [ pkgs.jq ];
            }
            ''
              jq -e '
                .mcpServers.remote.serverUrl == "https://mcp.example.invalid/server" and
                (.mcpServers.remote | has("httpUrl") | not)
              ' ${mcpConfigJson}
              touch "$out"
            '';

        native-hooks =
          assert builtins.hasAttr ".fixture/config/hooks.json" hooksHome.config.home.file;
          assert
            hooksHome.config.home.sessionVariables.ANTIGRAVITY_CLI_CONFIG_DIR == "/home/check/.fixture/config";
          pkgs.runCommand "nix-agy-native-hooks"
            {
              nativeBuildInputs = [ pkgs.jq ];
            }
            ''
              jq -e '.SessionStart[0].name == "fixture"' ${hooksFile}
              touch "$out"
            '';

        agent-guard = import ../checks/agent-guard.nix {
          inherit
            inputs
            lib
            pkgs
            self
            ;
        };

        launcher = import ../checks/launcher.nix {
          inherit pkgs;
          inherit (self.lib) mkLauncher;
        };

        templates-evaluate =
          assert minimalTemplateOutputs.homeConfigurations."you".config.home.username == "you";
          assert minimalTemplateOutputs.homeConfigurations."you".config.programs.antigravity-cli.enable;
          assert flakePartsTemplateOutputs.homeConfigurations."you".config.home.username == "you";
          assert flakePartsTemplateOutputs.homeConfigurations."you".config.programs.antigravity-cli.enable;
          pkgs.runCommand "nix-agy-templates-evaluate" { } ''
            touch "$out"
          '';
      };
    };
}
