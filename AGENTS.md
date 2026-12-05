# nix-agy - AI Agent Instructions

`nix-agy` is a stranger-consumable Home Manager flake for the Antigravity
CLI. Use upstream defaults and keep maintainer-specific models, permissions,
trusted paths, credentials, and machine settings out of this repository.

## Configuration contract

- Antigravity settings follow the vendored `schemas/settings.json` schema from
  `https://antigravity.google/schemas/v1/settings.json`.
- Keep typed options aligned with the schema. When upstream adds a setting,
  update the vendored schema, module option, generated settings, and a check
  in the same change.
- Keep unknown top-level settings available through the freeform `settings`
  option.
- The module writes `agentMode = "auto"` by default and leaves other settings
  unset.
- Antigravity writes runtime state to
  `~/.gemini/antigravity-cli/settings.json`; merge managed settings and
  preserve runtime values while removing deprecated and Gemini CLI keys.
- Native hooks use exactly `programs.antigravity-cli.nativeHooks` and
  `programs.antigravity-cli.nativeConfigDir`. The CLI reads `.gemini/` paths
  and its executable is `agy`.
- Opt-in agent guards use the native `PreToolUse` hook and remain disabled
  by default.
- Disable Home Manager's `programs/antigravity-cli.nix` only while its option
  shapes conflict with this module.

## Coding behavior

- Keep the flake stranger-consumable: module values come from options,
  function arguments, or declared flake inputs.
- Keep Nix code formatted with nixfmt-rfc-style.
- Comments state what code does and why in present tense.
- Keep checks offline by validating against the vendored schema.
- Do not add a headless or autonomous settings renderer.

## Git flow

- Create feature branches from `develop`.
- Pull requests target `develop`; `main` is the release branch.
- Use conventional commit subjects.

## Validation

```bash
nix flake check
nix fmt
```
