#!/usr/bin/env bash
set -euo pipefail

# dotfiles#167: never type /work-graph or Enter into the pane's editor.
# Capture the pane ID in the binding; do not follow a later focus change.
TMUX_BIN="${TMUX_BIN:-tmux}"
pane="${1:-}"
if [[ ! "$pane" =~ ^%[0-9]+$ ]]; then
  printf 'usage: pi-work-graph.sh %%PANE_ID\n' >&2
  exit 2
fi

metadata="$("$TMUX_BIN" display-message -p -t "$pane" '#{pane_tty}|#{pane_in_mode}')" || exit 1
IFS='|' read -r tty in_mode <<< "$metadata"
if [[ "$in_mode" != 0 || "$tty" != /dev/* ]]; then
  "$TMUX_BIN" display-message 'Work Graph : quitter le mode copie et activer Pi dans ce pane.'
  exit 0
fi

# pane_current_command can report "node" even when Pi sets its process title
# to "pi". Inspect only command names on this TTY, not arguments or env values.
# Only a foreground Pi is accepted: a background/suspended Pi is not enough.
if ! ps -t "$tty" -o pgid=,tpgid=,comm= 2>/dev/null | awk '
  $1 == $2 && $1 > 0 {
    command = $3
    sub(/^.*\//, "", command)
    if (command == "pi") found = 1
  }
  END { exit !found }
'; then
  "$TMUX_BIN" display-message 'Work Graph : Pi doit être au premier plan dans ce pane.'
  exit 0
fi

# Avoid sending after the pane was replaced or entered copy mode during ps.
[[ "$("$TMUX_BIN" display-message -p -t "$pane" '#{pane_tty}|#{pane_in_mode}')" == "$metadata" ]] || exit 1
# CSI-u Ctrl+Shift+w = ESC [ 119 ; 6 u. Raw ASCII bytes avoid tmux folding
# Ctrl+Shift+w into Ctrl+w (which would delete a word from the draft).
"$TMUX_BIN" send-keys -t "$pane" -H 1b 5b 31 31 39 3b 36 75
