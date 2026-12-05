{ config, lib, ... }:
let
  inherit (lib) mkOption types;
  cfg = config.programs.antigravity-cli;

  nullable =
    type:
    mkOption {
      type = types.nullOr type;
      default = null;
    };

  objectType =
    options:
    types.submodule {
      freeformType = types.attrsOf types.anything;
      inherit options;
    };

  customModelsConfigType = objectType {
    customModels = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      description = "Custom model definitions keyed by the name used by Antigravity CLI.";
    };
  };

  gcpType = objectType {
    project = nullable types.str;
    location = nullable (
      types.enum [
        "global"
        "us"
        "eu"
      ]
    );
  };

  permissionsType = types.submodule {
    options = {
      allow = mkOption {
        type = types.listOf types.str;
        default = [ ];
      };
      ask = mkOption {
        type = types.listOf types.str;
        default = [ ];
      };
      deny = mkOption {
        type = types.listOf types.str;
        default = [ ];
      };
    };
  };

  sandboxProxyHttpType = objectType {
    address = nullable types.str;
    certFile = nullable types.str;
    username = nullable types.str;
    password = nullable types.str;
  };

  sandboxProxyType = objectType {
    http = mkOption {
      type = sandboxProxyHttpType;
      default = { };
    };
  };

  statusLineType = objectType {
    type = nullable (types.enum [ "command" ]);
    command = nullable types.str;
    padding = nullable types.int;
    enabled = nullable types.bool;
    stack_with_default = nullable types.bool;
  };

  titleType = objectType {
    type = nullable (types.enum [ "command" ]);
    command = nullable types.str;
    enabled = nullable types.bool;
  };

  permissionRules = lib.concatMap (name: cfg.settings.permissions.${name}) [
    "allow"
    "ask"
    "deny"
  ];

  permissionRulePattern = "^(command|read_file|write_file|read_url|execute_url|mcp|unsandboxed)\\(.*\\)$";
in
{
  options.programs.antigravity-cli = {
    settings = mkOption {
      type = objectType {
        allowNonWorkspaceAccess = nullable types.bool;
        altScreenMode = nullable (
          types.enum [
            "default"
            "always"
            "never"
          ]
        );
        artifactReviewPolicy = nullable (
          types.enum [
            "asks-for-review"
            "agent-decides"
            "always-proceed"
          ]
        );
        clearScrollbackOnResize = nullable types.bool;
        colorScheme = nullable (
          types.enum [
            "terminal"
            "light"
            "solarized light"
            "colorblind-friendly light"
            "dark"
            "solarized dark"
            "colorblind-friendly dark"
            "tokyo night"
          ]
        );
        copyOnSelect = nullable types.bool;
        customModelsConfig = mkOption {
          type = customModelsConfigType;
          default = { };
        };
        disableSlashCommands = nullable types.bool;
        editor = nullable types.str;
        editorMode = nullable (
          types.enum [
            "default"
            "vim"
          ]
        );
        enableTelemetry = nullable types.anything;
        enableTerminalSandbox = nullable types.bool;
        gcp = mkOption {
          type = gcpType;
          default = { };
        };
        hideActiveItems = nullable types.bool;
        historySize = nullable types.int;
        hooks = nullable types.anything;
        model = nullable types.str;
        modelProvider = nullable (
          types.enum [
            ""
            "gemini"
          ]
        );
        notifications = nullable types.bool;
        permissions = mkOption {
          type = permissionsType;
          default = { };
        };
        pickerGrouping = nullable (
          types.enum [
            "none"
            "grouped"
          ]
        );
        queuedMessages = nullable (
          types.enum [
            "queue"
            "send-immediately"
          ]
        );
        runningLightSpeed = nullable (
          types.enum [
            "fast"
            "medium"
            "slow"
            "off"
          ]
        );
        sandboxProxy = mkOption {
          type = sandboxProxyType;
          default = { };
        };
        showFeedbackSurvey = nullable types.bool;
        showTips = nullable types.bool;
        statusLine = nullable (types.either statusLineType types.bool);
        title = nullable (types.either titleType types.bool);
        toolPermission = nullable (
          types.enum [
            "request-review"
            "proceed-in-sandbox"
            "always-proceed"
            "strict"
          ]
        );
        trustedWorkspaces = mkOption {
          type = types.listOf types.str;
          default = [ ];
        };
        useG1Credits = nullable types.bool;
        useTerminalCursor = nullable types.bool;
        verbosity = nullable (
          types.enum [
            "high"
            "medium"
            "low"
          ]
        );
        vimInsertFirst = nullable types.bool;
      };
      default = { };
      description = ''
        Typed Antigravity CLI settings. Unknown top-level schema keys pass through.
        Null and empty values are omitted from the generated settings file.
      '';
    };

    generatedSettings = mkOption {
      type = types.attrsOf types.anything;
      readOnly = true;
      internal = true;
      description = "Complete settings.json data generated by this module.";
    };
  };

  config.assertions = [
    {
      assertion = builtins.all (rule: builtins.match permissionRulePattern rule != null) permissionRules;
      message = "Antigravity permissions must use action(target) syntax with a supported action.";
    }
  ];
}
