#!/usr/bin/env bash
set -euo pipefail

if ! command -v sesh >/dev/null 2>&1; then
  printf 'sesh is not installed.\nPress Ctrl-C/Esc to close.\n'
  sleep 600
  exit 1
fi

if ! command -v fzf >/dev/null 2>&1; then
  printf 'fzf is not installed.\nPress Ctrl-C/Esc to close.\n'
  sleep 600
  exit 1
fi

session="$(tmux display-message -p '#S')"
json="$(sesh window --session "$session" --json)"

items="$(
  SESH_WINDOW_JSON="$json" python3 - <<'PY'
import json
import os

raw = os.environ.get("SESH_WINDOW_JSON", "")
try:
    windows = json.loads(raw)
except Exception as exc:
    print(f"ERROR\tUnable to parse sesh window JSON: {exc}")
    raise SystemExit(0)

for window in windows:
    index = window.get("Index", "")
    name = window.get("Name", "")
    path = window.get("Path", "")
    active = "●" if window.get("Active") else " "
    print(f"{index}\t{active} {index}: {name}\t{path}")
PY
)"

if [[ -z "$items" ]]; then
  printf 'No tmux windows found for session %s.\nPress Ctrl-C/Esc to close.\n' "$session"
  sleep 600
  exit 0
fi

selected="$(printf '%s\n' "$items" | fzf \
  --ansi \
  --delimiter='\t' \
  --with-nth=2,3 \
  --prompt='🪟  ' \
  --border-label=' Sesh Window ' \
  --preview='printf "window: {2}\npath: {3}\n"' \
  --preview-window='down:3:wrap' || true)"

[[ -n "$selected" ]] || exit 0

index="$(printf '%s\n' "$selected" | cut -f1)"
if [[ -z "$index" || "$index" == "ERROR" ]]; then
  tmux display-message 'sesh-window: invalid selection'
  exit 1
fi

tmux select-window -t "$session:$index"
