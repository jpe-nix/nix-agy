# nix-agy

> Declarative Antigravity CLI (`agy`) on home-manager. Auto Mode
> (`agentMode = "auto"`) is the default; every other setting stays at
> upstream defaults until you set it.

`settings.json` is merged at activation time so the CLI's own runtime state
(auth tokens, saved defaults) survives every rebuild, and this repo vendors
the official settings schema so validation works offline.

```mermaid
flowchart TD
    HM["nix-agy.homeModules.default<br/>(agentMode = auto, upstream defaults)"]
    SCHEMA["schemas/settings.json<br/>(antigravity.google/schemas/v1)"]
    HM -->|"validates"| SCHEMA
    HM -->|"merges"| S["~/.gemini/antigravity-cli/settings.json"]
    HM -->|"writes when set"| K["~/.gemini/antigravity-cli/keybindings.json"]
    HM -->|"merges when set"| M["~/.gemini/config/mcp_config.json"]
    HM -->|"writes when set"| H["~/.gemini/config/hooks.json"]
```

## What you get

- **Auto Mode by default.** `programs.antigravity-cli.agentMode` defaults to
  `"auto"`; the CLI proceeds under its policy engine and terminal sandbox
  instead of waiting on a prompt. Everything else is opt-in.
- **Typed settings for every upstream schema field.** One option under
  `programs.antigravity-cli.settings` per field of
  `https://antigravity.google/schemas/v1/settings.json`, each defaulting to
  `null` and omitted from the JSON when unset (unset = upstream default).
  Unknown future schema keys pass through via a freeform attrs fallback.
- **A writable, merged settings file.** The Nix-rendered settings merge
  into `~/.gemini/antigravity-cli/settings.json` (mode 0600) at activation;
  runtime-only keys are preserved and the deprecated `hooks` /
  `enableTelemetry` keys are stripped.
- **MCP, hooks, and keybindings.** `mcpServers` merges into
  `~/.gemini/config/mcp_config.json` (remote servers use `serverUrl`; a
  gemini-style `httpUrl` is normalized on render), `nativeHooks` writes
  `hooks.json` under `nativeConfigDir` and exports
  `ANTIGRAVITY_CLI_CONFIG_DIR`, and `keybindings` writes
  `keybindings.json` when set.
- **Offline validation.** `lib.validateSettings` schema-checks against the
  vendored schema, hard-rejects an object-valued `model` and caller-named
  `forbiddenModelNames` (agy discards the whole settings file on a bad
  model), and repairs stale legacy drift.
- **`lib.mkLauncher`.** Wrap any executable with a raised `nofile` limit
  (soft and hard), exposed as `agy` in the resulting package.

## Installation

Add the module to your home-manager configuration:

```nix
{
  inputs.nix-agy.url = "github:jpe-nix/nix-agy";
}
```

and import `inputs.nix-agy.homeManagerModules.default` into your home
configuration. Or start from a template:

```console
nix flake init -t github:jpe-nix/nix-agy#minimal
```

## Usage

```nix
{
  programs.antigravity-cli = {
    enable = true;
    # agentMode defaults to "auto"; unset everything else for upstream
    # defaults.

    settings = {
      toolPermission = "proceed-in-sandbox";
      enableTerminalSandbox = true;
      permissions.allow = [ "command(git status)" ];
      queuedMessages = "send-immediately";
    };

    mcpServers = {
      "github" = {
        serverUrl = "https://api.githubcopilot.com/mcp/";
      };
    };

    nativeHooks = {
      hooks.PostToolUse = [
        {
          matcher = "run_shell_command";
          hooks = [
            {
              type = "command";
              command = "echo done";
            }
          ];
        }
      ];
    };
  };
}
```

### Option summary

Core options:

| Option | Type | Default | Effect |
| --- | --- | --- | --- |
| `enable` | bool | `false` | Activate the module |
| `package` | `nullOr package` | `pkgs.antigravity-cli or null` | The CLI package; `null` skips install |
| `binaryPath` | `nullOr str` | `null` | Existing `agy` executable for launchers |
| `agentMode` | enum | `"auto"` | `""`, `"accept-edits"`, `"auto"`, `"plan"` |
| `settingsDir` | str | `.gemini/antigravity-cli` | Home-relative settings directory |
| `validateSettings.enable` | bool | `false` | Post-merge validation on activation |
| `mcpServers` | attrs | `{}` | Merged into `mcp_config.json` |
| `nativeHooks` / `nativeConfigDir` | attrs / str | `{}` / `.gemini/config` | `hooks.json` + `ANTIGRAVITY_CLI_CONFIG_DIR` |
| `keybindings` | attrs of chord lists | `{}` | `keybindings.json` when non-empty |

Settings options (`programs.antigravity-cli.settings.*`) cover every field
of the upstream schema — `toolPermission`, `enableTerminalSandbox`,
`allowNonWorkspaceAccess`, `artifactReviewPolicy`, `permissions`
(`allow`/`ask`/`deny` rule lists), `trustedWorkspaces`, `sandboxProxy`,
`model`, `modelProvider`, `colorScheme`, `editorMode`, `altScreenMode`,
`verbosity`, `queuedMessages`, `statusLine`, `title`, and more — all
`null` by default and omitted when unset. The deprecated `hooks` and
`enableTelemetry` fields are never emitted.

### Pick and choose

Every module is exposed separately, so a configuration can compose only
what it needs: `homeModules.core`, `homeModules.settings`,
`homeModules.mcp`, `homeModules.hooks`, `homeModules.keybindings`
(`homeModules.antigravity-cli` and `homeManagerModules` are aliases).
Most users want `homeModules.default`, which composes all of them.

### Validation library

```nix
let
  validator = inputs.nix-agy.lib.validateSettings {
    inherit pkgs;
    validateSchema = true; # check the Nix render against the vendored schema
    # forbiddenModelNames = [ "my-internal-alias" ];
  };
in
# validator/bin/validate-agy-settings <target-settings> <nix-baseline>
validator
```

`lib.settingsPolicy { forbiddenModelNames = [...]; }` returns the policy
constants (`schemaUrl`, the deny list), and `lib.mkLauncher` builds the
`nofile`-raising wrapper.

## Checks

`nix flake check` covers the default render (Auto Mode on, upstream
defaults otherwise, vendored-schema valid), the activation merge (runtime
keys preserved, deprecated keys stripped, mode 0600), permission-rule
shape, `serverUrl` normalization in `mcp_config.json`, the native-hooks
contract, the launcher, and both templates.

## Compatibility

Works on Linux and macOS wherever home-manager does. The CLI package in
nixpkgs has an unfree license: allow it via
`nixpkgs.config.allowUnfreePredicate` (as the templates do), supply your
own build via `package`, or leave both alone and install the CLI by
another channel — configuration and validation work either way.

## Related

- [nix-claude-code](https://github.com/jpe-nix/nix-claude-code) — the same
  pattern for Claude Code.
