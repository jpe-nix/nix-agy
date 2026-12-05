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
  # `~/${settingsDir}/...` in the option descriptions below is the default
  # `programs.antigravity-cli.settingsDir` (`.gemini/antigravity-cli`);
  # deployed paths follow whatever the caller sets it to.
  options.programs.antigravity-cli = {
    enable = lib.mkEnableOption "the Antigravity CLI (agy)";

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = pkgs.antigravity-cli or null;
      defaultText = lib.literalExpression "pkgs.antigravity-cli or null";
      description = ''
        The Antigravity CLI package. Set to `null` to skip installing the
        binary (useful when the CLI is installed by another channel). The
        package in nixpkgs has an unfree license; to use it, allow it via
        `nixpkgs.config.allowUnfreePredicate` or supply your own build.
      '';
    };

    binaryPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Path to an existing `agy` executable, for building launchers with
        `lib.mkLauncher`. Set instead of `package` when the binary is
        managed outside Nix; leaving both null configures the CLI without
        touching how it is installed.
      '';
    };

    agentMode = lib.mkOption {
      type = lib.types.enum [
        "auto"
        ""
        "accept-edits"
        "plan"
      ];
      default = "auto";
      description = ''
        Agent autonomy mode, written to `agentMode` in settings.json.

        "auto" is the default and the posture this module is built around:
        Auto mode proceeds with actions under policy and the terminal
        sandbox instead of waiting on a prompt. Upstream has started new
        sessions in Auto since v1.5.7. The empty string selects the classic
        default mode, "accept-edits" auto-approves file edits, and "plan"
        asks the agent to plan before acting.
      '';
    };

    settingsDir = lib.mkOption {
      type = lib.types.str;
      default = ".gemini/antigravity-cli";
      description = ''
        Home-relative directory for settings.json and keybindings.json.
        This is the CLI's own default; overriding it requires launching
        `agy` with a matching config location, so leave it set unless you
        know otherwise.
      '';
    };

    validateSettings.enable = lib.mkEnableOption ''
      settings.json validation after the activation merge (schema check
      against the vendored schema, model policy, and legacy-drift repair)
    '';
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.optionals (cfg.package != null) [ cfg.package ];
  };
}
