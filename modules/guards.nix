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
        command = "${guardScript}/bin/agy-agent-guard ${guardConfig}";
        timeout = 10;
      }
    ];
  };
in
{
  options.programs.antigravity-cli.guards = {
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
      default = [
        "gemini-3.6-flash"
        "gemini-3.7-flash"
        "gemini-3.8-flash"
        "flash"
        "gemini-4-hydrogen"
        "gemini-4-argon"
        "gemini-3.1-pro"
        "pro"
        "gemini-4-carbon"
        "gemini-4-neon"
        "claude-sonnet"
        "claude-opus"
      ];
      description = "Model tiers from least costly to most costly for guard comparisons.";
    };
  };

  config = lib.mkIf (cfg.enable && enabled) {
    programs.antigravity-cli.nativeHooks.agyAgentGuard = {
      enabled = lib.mkForce true;
      PreToolUse = lib.mkAfter [ guardHook ];
    };
  };
}
