# Antigravity CLI (agy) settings.json option declarations.
#
# One typed option per upstream schema field (schemas/settings.json in this
# repo, vendored from antigravity.google). Every field defaults to `null`
# (or `[]` / `{}` for lists and objects) and is omitted from the generated
# settings.json when unset — unset means "use the CLI's upstream default".
# `freeformType` keeps the door open for schema keys added upstream later:
# they pass through verbatim instead of failing evaluation.
#
# `agentMode` is NOT declared here; it lives at
# `programs.antigravity-cli.agentMode` (modules/core.nix) because Auto Mode
# is the module's headline default.
{ lib, ... }:
let
  # Permission rules are action(target) strings; the CLI evaluates them
  # before the agent acts. Upstream's schema enforces this shape too.
  permissionRule =
    (lib.types.strMatching "^(command|read_file|write_file|read_url|execute_url|mcp|unsandboxed)\\(.*\\)$")
    // {
      name = "antigravity-permission-rule";
      description = "permission rule of the form action(target)";
    };

  statusLine = {
    command = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Shell command whose stdout replaces the built-in status line.";
    };
    enabled = lib.mkOption {
      type = lib.types.nullOr lib.types.bool;
      default = null;
      description = "Whether the custom status line is active.";
    };
    padding = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = null;
      description = "Blank lines between the status line and the prompt.";
    };
    stack_with_default = lib.mkOption {
      type = lib.types.nullOr lib.types.bool;
      default = null;
      description = "Render the custom status line above the built-in one instead of replacing it.";
    };
    type = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum [ "command" ]);
      default = null;
      description = "Status line type; only \"command\" is supported.";
    };
  };

  title = {
    command = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Shell command whose stdout becomes the window title.";
    };
    enabled = lib.mkOption {
      type = lib.types.nullOr lib.types.bool;
      default = null;
      description = "Whether the custom title is active.";
    };
    type = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum [ "command" ]);
      default = null;
      description = "Title type; only \"command\" is supported.";
    };
  };
