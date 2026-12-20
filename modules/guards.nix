{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
  guardCfg = cfg.guards;
  enabled = guardCfg.swarmPolicy != "allow" || guardCfg.preventModelEscalation;
  allowedModelEnv =
    if guardCfg.allowedModel == null then
      ""
    else
      "AGY_ALLOWED_MODEL=${lib.escapeShellArg guardCfg.allowedModel} ";
  guardScript = pkgs.writeShellApplication {
    name = "agy-agent-guard";
    runtimeInputs = [ pkgs.jq ];
    text = builtins.readFile ../scripts/agent-guard.sh;
  };
  guardConfig = pkgs.writeText "nix-agy-agent-guard-policy.json" (
    builtins.toJSON {
      inherit (guardCfg)
        modelRanks
        preventModelEscalation
        swarmPolicy
        ;
    }
  );
  guardHook = {
    matcher = "^(swarm|teamwork|invoke_subagent|define_subagent|run_workflow|run_command)$";
    hooks = [
      {
        type = "command";
        command = "${allowedModelEnv}${guardScript}/bin/agy-agent-guard ${guardConfig}";
        timeout = 10;
      }
    ];
  };
in
{
  options.programs.antigravity-cli.guards = {
    allowedModel = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Exact model ID allowed for agy shell launches, supplied by the consuming flake.";
    };

    swarmPolicy = lib.mkOption {
      type = lib.types.enum [
        "allow"
        "explicit-command-only"
        "deny"
      ];
      default = "allow";
      description = "Policy for Antigravity swarm and teamwork launches.";
    };

    preventModelEscalation = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Prevent calls from launching models ranked above the calling model.";
    };

    modelRanks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Model tiers from least costly to most costly for guard comparisons, supplied by the consuming flake.";
    };
  };

  config = lib.mkIf (cfg.enable && enabled) {
    programs.antigravity-cli.nativeHooks.agyAgentGuard = {
      enabled = lib.mkForce true;
      PreToolUse = lib.mkAfter [ guardHook ];
    };
  };
}
