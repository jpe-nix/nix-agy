{
  inputs,
  lib,
  pkgs,
  self,
}:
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
  explicitHome = homeManagerConfiguration [
    (_: {
      programs.antigravity-cli = {
        guards = {
          allowedModel = "allowed-tier-model-high";
          modelRanks = [
            "lower-tier-model"
            "allowed-tier-model"
            "higher-tier-model"
            "top-tier-model"
          ];
          swarmPolicy = "explicit-command-only";
          preventModelEscalation = true;
        };
        nativeHooks = {
          ExistingHook.SessionStart = [ { name = "preserved"; } ];
        };
      };
    })
  ];
  noEscalationHome = homeManagerConfiguration [
    (_: {
      programs.antigravity-cli.guards = {
        allowedModel = "allowed-tier-model-high";
        swarmPolicy = "explicit-command-only";
        preventModelEscalation = false;
      };
    })
  ];
  unsetAllowedModelHome = homeManagerConfiguration [
    (_: {
      programs.antigravity-cli.guards = {
        swarmPolicy = "explicit-command-only";
        preventModelEscalation = false;
      };
    })
  ];
  deniedSwarmHome = homeManagerConfiguration [
    (_: {
      programs.antigravity-cli.guards.swarmPolicy = "deny";
    })
  ];

  explicitHooks = explicitHome.config.home.file.".gemini/config/hooks.json".source;
  noEscalationHooks = noEscalationHome.config.home.file.".gemini/config/hooks.json".source;
  unsetAllowedModelHooks = unsetAllowedModelHome.config.home.file.".gemini/config/hooks.json".source;
  deniedSwarmHooks = deniedSwarmHome.config.home.file.".gemini/config/hooks.json".source;

  transcript = pkgs.writeText "nix-agy-agent-guard-transcript.jsonl" ''
    ${builtins.toJSON {
      type = "USER_INPUT";
      content = {
        request = "/swarm add tests";
      };
    }}
    ${builtins.toJSON {
      type = "ASSISTANT_MESSAGE";
      content = "Earlier unrelated assistant text.";
    }}
  '';

  payload =
    args:
    {
      toolCall = {
        id = "fixture";
        inherit (args) name;
        args = args.arguments or { };
      };
    }
    // lib.optionalAttrs (args ? model) { modelName = args.model; }
    // lib.optionalAttrs (args ? lastUserInput) { inherit (args) lastUserInput; }
    // lib.optionalAttrs (args ? transcriptPath) { inherit (args) transcriptPath; };

  fixture =
    name: value:
    pkgs.writeText "nix-agy-agent-guard-${name}.json" (
      if builtins.isString value then value else builtins.toJSON value
    );

  mkFixture = name: expected: arguments: {
    inherit name expected;
    path = fixture name (payload arguments);
    command =
      arguments.hook
        or (if (arguments ? policy && arguments.policy == "deny") then "deny" else "explicit");
  };

  fixtures = [
    (mkFixture "swarm-without-request" "deny" {
      name = "swarm";
      model = "allowed-tier-model-high";
      lastUserInput = "Please split this task among agents.";
      arguments = { };
    })
    (mkFixture "teamwork-without-request" "deny" {
      name = "teamwork";
      model = "allowed-tier-model-high";
      lastUserInput = "Please start parallel workers.";
      arguments = { };
    })
    (mkFixture "teamwork-explicit-request" "allow" {
      name = "teamwork";
      model = "allowed-tier-model-high";
      lastUserInput = "/teamwork plan this migration";
      arguments = { };
    })
    (mkFixture "swarm-last-user-request" "allow" {
      name = "swarm";
      model = "allowed-tier-model-high";
      lastUserInput = "<USER_REQUEST>  /swarm add tests";
      arguments = { };
    })
    (mkFixture "swarm-transcript-request" "allow" {
      name = "swarm";
      model = "allowed-tier-model-high";
      lastUserInput = "Continue working on the tests.";
      transcriptPath = toString transcript;
      arguments = { };
    })
    (mkFixture "swarm-higher-tier-escalation" "deny" {
      name = "swarm";
      model = "allowed-tier-model-high";
      lastUserInput = "/swarm add tests";
      arguments = {
        model = "higher-tier-model-medium";
      };
    })
    (mkFixture "swarm-no-model" "allow" {
      name = "swarm";
      model = "allowed-tier-model-high";
      lastUserInput = "/swarm add tests";
      arguments = { };
    })
    (mkFixture "swarm-lower-tier-model" "allow" {
      name = "swarm";
      model = "allowed-tier-model-high";
      lastUserInput = "/swarm add tests";
      arguments = {
        model = "lower-tier-model-medium";
      };
    })
    (mkFixture "subagent-higher-tier" "deny" {
      name = "invoke_subagent";
      model = "allowed-tier-model-high";
      arguments = {
        model = "higher-tier-model";
      };
    })
    (mkFixture "subagent-inherit" "allow" {
      name = "invoke_subagent";
      model = "allowed-tier-model-high";
      arguments = {
        model = "inherit";
      };
    })
    (mkFixture "subagent-lower-tier" "allow" {
      name = "invoke_subagent";
      model = "allowed-tier-model-high";
      arguments = {
        model = "lower-tier-model";
      };
    })
    (mkFixture "subagent-higher-tier-xhigh" "deny" {
      name = "invoke_subagent";
      model = "allowed-tier-model-high";
      arguments = {
        model = "higher-tier-model-xhigh";
      };
    })
    (mkFixture "subagent-prompt-names-tools" "allow" {
      name = "invoke_subagent";
      model = "allowed-tier-model-high";
      arguments = {
        model = "inherit";
        prompt = "Update the unrelated tool settings files.";
      };
    })
    (mkFixture "subagent-higher-tier-max" "deny" {
      name = "invoke_subagent";
      model = "allowed-tier-model-high";
      arguments = {
        model = "higher-tier-model-max";
      };
    })
    (mkFixture "higher-tier-caller-top-tier-worker" "deny" {
      name = "invoke_subagent";
      model = "higher-tier-model-medium";
      arguments = {
        model = "top-tier-model-medium";
      };
    })
    (mkFixture "workflow-higher-tier" "deny" {
      name = "run_workflow";
      model = "allowed-tier-model-high";
      arguments = {
        script = ''agent("worker", model="higher-tier-model")'';
      };
    })
    (mkFixture "workflow-top-tier" "deny" {
      name = "run_workflow";
      model = "allowed-tier-model-high";
      arguments = {
        script = "agent(model='higher-tier-model')";
      };
    })
    (mkFixture "agy-without-model" "deny" {
      name = "run_command";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "agy -p \"x\"";
    })
    (mkFixture "agy-shell-wrapper-without-model" "deny" {
      name = "run_command";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "bash -c \"cd project; agy -p x\"";
    })
    (mkFixture "agy-other-tier-model" "deny" {
      name = "run_command";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "agy --model other-tier-model-high -p x";
    })
    (mkFixture "agy-another-tier-model" "deny" {
      name = "run_command";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "agy --model other-tier-model-medium -p x";
    })
    (mkFixture "agy-allowed-tier-model" "allow" {
      name = "run_command";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "agy --model allowed-tier-model-high -p x";
    })
    (mkFixture "agy-other-model-no-escalation" "deny" {
      name = "run_command";
      hook = "noEscalation";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "agy --model other-tier-model-high -p x";
    })
    (mkFixture "agy-unset-allowed-model-no-escalation" "deny" {
      name = "run_command";
      hook = "unsetAllowedModel";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "agy --model allowed-tier-model-high -p x";
    })
    (mkFixture "agy-allowed-model-no-escalation" "allow" {
      name = "run_command";
      hook = "noEscalation";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "agy --model allowed-tier-model-high -p x";
    })
    (mkFixture "agy-short-model-flag" "deny" {
      name = "run_command";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "exec agy -m other-tier-model-medium -p x";
    })
    (mkFixture "ordinary-command" "allow" {
      name = "run_command";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "ls -la";
    })
    (mkFixture "agy-as-argument" "allow" {
      name = "run_command";
      model = "allowed-tier-model-high";
      arguments.CommandLine = "echo agy";
    })
    (mkFixture "unknown-caller" "deny" {
      name = "invoke_subagent";
      model = "unranked-caller-model";
      arguments = { };
    })
    (mkFixture "missing-caller-model" "deny" {
      name = "invoke_subagent";
      arguments = { };
    })
    {
      name = "garbage-run-command";
      expected = "ask";
      path = fixture "garbage-run-command" "not json";
      command = "explicit";
    }
    (mkFixture "swarm-policy-deny" "deny" {
      name = "swarm";
      model = "allowed-tier-model-high";
      lastUserInput = "/swarm add tests";
      arguments = { };
      policy = "deny";
    })
  ];

  fixtureCommands = lib.concatMapStringsSep "\n" (
    test:
    ''run_case "''$${test.command}_command" ${lib.escapeShellArg test.name} ${lib.escapeShellArg test.expected} ${lib.escapeShellArg (toString test.path)}''
  ) fixtures;