in
{
  options.programs.antigravity-cli = {
    settings = lib.mkOption {
      default = { };
      description = ''
        Contents of `~/.gemini/antigravity-cli/settings.json`, one typed
        option per upstream schema field. Module-generated values
        (`$schema`, `agentMode`) merge in first; entries here override
        them. Keys this module does not model pass through verbatim, with
        two exceptions that are never emitted: the schema-deprecated
        `hooks` and `enableTelemetry`, and gemini-cli leftovers
        (`general`, `policyPaths`, `tools`, `security`, `experimental`,
        `agents`, `context`, `mcpServers` — the CLI reads MCP servers from
        `programs.antigravity-cli.mcpServers` instead).
      '';
      type = lib.types.submodule {
        freeformType = lib.types.attrs;
        options = {
          allowNonWorkspaceAccess = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Whether the agent may read or write files outside the workspace without asking.";
          };

          altScreenMode = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                "default"
                "always"
                "never"
              ]
            );
            default = null;
            description = ''
              Terminal alternate-screen rendering: "default" keeps the
              primary buffer with inline panels, "always" forces full-screen
              rendering, "never" disables it.
            '';
          };

          artifactReviewPolicy = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                "asks-for-review"
                "agent-decides"
                "always-proceed"
              ]
            );
            default = null;
            description = ''
              How completed artifacts are handled: stop for review, let the
              agent decide, or never stop.
            '';
          };

          clearScrollbackOnResize = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Clear the terminal scrollback buffer when the terminal is resized.";
          };

          colorScheme = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              Color scheme for syntax highlighting and UI accents. The v1
              schema enumerates the built-in theme names (terminal, light,
              dark and their variants, tokyo night); newer CLI releases
              accept additional values such as "adaptive", so this stays a
              free string.
            '';
          };

          copyOnSelect = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Copy selected text to the clipboard immediately on selection, terminal-style.";
          };

          customModelsConfig = lib.mkOption {
            type = lib.types.nullOr lib.types.attrs;
            default = null;
            description = ''
              Custom model registrations for the model picker, as a
              `customModels` attrset keyed by an arbitrary name. See
              `customModel` in the vendored schema for the entry fields
              (`modelName`, `label`, `modelFeatures`, ...).
            '';
          };

          darkColorScheme = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              Color scheme used with `colorScheme = "adaptive"` when the
              terminal background is dark. Added in CLI v1.5.23; not yet in
              the v1 schema.
            '';
          };

          disableSlashCommands = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Disable slash commands.";
          };

          editor = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              Editor used by Ctrl+G and /open; "auto" follows
              `$VISUAL`/`$EDITOR`.
            '';
          };

          editorMode = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                "default"
                "vim"
              ]
            );
            default = null;
            description = "Composer keybindings: \"default\" or \"vim\".";
          };

          enableTelemetry = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = ''
              Deprecated upstream and ignored by the CLI. Declared for
              schema completeness; this module never emits it.
            '';
          };

          enableTerminalSandbox = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = ''
              Run terminal commands inside the CLI's own OS-level sandbox.
              Complements Auto Mode; unrelated to any Nix sandbox.
            '';
          };

          gcp = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.submodule {
                options = {
                  location = lib.mkOption {
                    type = lib.types.nullOr (
                      lib.types.enum [
                        "global"
                        "us"
                        "eu"
                      ]
                    );
                    default = null;
                    description = "Vertex AI region.";
                  };
                  project = lib.mkOption {
                    type = lib.types.nullOr lib.types.str;
                    default = null;
                    description = "Google Cloud project ID.";
                  };
                };
              }
            );
            default = null;
            description = "Google Cloud configuration for Vertex AI in express mode.";
          };

          hideActiveItems = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Hide active items from the prompt area.";
          };

          historySize = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "Maximum number of conversations kept locally; -1 keeps all.";
          };

          hooks = lib.mkOption {
            type = lib.types.nullOr lib.types.attrs;
            default = null;
            description = ''
              Deprecated upstream and ignored by the CLI. Declared for
              schema completeness; this module never emits it. Native
              hooks live in `programs.antigravity-cli.nativeHooks`.
            '';
          };

          lightColorScheme = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              Color scheme used with `colorScheme = "adaptive"` when the
              terminal background is light. Added in CLI v1.5.23; not yet
              in the v1 schema.
            '';
          };

          model = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              Default model name. A string only: agy validates `model`
              against its own registry at load time and discards the entire
              settings file on a miss, so leave it unset unless the value
              is a name the CLI itself offers.
            '';
          };

          modelProvider = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                ""
                "gemini"
              ]
            );
            default = null;
            description = "Model provider selection; empty follows the account's default provider.";
          };

          notifications = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Desktop notifications when a conversation needs attention.";
          };

          permissions = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.submodule {
                options = {
                  allow = lib.mkOption {
                    type = lib.types.listOf permissionRule;
                    default = [ ];
                    description = "Rules approved without prompting.";
                  };
                  ask = lib.mkOption {
                    type = lib.types.listOf permissionRule;
                    default = [ ];
                    description = "Rules that prompt every time.";
                  };
                  deny = lib.mkOption {
                    type = lib.types.listOf permissionRule;
                    default = [ ];
                    description = "Rules blocked outright.";
                  };
                };
              }
            );
            default = null;
            description = ''
              Permission rules evaluated before the agent acts, grouped by
              verdict. An explicit rule resolves before Auto Mode's policy
              engine, so prefer the smallest `allow` list that works and
              let Auto Mode decide the rest.
            '';
          };

          pickerGrouping = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                "grouped"
                "none"
              ]
            );
            default = null;
            description = "Group (\"grouped\") or flatten (\"none\") entries in pickers such as @ mentions and / commands.";
          };

          queuedMessages = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                "queue"
                "send-immediately"
              ]
            );
            default = null;
            description = ''
              Whether messages typed while the agent works are queued or
              sent immediately.
            '';
          };

          runningLightSpeed = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                "fast"
                "medium"
                "slow"
                "off"
              ]
            );
            default = null;
            description = "Speed of the progress indicator animation.";
          };

          sandboxProxy = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.submodule {
                options.http = lib.mkOption {
                  type = lib.types.nullOr (
                    lib.types.submodule {
                      options = {
                        address = lib.mkOption {
                          type = lib.types.nullOr lib.types.str;
                          default = null;
                          description = "Proxy URL, for example http://proxy.example.com:8080.";
                        };
                        certFile = lib.mkOption {
                          type = lib.types.nullOr lib.types.str;
                          default = null;
                          description = "PEM file with certificate authorities to trust for TLS-intercepting proxies.";
                        };
                        password = lib.mkOption {
                          type = lib.types.nullOr lib.types.str;
                          default = null;
                          description = "Password for basic proxy authentication.";
                        };
                        username = lib.mkOption {
                          type = lib.types.nullOr lib.types.str;
                          default = null;
                          description = "Username for basic proxy authentication.";
                        };
                      };
                    }
                  );
                  default = null;
                  description = "HTTP proxy configuration.";
                };
              }
            );
            default = null;
            description = "HTTP proxy used for sandboxed network traffic.";
          };

          showFeedbackSurvey = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Occasionally show the feedback survey.";
          };

          showTips = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Show usage tips.";
          };

          statusLine = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.either (lib.types.submodule { options = statusLine; }) lib.types.bool
            );
            default = null;
            description = ''
              Custom status line rendered from the stdout of a shell
              command. The boolean form is deprecated upstream.
            '';
          };

          title = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.either (lib.types.submodule { options = title; }) lib.types.bool
            );
            default = null;
            description = ''
              Custom window title rendered from the stdout of a shell
              command. The boolean form is deprecated upstream.
            '';
          };

          toolPermission = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                "request-review"
                "proceed-in-sandbox"
                "always-proceed"
                "strict"
              ]
            );
            default = null;
            description = ''
              Terminal-command permission mode: ask before every command,
              run in the terminal sandbox without asking, run everything
              without asking, or "strict" — which asks regardless of
              `agentMode` and takes precedence over Auto Mode.
            '';
          };

          trustedWorkspaces = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "Workspace paths the CLI treats as trusted without prompting.";
          };

          useG1Credits = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Consume G1 credits for model usage instead of the account default.";
          };

          useTerminalCursor = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Use the terminal's own cursor instead of the CLI's rendered cursor.";
          };

          verbosity = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.enum [
                "high"
                "medium"
                "low"
              ]
            );
            default = null;
            description = "Detail level of the agent's replies.";
          };

          vimInsertFirst = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = ''
              In vim editor mode, place the cursor at the start of the
              composer when a prompt opens.
            '';
          };
        };
      };
    };

    generatedSettings = lib.mkOption {
      type = lib.types.raw;
      readOnly = true;
      visible = false;
      description = "The settings.json contents this module generates.";
    };
  };
}
