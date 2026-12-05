{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
  settingsPolicy = import ../lib/settings-policy.nix;

  excludedSettings = [
    "agents"
    "context"
    "enableTelemetry"
    "experimental"
    "general"
    "hooks"
    "mcpServers"
    "policyPaths"
    "security"
    "tools"
  ];

  prune =
    value:
    if builtins.isAttrs value then
      lib.filterAttrs (_: item: item != null && item != "" && item != [ ] && item != { }) (
        lib.mapAttrs (_: prune) value
      )
    else if builtins.isList value then
      map prune value
    else
      value;

  generatedSettings =
    prune (lib.filterAttrs (name: _: !(builtins.elem name excludedSettings)) cfg.settings)
    // {
      "$schema" = settingsPolicy.schemaUrl;
      inherit (cfg) agentMode;
    };

  settingsJson = pkgs.writeText "antigravity-cli-settings.json" (builtins.toJSON generatedSettings);
  settingsPath = "${config.home.homeDirectory}/${cfg.settingsDir}/settings.json";

  validator = import ../lib/validate-settings.nix {
    inherit pkgs;
    schemaFile = ../schemas/settings.json;
    inherit (settingsPolicy) forbiddenModelNames;
    validateSchema = cfg.validateSettings.enable;
  };
in
{
  imports = [
    ./core.nix
    ./options-settings.nix
  ];

  config = lib.mkMerge [
    {
      programs.antigravity-cli.generatedSettings = generatedSettings;
    }
    (lib.mkIf cfg.enable {
      home.activation.mergeAntigravitySettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        ${validator}/bin/validate-antigravity-settings ${lib.escapeShellArg (toString settingsJson)} ${lib.escapeShellArg settingsPath}
      '';
    })
  ];
}
