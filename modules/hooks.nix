# Native Antigravity CLI hooks: hooks.json under the native config dir.
#
# OPTION NAMES ARE A CONTRACT: `nativeConfigDir` and `nativeHooks` are read
# by downstream repositories (`nativeConfigDir or ".gemini/config"`). Do not
# rename these options and do not add a separate `configDir`/`hooks` pair —
# `settings.hooks` is deprecated upstream, which is why the CLI looks for
# native hooks in this separate config directory instead.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
  json = pkgs.formats.json { };
in
{
  options.programs.antigravity-cli = {
    nativeConfigDir = lib.mkOption {
      type = lib.types.str;
      default = ".gemini/config";
      description = "Home-relative directory for native Antigravity CLI hooks.";
    };

    nativeHooks = lib.mkOption {
      inherit (json) type;
      default = { };
      description = ''
        Named native hook blocks rendered to
        `~/${cfg.nativeConfigDir}/hooks.json`. When set, `ANTIGRAVITY_CLI_CONFIG_DIR`
        is exported so the CLI finds the directory.
      '';
    };
  };

  config = lib.mkIf (cfg.enable && cfg.nativeHooks != { }) {
    home.file."${cfg.nativeConfigDir}/hooks.json".source =
      json.generate "antigravity-cli-hooks.json" cfg.nativeHooks;

    home.sessionVariables.ANTIGRAVITY_CLI_CONFIG_DIR = "${config.home.homeDirectory}/${cfg.nativeConfigDir}";
  };
}
