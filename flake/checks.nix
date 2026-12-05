# Flake checks for nix-agy. The activation-merge fixtures live in
# ./checks/merge-json-settings.nix (with scenario directories under
# ./checks/tests/merge-json-settings) to keep this file readable.
{
  inputs,
  self,
  ...
}:
{
  perSystem =
    {
      pkgs,
      lib,
      ...
    }:
    let
      # Baseline home for every activation check.
      baseHome = {
        home.username = "ci-tester";
        home.homeDirectory = "/tmp/ci-tester-home";
        home.stateVersion = "26.05";
      };

      mkActivation =
        extraModule:
        (inputs.home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            self.homeModules.default
            baseHome
            extraModule
          ];
        }).activationPackage;

      defaultActivation = mkActivation {
        programs.antigravity-cli = {
          enable = true;
          package = null;
        };
      };

      validateActivation = mkActivation {
        programs.antigravity-cli = {
          enable = true;
          package = null;
          validateSettings.enable = true;
        };
      };

      permissionsActivation = mkActivation {
        programs.antigravity-cli = {
          enable = true;
          package = null;
          settings.permissions.allow = [
            "command(git status)"
            "read_file(/fixtures/example)"
          ];
        };
      };

      # A rule without an action(target) shape must fail evaluation; tryEval
      # rather than reading config.assertions, since home-manager enforces
      # them during evaluation and the value throws first.
      malformedPermissionEvaluates =
        (builtins.tryEval (
          builtins.seq
            (mkActivation {
              programs.antigravity-cli = {
                enable = true;
                package = null;
                settings.permissions.deny = [ "rm -rf /" ];
              };
            }).drvPath
            true
        )).success;

      mcpActivation = mkActivation {
        programs.antigravity-cli = {
          enable = true;
          package = null;
          mcpServers = {
            remote = {
              httpUrl = "https://mcp.example.test/sse";
            };
            local = {
              command = "npx";
              args = [
                "-y"
                "@modelcontextprotocol/server-filesystem"
                "/tmp"
              ];
            };
          };
        };
      };

      hooksActivation = mkActivation {
        programs.antigravity-cli = {
          enable = true;
          package = null;
          nativeHooks = {
            hooks.PostToolUse = [
              {
                matcher = "run_shell_command";
                hooks = [
                  {
                    type = "command";
                    command = "/bin/true";
                  }
                ];
              }
            ];
          };
        };
      };

      mergeJsonSettingsChecks = import ./checks/merge-json-settings.nix {
        inherit pkgs lib;
      };

      templateMinimalFlake = import ../templates/minimal/flake.nix;
      templateFlakePartsFlake = import ../templates/flake-parts/flake.nix;

      # Template flakes reference github:jpe-nix/nix-agy; for evaluation the
      # input is substituted with this flake itself.
      templateInputs = {
        inherit (inputs)
          nixpkgs
          home-manager
          flake-parts
          ;
        nix-agy = self;
      };
    in
    {
      checks = {
        # (a) Default eval: Auto Mode on, everything else at upstream
        # defaults, passes the vendored schema.
        default-eval =
          pkgs.runCommand "agy-default-eval"
            {
              nativeBuildInputs = [
                pkgs.jq
                pkgs.check-jsonschema
              ];
            }
            ''
              set -euo pipefail
              settings_json=$(grep -o '/nix/store/[a-z0-9]*-agy-settings\.json' \
                ${defaultActivation}/activate | head -1)
              jq -e '."$schema" == "https://antigravity.google/schemas/v1/settings.json"' "$settings_json"
              jq -e '.agentMode == "auto"' "$settings_json"
              jq -e 'has("model") | not' "$settings_json"
              jq -e 'has("permissions") | not' "$settings_json"
              jq -e 'has("trustedWorkspaces") | not' "$settings_json"
              jq -e 'has("hooks") | not' "$settings_json"
              jq -e 'has("enableTelemetry") | not' "$settings_json"
              jq -e 'has("mcpServers") | not' "$settings_json"
              check-jsonschema --schemafile ${../schemas/settings.json} "$settings_json"
              # Activation wiring: merge runs, then deprecated keys strip.
              grep -q 'bin/merge-json-settings' ${defaultActivation}/activate
              grep -q 'bin/strip-deprecated-keys' ${defaultActivation}/activate
              echo ok > $out
            '';

        # (b) The validator is wired into activation only when
        # validateSettings.enable, after the merge and strip entries.
        validate-settings-wiring =
          pkgs.runCommand "agy-validate-settings-wiring"
            {
              nativeBuildInputs = [ pkgs.coreutils ];
            }
            ''
              set -euo pipefail
              activate=${validateActivation}/activate
              merge_line=$(grep -n 'bin/merge-json-settings' "$activate" | head -1 | cut -d: -f1)
              strip_line=$(grep -n 'bin/strip-deprecated-keys' "$activate" | head -1 | cut -d: -f1)
              validate_line=$(grep -n 'bin/validate-agy-settings' "$activate" | head -1 | cut -d: -f1)
              test "$merge_line" -lt "$strip_line"
              test "$strip_line" -lt "$validate_line"
              echo ok > $out
            '';

        # (c) Permission rules: valid action(target) rules render and pass
        # the vendored schema; a malformed rule fails evaluation.
        permission-rules-valid =
          pkgs.runCommand "agy-permission-rules-valid"
            {
              nativeBuildInputs = [
                pkgs.jq
                pkgs.check-jsonschema
              ];
            }
            ''
              set -euo pipefail
              settings_json=$(grep -o '/nix/store/[a-z0-9]*-agy-settings\.json' \
                ${permissionsActivation}/activate | head -1)
              jq -e '.permissions.allow == ["command(git status)", "read_file(/fixtures/example)"]' "$settings_json"
              jq -e '.permissions.ask == [] and .permissions.deny == []' "$settings_json"
              check-jsonschema --schemafile ${../schemas/settings.json} "$settings_json"
              echo ok > $out
            '';

        permission-rules-reject-malformed =
          assert lib.assertMsg (
            !malformedPermissionEvaluates
          ) "a malformed permission rule evaluated cleanly; the action(target) pattern check did not fire";
          pkgs.runCommand "agy-permission-rules-reject-malformed" { } "echo ok > $out";

        # (d) mcp_config.json uses serverUrl, never httpUrl.
        mcp-serverurl =
          pkgs.runCommand "agy-mcp-serverurl"
            {
              nativeBuildInputs = [ pkgs.jq ];
            }
            ''
              set -euo pipefail
              mcp_json=$(grep -o '/nix/store/[a-z0-9]*-agy-mcp-config\.json' \
                ${mcpActivation}/activate | head -1)
              jq -e '.mcpServers.remote.serverUrl == "https://mcp.example.test/sse"' "$mcp_json"
              jq -e '.mcpServers.remote | has("httpUrl") | not' "$mcp_json"
              jq -e '.mcpServers.local.command == "npx"' "$mcp_json"
              echo ok > $out
            '';

        # (e) nativeHooks lands under nativeConfigDir and the CLI is
        # pointed there via ANTIGRAVITY_CLI_CONFIG_DIR.
        native-hooks-contract =
          pkgs.runCommand "agy-native-hooks-contract"
            {
              nativeBuildInputs = [ pkgs.jq ];
            }
            ''
              set -euo pipefail
              hooks_json=${hooksActivation}/home-files/.gemini/config/hooks.json
              jq -e '.hooks.PostToolUse[0].matcher == "run_shell_command"' "$hooks_json"
              jq -e '.hooks.PostToolUse[0].hooks[0].command == "/bin/true"' "$hooks_json"
              grep -q 'ANTIGRAVITY_CLI_CONFIG_DIR="/tmp/ci-tester-home/.gemini/config"' \
                ${hooksActivation}/home-path/etc/profile.d/hm-session-vars.sh
              echo ok > $out
            '';

        # (f) mkLauncher.
        launcher = import ../checks/launcher.nix {
          inherit pkgs;
          inherit (self.lib) mkLauncher;
        };

        # (g) Both templates evaluate against this flake as the
        # nix-agy input.
        template-minimal-evaluates =
          assert lib.assertMsg (builtins.seq
            (templateMinimalFlake.outputs {
              inherit (templateInputs)
                nixpkgs
                home-manager
                nix-agy
                ;
            }).homeConfigurations."you".activationPackage.drvPath
            true
          ) "templates/minimal failed to evaluate";
          pkgs.runCommand "agy-template-minimal-evaluates" { } "echo ok > $out";

        template-flake-parts-evaluates =
          assert lib.assertMsg (builtins.seq
            (templateFlakePartsFlake.outputs templateInputs).homeConfigurations."you".activationPackage.drvPath
            true
          ) "templates/flake-parts failed to evaluate";
          pkgs.runCommand "agy-template-flake-parts-evaluates" { } "echo ok > $out";
      }
      // mergeJsonSettingsChecks;
    };
}
