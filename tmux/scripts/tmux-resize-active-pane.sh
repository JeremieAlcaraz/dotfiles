#!/usr/bin/env bash
set -euo pipefail

mode="${1:-}"
target_pane="${2:-}"
step_width="${TMUX_RESIZE_STEP_WIDTH:-8}"
step_height="${TMUX_RESIZE_STEP_HEIGHT:-4}"
min_width="${TMUX_RESIZE_MIN_WIDTH:-10}"
min_height="${TMUX_RESIZE_MIN_HEIGHT:-5}"

target_args=()
if [ -n "$target_pane" ]; then
  target_args=(-t "$target_pane")
fi

pane_count="$(tmux display-message "${target_args[@]}" -p '#{window_panes}' 2>/dev/null || printf '1')"
case "$pane_count" in
  ''|*[!0-9]*) exit 0 ;;
esac

# With a single pane there is no split boundary to move.
if [ "$pane_count" -le 1 ]; then
  exit 0
fi

read -r pane_left pane_top pane_width pane_height window_width window_height <<EOF
$(tmux display-message "${target_args[@]}" -p '#{pane_left} #{pane_top} #{pane_width} #{pane_height} #{window_width} #{window_height}')
EOF

resize_width=0
resize_height=0

# Only resize an axis if there is actually another pane on that axis.
[ "$pane_width" -lt "$window_width" ] && resize_width=1
[ "$pane_height" -lt "$window_height" ] && resize_height=1

case "$mode" in
  grow|shrink) ;;
  *) exit 2 ;;
esac

# Directional resize is more predictable than absolute -x/-y for tmux layouts:
# - left/top panes grow by moving their right/bottom border outward
# - right/bottom panes grow by moving their left/top border outward
# - shrinking uses the opposite direction
if [ "$resize_width" -eq 1 ]; then
  pane_right=$((pane_left + pane_width))
  at_right_edge=0
  [ "$pane_right" -ge "$window_width" ] && at_right_edge=1

  if [ "$mode" = grow ]; then
    if [ "$at_right_edge" -eq 1 ]; then
      tmux resize-pane "${target_args[@]}" -L "$step_width" 2>/dev/null || true
    else
      tmux resize-pane "${target_args[@]}" -R "$step_width" 2>/dev/null || true
    fi
  elif [ "$pane_width" -gt "$min_width" ]; then
    if [ "$at_right_edge" -eq 1 ]; then
      tmux resize-pane "${target_args[@]}" -R "$step_width" 2>/dev/null || true
    else
      tmux resize-pane "${target_args[@]}" -L "$step_width" 2>/dev/null || true
    fi
  fi
fi

if [ "$resize_height" -eq 1 ]; then
  pane_bottom=$((pane_top + pane_height))
  at_bottom_edge=0
  [ "$pane_bottom" -ge "$window_height" ] && at_bottom_edge=1

  if [ "$mode" = grow ]; then
    if [ "$at_bottom_edge" -eq 1 ]; then
      tmux resize-pane "${target_args[@]}" -U "$step_height" 2>/dev/null || true
    else
      tmux resize-pane "${target_args[@]}" -D "$step_height" 2>/dev/null || true
    fi
  elif [ "$pane_height" -gt "$min_height" ]; then
    if [ "$at_bottom_edge" -eq 1 ]; then
      tmux resize-pane "${target_args[@]}" -D "$step_height" 2>/dev/null || true
    else
      tmux resize-pane "${target_args[@]}" -U "$step_height" 2>/dev/null || true
    fi
  fi
fi
