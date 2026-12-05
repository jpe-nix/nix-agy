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

  options.programs.antigravity-cli.keybindings = lib.mkOption {
    type = lib.types.attrsOf (lib.types.listOf lib.types.str);
    default = { };
    description = "Keybindings written to keybindings.json.";
  };

  config = lib.mkIf (cfg.enable && cfg.keybindings != { }) {
    home.file."${cfg.settingsDir}/keybindings.json".source =
      jsonFormat.generate "antigravity-cli-keybindings.json" cfg.keybindings;
  };
}
