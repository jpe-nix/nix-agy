# MCP server configuration for Antigravity CLI (agy).
#
# agy reads MCP servers from `~/.gemini/config/mcp_config.json`, not from
# settings.json like gemini-cli did. Remote servers use `serverUrl`; the
# gemini-cli key name `httpUrl` is accepted on input and normalized on
# render, so server definitions can move between the two CLIs.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
  homeDir = config.home.homeDirectory;

  normalizeServer =
    server:
    if server ? httpUrl then
      builtins.removeAttrs server [ "httpUrl" ] // { serverUrl = server.httpUrl; }
    else
      server;

  mcpConfig = {
    mcpServers = lib.mapAttrs (_: normalizeServer) cfg.mcpServers;
  };

  mcpConfigJson =
    pkgs.runCommand "agy-mcp-config.json"
      {
        nativeBuildInputs = [ pkgs.jq ];
        json = builtins.toJSON mcpConfig;
        passAsFile = [ "json" ];
      }
      ''
        jq '.' "$jsonPath" > $out
      '';

  mergeJsonSettings = pkgs.writeShellApplication {
    name = "merge-json-settings";
    runtimeInputs = [ pkgs.jq ];
    text = builtins.readFile ./scripts/merge-json-settings.sh;
  };
in
{
  options.programs.antigravity-cli = {
    mcpServers = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = ''
        MCP server definitions written to
        `~/${cfg.nativeConfigDir}/mcp_config.json` under `mcpServers`.
        Remote servers use `serverUrl`; a gemini-style `httpUrl` key is
        normalized to `serverUrl` on render. Removing a server from this
        attrset removes it from the merged file on the next activation.
      '';
    };

    generatedMcpConfig = lib.mkOption {
      type = lib.types.raw;
      readOnly = true;
      visible = false;
      description = "The mcp_config.json contents this module generates.";
    };
  };

  config = lib.mkMerge [
    # Set unconditionally so module evaluation succeeds even when
    # programs.antigravity-cli.enable = false.
    {
      programs.antigravity-cli.generatedMcpConfig = mcpConfig;
    }

    # The merge script strips `.mcpServers` from the runtime file before
    # merging, so a server removed from Nix does not persist.
    (lib.mkIf (cfg.enable && cfg.mcpServers != { }) {
      home.activation.mergeAntigravityMcpConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        $DRY_RUN_CMD ${mergeJsonSettings}/bin/merge-json-settings \
          "${mcpConfigJson}" \
          "${homeDir}/${cfg.nativeConfigDir}/mcp_config.json"
      '';
    })
  ];
}
