{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;

  normalizeServer =
    server:
    if builtins.isAttrs server then
      let
        withoutHttpUrl = lib.removeAttrs server [ "httpUrl" ];
      in
      lib.filterAttrs (_: value: value != null && value != [ ] && value != { }) (
        withoutHttpUrl
        // lib.optionalAttrs (server ? httpUrl && !(server ? serverUrl)) {
          serverUrl = server.httpUrl;
        }
      )
    else
      server;

  normalizedServers = lib.mapAttrs (_: normalizeServer) cfg.mcpServers;
  generatedMcpConfig = lib.optionalAttrs (normalizedServers != { }) {
    mcpServers = normalizedServers;
  };
  mcpConfigJson = pkgs.writeText "antigravity-cli-mcp-config.json" (
    builtins.toJSON generatedMcpConfig
  );
  mcpConfigPath = "${config.home.homeDirectory}/${cfg.nativeConfigDir}/mcp_config.json";
in
{
  imports = [ ./hooks.nix ];

  options.programs.antigravity-cli = {
    mcpServers = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "MCP server definitions written to mcp_config.json.";
    };

    generatedMcpConfig = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      readOnly = true;
      internal = true;
      description = "Normalized MCP configuration rendered by this module.";
    };
  };

  config = lib.mkMerge [
    {
      programs.antigravity-cli.generatedMcpConfig = generatedMcpConfig;
    }
    (lib.mkIf (cfg.enable && generatedMcpConfig != { }) {
      home.activation.mergeAntigravityMcp = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        export PATH="${pkgs.jq}/bin:$PATH"
        target=${lib.escapeShellArg mcpConfigPath}
        target_dir=$(dirname "$target")
        mkdir -p "$target_dir"

        if [[ -L "$target" ]]; then
          rm "$target"
        fi

        if [[ -f "$target" ]]; then
          if ! jq -e 'type == "object"' "$target" >/dev/null 2>&1; then
            echo "WARN: replacing invalid Antigravity MCP configuration: $target" >&2
            existing='{}'
          elif ! existing=$(jq 'del(.mcpServers)' "$target" 2>/dev/null); then
            echo "WARN: replacing invalid Antigravity MCP configuration: $target" >&2
            existing='{}'
          fi
          merged=$(jq -s '.[0] * .[1]' - ${lib.escapeShellArg (toString mcpConfigJson)} <<< "$existing")
          printf '%s\n' "$merged" > "$target.tmp"
          mv "$target.tmp" "$target"
        else
          cp ${lib.escapeShellArg (toString mcpConfigJson)} "$target"
        fi

        chmod 600 "$target"
      '';
    })
  ];
}
