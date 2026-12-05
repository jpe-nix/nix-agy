# nix-agy - AI Agent Instructions

Home Manager config for the Antigravity CLI (`agy`, settings under
`.gemini/`). Stranger-consumable: every input is a function argument,
nothing homelab-specific is baked in, and personal values belong in a
downstream repository.

## Critical constraints

1. **Upstream defaults everywhere.** Options default to what the CLI does
   without configuration; unset settings keys are omitted from
   settings.json (unset = upstream default). The one opinionated default
   is `programs.antigravity-cli.agentMode = "auto"` (Auto Mode).
2. **Schema contract.** `modules/options-settings.nix` mirrors the vendored
   `schemas/settings.json`, which is vendored from
   `https://antigravity.google/schemas/v1/settings.json`. When upstream
   publishes a new revision, refresh the vendored file and add new keys
   under `programs.antigravity-cli.settings` the same way (`nullOr`,
   omitted when unset). The `$schema` key emitted into settings.json is the
   upstream URL, and `lib.validateSettings` validates offline against the
   vendored copy.
3. **Never emit** `hooks` or `enableTelemetry` into settings.json
   (deprecated upstream, ignored by the CLI — native hooks are written to
   `~/.gemini/config/hooks.json` instead), and never emit gemini-cli keys
   (`general`, `policyPaths`, `tools`, `security`, `experimental`,
   `agents`, `context`, `mcpServers`).
4. **`nativeHooks` / `nativeConfigDir` are a downstream contract.** Do not
   rename these options and do not add a separate `configDir`/`hooks`
   pair; `hooks.json` is written under `${nativeConfigDir}` and
   `ANTIGRAVITY_CLI_CONFIG_DIR` is exported when hooks are set.
5. **settings.json is a merged runtime file, not a symlink** (mode 0600):
   the CLI writes auth tokens and runtime state to it, and strips keys
   equal to upstream defaults when it saves.
6. **git-flow**: feature branches off `develop`; `main` is the release
   branch. Conventional-commit subjects only.

## Validation

```bash
nix flake check
nix fmt
```
