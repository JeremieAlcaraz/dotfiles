#!/usr/bin/env bash

set -euo pipefail

target_workspace_for_app() {
  case "${1:-}" in
    "Chromium") echo "1" ;;
    "Google Chrome") echo "2" ;;
    "Notion Calendar") echo "3" ;;
    "kitty") echo "4" ;;
    "WezTerm") echo "4" ;;
    "Ghostty") echo "4" ;;
    "Google Chrome Canary") echo "5" ;;
    *) echo "" ;;
  esac
}

is_expected_app_for_workspace() {
  local workspace="${1:-}"
  local app_name="${2:-}"
  case "$workspace:$app_name" in
    "1:Chromium" | \
    "2:Google Chrome" | \
    "3:Notion Calendar" | \
    "4:kitty" | \
    "4:WezTerm" | \
    "4:Ghostty" | \
    "5:Google Chrome Canary") return 0 ;;
    *) return 1 ;;
  esac
}

# 1) Place target apps into dedicated workspaces.
while IFS='|' read -r window_id workspace app_name; do
  target_ws="$(target_workspace_for_app "$app_name")"
  if [[ -n "$target_ws" && "$workspace" != "$target_ws" ]]; then
    aerospace move-node-to-workspace --window-id "$window_id" "$target_ws" >/dev/null 2>&1 || true
  fi
done < <(aerospace list-windows --all --format '%{window-id}|%{workspace}|%{app-name}')

# 2) Ensure workspaces 1-5 contain only their dedicated apps.
# Workspace 4 intentionally hosts terminal apps: kitty, WezTerm and Ghostty.
overflow_toggle=0
while IFS='|' read -r window_id workspace app_name; do
  case "$workspace" in
    1|2|3|4|5)
      if ! is_expected_app_for_workspace "$workspace" "$app_name"; then
        if (( overflow_toggle % 2 == 0 )); then
          dest_ws="6"
        else
          dest_ws="7"
        fi
        overflow_toggle=$((overflow_toggle + 1))
        aerospace move-node-to-workspace --window-id "$window_id" "$dest_ws" >/dev/null 2>&1 || true
      fi
      ;;
  esac
done < <(aerospace list-windows --all --format '%{window-id}|%{workspace}|%{app-name}')

# 3) Normalize tree/sizes on affected workspaces.
for ws in 1 2 3 4 5 6 7; do
  aerospace flatten-workspace-tree --workspace "$ws" >/dev/null 2>&1 || true
  aerospace balance-sizes --workspace "$ws" >/dev/null 2>&1 || true
done

