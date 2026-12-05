{
  self,
  ...
}:
let
  wrap =
    path:
    { ... }:
    {
      imports = [ path ];
    };
in
{
  flake.homeModules = {
    default = wrap ../modules/default.nix;
    antigravity-cli = wrap ../modules/default.nix;
    core = wrap ../modules/core.nix;
    settings = wrap ../modules/settings.nix;
    mcp = wrap ../modules/mcp.nix;
    hooks = wrap ../modules/hooks.nix;
    keybindings = wrap ../modules/keybindings.nix;
  };

  flake.homeManagerModules = self.homeModules;
}
