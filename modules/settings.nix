# Antigravity CLI settings.json generation and activation-time merge.
#
# settings.json is NOT a read-only symlink — agy writes auth tokens and
# runtime state to it, and strips keys equal to upstream defaults when it
# saves. The Nix-rendered file is merged into the runtime file after
# writeBoundary (runtime-only keys survive, Nix wins on conflicts), then the
# schema-deprecated keys are stripped from the result.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
  homeDir = config.home.homeDirectory;
  settingsPolicy = import ../lib/settings-policy.nix { };

  # Keys never emitted, even when set: `agentMode` lives in its own core
  # option, `hooks`/`enableTelemetry` are schema-deprecated, and the rest
  # are gemini-cli leftovers the CLI ignores (mcpServers has its own module
  # and file).
  droppedKeys = [
    "agentMode"
    "hooks"
    "enableTelemetry"
    "general"
    "policyPaths"
    "tools"
    "security"
    "experimental"
    "agents"
    "context"
    "mcpServers"
  ];

  # Drop nulls recursively (unset submodule sub-options must not render as
  # JSON null), then drop empty lists/attrsets at the top level (an unset
  # list/attrset option means "use the upstream default" = omit).
  settings =
    lib.filterAttrs (_: v: v != [ ] && v != { }) (
      lib.filterAttrsRecursive (_: v: v != null) (builtins.removeAttrs cfg.settings droppedKeys)
    )
    // {
      "$schema" = settingsPolicy.schemaUrl;
      agentMode = cfg.agentMode;
    };

  settingsJson =
    pkgs.runCommand "agy-settings.json"
      {
        nativeBuildInputs = [ pkgs.jq ];
        json = builtins.toJSON settings;
        passAsFile = [ "json" ];
      }
      ''
        jq '.' "$jsonPath" > $out
      '';

  mergeJsonSettings = pkgs.writeShellApplication {
    name = "merge-json-settings";
    runtimeInputs = [ pkgs.jq ];
    text = builtins.readFile ./scripts/merge-json-settings.sh;
  };

  stripDeprecatedKeys = pkgs.writeShellApplication {
    name = "strip-deprecated-keys";
    runtimeInputs = [ pkgs.jq ];
    text = builtins.readFile ./scripts/strip-deprecated-keys.sh;
  };

  validator = import ../lib/validate-settings.nix {
    inherit pkgs;
    schemaFile = ../schemas/settings.json;
    forbiddenModelNames = settingsPolicy.forbiddenModelNames;
    validateSchema = true;
  };
in
{
  config = lib.mkMerge [
    # Set unconditionally so module evaluation succeeds even when
    # programs.antigravity-cli.enable = false.
    {
      programs.antigravity-cli.generatedSettings = settings;
    }

    (lib.mkIf cfg.enable {
      home.activation.mergeAntigravitySettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        $DRY_RUN_CMD ${mergeJsonSettings}/bin/merge-json-settings \
          "${settingsJson}" \
          "${homeDir}/${cfg.settingsDir}/settings.json"
        $DRY_RUN_CMD ${stripDeprecatedKeys}/bin/strip-deprecated-keys \
          "${homeDir}/${cfg.settingsDir}/settings.json"
      '';
    })

    (lib.mkIf (cfg.enable && cfg.validateSettings.enable) {
      # Runs after the merge so it validates the actual deployed file, not
      # just the Nix-generated baseline.
      home.activation.validateAntigravitySettings =
        lib.hm.dag.entryAfter [ "mergeAntigravitySettings" ]
          ''
            $DRY_RUN_CMD ${validator}/bin/validate-agy-settings \
              "${homeDir}/${cfg.settingsDir}/settings.json" \
              "${settingsJson}"
          '';
    })
  ];
}
