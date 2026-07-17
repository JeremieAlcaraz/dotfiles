#!/bin/bash
# Keep ChatGPT's small floating Pet window on the current AeroSpace workspace.
# The normal ChatGPT window is tiled, so it is intentionally never selected.
set -euo pipefail

workspace="${AEROSPACE_FOCUSED_WORKSPACE:-}"
[ -n "$workspace" ] || exit 0

while IFS='|' read -r window_id app_name window_title layout current_workspace; do
  [ "$app_name" = "ChatGPT" ] || continue
  [ "$window_title" = "ChatGPT" ] || continue
  [ "$layout" = "floating" ] || continue
  [ "$current_workspace" = "$workspace" ] && continue

  aerospace move-node-to-workspace --window-id "$window_id" "$workspace"
done < <(aerospace list-windows --all --format '%{window-id}|%{app-name}|%{window-title}|%{window-layout}|%{workspace}')