in
assert defaultHome.config.programs.antigravity-cli.guards.swarmPolicy == "allow";
assert defaultHome.config.programs.antigravity-cli.guards.allowedModel == null;
assert defaultHome.config.programs.antigravity-cli.guards.modelRanks == [ ];
assert !defaultHome.config.programs.antigravity-cli.guards.preventModelEscalation;
assert defaultHome.config.programs.antigravity-cli.nativeHooks == { };
assert !(defaultHome.config.programs.antigravity-cli.nativeHooks ? agyAgentGuard);
pkgs.runCommand "nix-agy-agent-guard"
  {
    nativeBuildInputs = [ pkgs.jq ];
  }
  ''
    set -euo pipefail

    jq -e '
      .ExistingHook.SessionStart[0].name == "preserved" and
      .agyAgentGuard.enabled == true and
      .agyAgentGuard.PreToolUse[0].matcher == "^(swarm|teamwork|invoke_subagent|define_subagent|run_workflow|run_command)$"
    ' ${explicitHooks}

    explicit_command=$(jq -r '.agyAgentGuard.PreToolUse[0].hooks[0].command' ${explicitHooks})
    noEscalation_command=$(jq -r '.agyAgentGuard.PreToolUse[0].hooks[0].command' ${noEscalationHooks})
    unsetAllowedModel_command=$(jq -r '.agyAgentGuard.PreToolUse[0].hooks[0].command' ${unsetAllowedModelHooks})
    deny_command=$(jq -r '.agyAgentGuard.PreToolUse[0].hooks[0].command' ${deniedSwarmHooks})

    run_case() {
      hook_command="$1"
      name="$2"
      expected="$3"
      input_file="$4"
      result_file="$TMPDIR/$name-result.json"

      eval "$hook_command" < "$input_file" > "$result_file"
      actual=$(jq -r '.decision' "$result_file")
      if [[ "$actual" != "$expected" ]]; then
        echo "$name expected $expected, got $actual" >&2
        cat "$result_file" >&2
        exit 1
      fi
    }

    ${fixtureCommands}

    touch "$out"
  ''
