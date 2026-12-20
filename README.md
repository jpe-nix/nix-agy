# nix-agy

> Declarative Antigravity CLI configuration for Home Manager, with upstream
> defaults and Auto Mode enabled by default.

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

`nix-agy` provides composable
[Home Manager](https://github.com/nix-community/home-manager) modules for the
Antigravity CLI (`agy`). The default module writes Auto Mode and the upstream
settings schema while leaving model selection, permissions, trusted
workspaces, and other preferences to Antigravity.

The schema is vendored at [schemas/settings.json](schemas/settings.json), so
optional validation works offline. Typed settings follow that schema, and
unknown top-level settings remain available through the freeform option.

## Install

Add `nix-agy` to your flake inputs:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager.url = "github:nix-community/home-manager/master";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    nix-agy.url = "github:jpe-nix/nix-agy?ref=v1";
    nix-agy.inputs.nixpkgs.follows = "nixpkgs";
    nix-agy.inputs.home-manager.follows = "home-manager";
  };
}
```

Start from a template:

```bash
nix flake init -t github:jpe-nix/nix-agy?ref=v1#minimal
# or, for a flake-parts flake:
nix flake init -t github:jpe-nix/nix-agy?ref=v1#flake-parts
```

## Use

Import `homeModules.default` in a Home Manager configuration:

```nix
{
  outputs = { home-manager, nix-agy, nixpkgs, ... }: {
    homeConfigurations."you" = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        nix-agy.homeModules.default
        ({ ... }: {
          home.username = "you";
          home.homeDirectory = "/home/you";
          home.stateVersion = "26.05";
          programs.antigravity-cli.enable = true;
        })
      ];
    };
  };
}
```

Auto Mode is Antigravity CLI's default where supported. The generated file
sets `agentMode = "auto"` to keep that behavior explicit; Antigravity falls
back to its default mode when Auto Mode is unavailable. The default settings
contain no pinned model, permission rules, trusted workspaces, hooks, or MCP
servers.

## Modules

- `homeModules.default`: Core options, settings, MCP, native hooks, and
  keybindings
- `homeModules.antigravity-cli`: Alias of `default`
- `homeModules.core`: Enable flag, package, binary path, agent mode, paths,
  and validation option
- `homeModules.settings`: Typed settings, freeform future keys, activation
  merge, and optional schema validation
- `homeModules.mcp`: `mcpServers`, merged into `mcp_config.json`; remote
  `httpUrl` is normalized to `serverUrl`
- `homeModules.hooks`: `nativeHooks` and `nativeConfigDir`; writes
  `hooks.json` when hooks are set
- `homeModules.keybindings`: `keybindings`, written when non-empty

All modules use `programs.antigravity-cli.enable` to turn on installation and
activation. Set `programs.antigravity-cli.package = null` to skip package
installation when the host provides `agy` separately.

## Options

The main options are:

- `programs.antigravity-cli.agentMode`: Default: `"auto"`; Purpose: Startup
  execution mode
- `programs.antigravity-cli.package`: Default: `pkgs.antigravity-cli` when
  available, otherwise `null`; Purpose: Package to install
- `programs.antigravity-cli.binaryPath`: Default: `null`; Purpose: Optional
  host-managed binary path
- `programs.antigravity-cli.settingsDir`: Default:
  `".gemini/antigravity-cli"`; Purpose: Settings and keybindings directory
- `programs.antigravity-cli.settings`: Default: Sparse defaults; Purpose:
  Typed schema fields and unknown future top-level keys
- `programs.antigravity-cli.validateSettings.enable`: Default: `false`;
  Purpose: Validate merged settings against the vendored schema
- `programs.antigravity-cli.mcpServers`: Default: `{}`; Purpose: MCP server
  definitions
- `programs.antigravity-cli.nativeHooks`: Default: `{}`; Purpose: Native
  hook definitions
- `programs.antigravity-cli.nativeConfigDir`: Default: `".gemini/config"`;
  Purpose: Native hooks and MCP directory
- `programs.antigravity-cli.guards`: Default: swarm policy `"allow"`, model
  escalation prevention `false`, no allowed model, and no model rank order;
  Purpose: Opt in to explicit-command swarm control and model escalation checks
- `programs.antigravity-cli.keybindings`: Default: `{}`; Purpose: Key to
  action lists written to `keybindings.json`

Set `programs.antigravity-cli.guards.swarmPolicy` to `"explicit-command-only"`
or `"deny"` to restrict swarm and teamwork launches. Set
`programs.antigravity-cli.guards.preventModelEscalation = true` to reject
subagents or `agy` shell launches ranked above the calling model. Supply
`programs.antigravity-cli.guards.modelRanks` in ascending tier order; unknown
callers and candidate tiers are denied when escalation prevention is enabled.
Set `programs.antigravity-cli.guards.allowedModel` to the exact model ID
permitted for `agy` shell launches. The option has no default, so the consuming
flake should source it from its model registry. The guard also requires an
explicit `--model` or `-m` argument and does not require an `--effort` argument.

The module merges declarative settings and MCP servers over existing JSON
files, preserving runtime values Antigravity writes. The settings activation
removes deprecated settings keys, keeps the file mode at `0600`, and can
validate the final file when `validateSettings.enable` is true.

## Flake outputs

The flake exports `homeModules`, the `homeManagerModules` alias,
`lib.mkLauncher`, `lib.settingsPolicy`, `lib.validateSettings`, both
templates, system checks, development shells, and a formatter.
`lib.mkLauncher` creates an optional `agy` wrapper that applies an explicit
file-descriptor limit.

This Home Manager flake replaces the former `gemini-cli` input and
`lib.renderAutonomous` renderer. It configures the upstream Antigravity CLI
rather than rendering headless agent-container settings.

## Development

Run the repository checks and formatter:

```bash
nix flake check
nix fmt
```
