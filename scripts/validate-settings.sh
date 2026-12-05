#!/usr/bin/env bash
# Merge declarative settings with runtime state, then validate the result.
#
# Arguments:
#   $1 - Nix-generated settings JSON
#   $2 - Writable Antigravity CLI settings path
#
# Environment:
#   SCHEMA_FILE - Vendored Antigravity CLI settings schema
#   FORBIDDEN_MODEL_NAMES - JSON array of model labels to reject
#   VALIDATE_SCHEMA - Set to "1" to validate against SCHEMA_FILE

set -euo pipefail

NIX_SETTINGS="${1:-}"
TARGET="${2:-}"
SCHEMA_FILE="${SCHEMA_FILE:?SCHEMA_FILE not set}"
FORBIDDEN_MODEL_NAMES="${FORBIDDEN_MODEL_NAMES:-[]}"
VALIDATE_SCHEMA="${VALIDATE_SCHEMA:-0}"

if [[ -z $NIX_SETTINGS || -z $TARGET ]]; then
  echo "Usage: validate-antigravity-settings <nix-settings> <target-settings>" >&2
  exit 1
fi

if [[ ! -f $NIX_SETTINGS ]]; then
  echo "ERROR: Nix settings are missing: $NIX_SETTINGS" >&2
  exit 1
fi

if ! jq -e 'type == "object"' "$NIX_SETTINGS" >/dev/null; then
  echo "ERROR: Nix settings must be a JSON object: $NIX_SETTINGS" >&2
  exit 1
fi

TARGET_DIR="$(dirname "$TARGET")"
mkdir -p "$TARGET_DIR"
umask 077

if [[ -L $TARGET ]]; then
  rm "$TARGET"
fi

if [[ -f $TARGET ]] && jq -e 'type == "object"' "$TARGET" >/dev/null 2>&1; then
  # The CLI saves an empty status line that the schema rejects, so it is dropped.
  if ! existing="$(jq 'del(.hooks, .enableTelemetry, .agents, .context, .experimental, .general, .mcpServers, .policyPaths, .security, .tools)
    | if (.statusLine | type) == "object" and .statusLine.type == "" and .statusLine.command == "" then del(.statusLine) else . end' "$TARGET")"; then
    echo "WARN: replacing unreadable Antigravity settings: $TARGET" >&2
    existing='{}'
  fi
  merged="$(jq -s '.[0] * .[1]' - "$NIX_SETTINGS" <<<"$existing")"
else
  if [[ -f $TARGET ]]; then
    echo "WARN: replacing invalid Antigravity settings: $TARGET" >&2
  fi
  merged="$(cat "$NIX_SETTINGS")"
fi

merged="$(jq 'del(.hooks, .enableTelemetry, .agents, .context, .experimental, .general, .mcpServers, .policyPaths, .security, .tools)' <<<"$merged")"
printf '%s\n' "$merged" >"$TARGET.tmp"
mv "$TARGET.tmp" "$TARGET"
chmod 600 "$TARGET"

if jq -e 'has("model") and (.model | type == "object")' "$TARGET" >/dev/null; then
  echo "ERROR: Antigravity CLI model must be a string, not an object." >&2
  exit 1
fi

model_name="$(jq -r 'if (.model | type) == "string" then .model else empty end' "$TARGET")"
while IFS= read -r forbidden; do
  [[ -n $forbidden ]] || continue
  if [[ $model_name == "$forbidden" ]]; then
    echo "ERROR: Antigravity CLI model '$model_name' is forbidden by settingsPolicy." >&2
    exit 1
  fi
done < <(jq -r '.[]' <<<"$FORBIDDEN_MODEL_NAMES")

if [[ $VALIDATE_SCHEMA == "1" ]]; then
  check-jsonschema --schemafile "$SCHEMA_FILE" "$TARGET" || {
    echo "ERROR: Antigravity CLI settings failed JSON Schema validation." >&2
    exit 1
  }
fi
