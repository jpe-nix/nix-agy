#!/usr/bin/env bash
# Strip keys deprecated by the Antigravity CLI settings schema (hooks,
# enableTelemetry) from settings.json.
# Called by home.activation after merge-json-settings.sh deep-merges runtime
# state. The deep-merge preserves old keys; this script removes them
# post-merge. umask 077 + chmod 600 ensure auth tokens stay protected.

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: strip-deprecated-keys <settings-path>" >&2
  exit 1
fi

SETTINGS="$1"

if [[ ! -f "$SETTINGS" ]]; then
  exit 0
fi

umask 077
jq 'del(.hooks, .enableTelemetry)' "$SETTINGS" > "$SETTINGS.tmp" \
  && mv "$SETTINGS.tmp" "$SETTINGS" \
  && chmod 600 "$SETTINGS"
