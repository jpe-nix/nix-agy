{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
in
{
  # Home Manager and this flake declare incompatible settings option types.
  disabledModules = [ "programs/antigravity-cli.nix" ];

  options.programs.antigravity-cli = {
    enable = lib.mkEnableOption "Antigravity CLI configuration";

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = pkgs.antigravity-cli or null;
      description = "Antigravity CLI package to install. Null leaves installation to the host.";
    };

    binaryPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional path to an agy binary managed outside Home Manager.";
    };

    agentMode = lib.mkOption {
      type = lib.types.enum [
        "auto"
        ""
        "accept-edits"
        "plan"
      ];
      default = "auto";
      description = "Execution mode written to settings.json. Auto matches the upstream default.";
    };

    settingsDir = lib.mkOption {
      type = lib.types.str;
      default = ".gemini/antigravity-cli";
      description = "Home-relative directory for Antigravity CLI settings and keybindings.";
    };

    validateSettings.enable = lib.mkEnableOption "Antigravity CLI settings schema validation";
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.optional (cfg.package != null) cfg.package;
  };
}
