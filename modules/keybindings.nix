# Keybindings for Antigravity CLI (agy).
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
  options.programs.antigravity-cli.keybindings = lib.mkOption {
    type = lib.types.attrsOf (lib.types.listOf lib.types.str);
    default = { };
    description = ''
      Key chord lists written to `~/${cfg.settingsDir}/keybindings.json`,
      keyed by action name (open the file with /keybindings in the CLI for
      the available actions). Left empty, the file is not written and the
      CLI uses its built-in bindings.
    '';
  };

  config = lib.mkIf (cfg.enable && cfg.keybindings != { }) {
    home.file."${cfg.settingsDir}/keybindings.json".source =
      json.generate "antigravity-cli-keybindings.json" cfg.keybindings;
  };
}
