{ self, ... }:
let
  homeModules = {
    default = ../modules/default.nix;
    antigravity-cli = ../modules/default.nix;
    core = ../modules/core.nix;
    settings = ../modules/settings.nix;
    mcp = ../modules/mcp.nix;
    hooks = ../modules/hooks.nix;
    keybindings = ../modules/keybindings.nix;
  };
in
{
  flake.homeModules = homeModules;
  flake.homeManagerModules = self.homeModules;
}
