# Entry point for the homeModules.default flake output: composes every
# programs.antigravity-cli module.
{
  # home-manager ships its own programs/antigravity-cli.nix whose option
  # shapes (plain JSON attrs for `settings` and `mcpServers`) cannot merge
  # with the typed options declared here. This module supersedes the
  # upstream one — shadow it.
  disabledModules = [ "programs/antigravity-cli.nix" ];

  imports = [
    ./core.nix
    ./options-settings.nix
    ./settings.nix
    ./mcp.nix
    ./hooks.nix
    ./keybindings.nix
  ];
}
