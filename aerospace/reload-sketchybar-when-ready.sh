#!/usr/bin/env bash
set -euo pipefail

PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

AEROSPACE_BIN="/opt/homebrew/bin/aerospace"
SKETCHYBAR_BIN="/opt/homebrew/bin/sketchybar"
MAX_WAIT_S="${1:-20}"

if [[ ! -x "$AEROSPACE_BIN" || ! -x "$SKETCHYBAR_BIN" ]]; then
  exit 0
fi

for ((i = 1; i <= MAX_WAIT_S; i++)); do
  if "$AEROSPACE_BIN" list-workspaces --focused >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

if ! "$AEROSPACE_BIN" list-workspaces --focused >/dev/null 2>&1; then
  exit 0
fi

focused_workspace="$($AEROSPACE_BIN list-workspaces --focused 2>/dev/null | head -n1 || true)"
focused_display="$($AEROSPACE_BIN list-monitors --focused 2>/dev/null | awk '{print $1}' | head -n1 || true)"

if [[ -n "$focused_workspace" ]]; then
  "$SKETCHYBAR_BIN" --trigger aerospace_workspace_change \
    FOCUSED_WORKSPACE="$focused_workspace" \
    FOCUSED_DISPLAY="$focused_display" >/dev/null 2>&1 || true
fi

"$SKETCHYBAR_BIN" --reload >/dev/null 2>&1 || true
