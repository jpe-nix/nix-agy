{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
  jsonFormat = pkgs.formats.json { };
in
{
  imports = [ ./core.nix ];

  options.programs.antigravity-cli = {
    nativeConfigDir = lib.mkOption {
      type = lib.types.str;
      default = ".gemini/config";
      description = "Home-relative directory for Antigravity CLI native configuration.";
    };

    nativeHooks = lib.mkOption {
      inherit (jsonFormat) type;
      default = { };
      description = "Native hook definitions rendered to hooks.json.";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.nativeHooks != { }) {
    home.file."${cfg.nativeConfigDir}/hooks.json".source =
      jsonFormat.generate "antigravity-cli-hooks.json" cfg.nativeHooks;

    home.sessionVariables.ANTIGRAVITY_CLI_CONFIG_DIR = "${config.home.homeDirectory}/${cfg.nativeConfigDir}";
  };
}
