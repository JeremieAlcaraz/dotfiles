#!/usr/bin/env bash
set -euo pipefail

# display-popup inherits tmux's server environment, which can be sparse on macOS.
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

log="/tmp/tmux-open-path-popup.log"
{
  echo "----- $(date) -----"
  echo "argv: $*"
  echo "pwd: $(pwd)"
  echo "tty: $(tty 2>/dev/null || true)"
  echo "tmux pane env: ${TMUX_PANE:-}"
} >>"$log" 2>&1

cwd="${1:-$(pwd)}"
if [[ ! -d "$cwd" ]]; then
  cwd="$(pwd)"
fi
cd "$cwd"

pause() {
  printf '\n%s\n' "Press Enter to close."
  IFS= read -r _ || true
}

trim_input() {
  local value="$1"
  # Trim surrounding whitespace and one level of common quote wrappers.
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  if [[ "$value" == \"*\" && "$value" == *\" ]]; then
    value="${value:1:${#value}-2}"
  elif [[ "$value" == \'*\' && "$value" == *\' ]]; then
    value="${value:1:${#value}-2}"
  fi
  printf '%s' "$value"
}

resolve_path() {
  local raw="$1"
  python3 - "$cwd" "$raw" <<'PY'
import os
import pathlib
import sys
import urllib.parse

cwd = sys.argv[1]
raw = sys.argv[2].strip()

if raw.startswith("file://"):
    parsed = urllib.parse.urlparse(raw)
    raw = urllib.parse.unquote(parsed.path)
else:
    raw = urllib.parse.unquote(raw)

path = pathlib.Path(raw).expanduser()
if not path.is_absolute():
    path = pathlib.Path(cwd) / path

print(os.path.abspath(os.path.normpath(os.fspath(path))))
PY
}

open_path() {
  local path="$1"
  printf 'opening: %s\n' "$path" >>"$log"

  if [[ -x /usr/bin/open ]]; then
    /usr/bin/open "$path" >>"$log" 2>&1
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$path" >>"$log" 2>&1
  else
    printf 'tmux-open-path: no opener found for %s\n' "$path" >&2
    return 127
  fi
}

initial_query=""
if command -v pbpaste >/dev/null 2>&1; then
  clip="$(pbpaste 2>/dev/null | head -c 1000 || true)"
  if [[ "$clip" != *$'\n'* ]]; then
    clip="$(trim_input "$clip")"
    if [[ "$clip" == */* || "$clip" == ./* || "$clip" == ../* || "$clip" == ~/* || "$clip" == file://* ]]; then
      initial_query="$clip"
    fi
  fi
fi

selection=""
if command -v fzf >/dev/null 2>&1; then
  if command -v fd >/dev/null 2>&1; then
    candidates="$(fd --hidden --follow --exclude .git --type f --type d . . 2>>"$log" | sed 's#^\./##' || true)"
  else
    candidates="$(find . -path '*/.git' -prune -o \( -type f -o -type d \) -print 2>>"$log" | sed 's#^\./##' || true)"
  fi

  set +e
  # The preview command is evaluated by fzf, so its placeholders must stay literal here.
  # shellcheck disable=SC2016
  selection="$(printf '%s\n' "$candidates" | fzf \
    --ansi \
    --layout=reverse \
    --cycle \
    --border=rounded \
    --border-label=' 󰉋  Open path ' \
    --prompt=' 󰉋  ' \
    --pointer='▌' \
    --height=100% \
    --query="$initial_query" \
    --bind='enter:accept-or-print-query' \
    --header="Type/paste a path, or fuzzy-pick relative to: $cwd" \
    --preview='p={}; if [ -d "$p" ]; then ls -la "$p" | sed -n "1,80p"; elif [ -f "$p" ]; then sed -n "1,120p" "$p" 2>/dev/null || file "$p"; fi' \
    --preview-window='right:55%,border-left' \
    2>>"$log")"
  fzf_status=$?
  set -e

  printf 'fzf status: %s\nselection: %s\n' "$fzf_status" "$selection" >>"$log"
  if (( fzf_status == 130 || fzf_status == 1 )); then
    exit 0
  elif (( fzf_status > 1 )); then
    printf 'tmux-open-path: fzf failed with status %s\n\nLog: %s\n' "$fzf_status" "$log"
    pause
    exit "$fzf_status"
  fi
else
  printf 'Path to open, relative to %s\n> ' "$cwd"
  IFS= read -r selection || true
fi

selection="$(trim_input "$selection")"
if [[ -z "$selection" ]]; then
  exit 0
fi

resolved="$(resolve_path "$selection")"
printf 'resolved: %s\n' "$resolved" >>"$log"

if [[ ! -e "$resolved" ]]; then
  printf 'tmux-open-path: path does not exist\n\nInput:    %s\nResolved: %s\nCWD:      %s\n\nLog: %s\n' "$selection" "$resolved" "$cwd" "$log"
  pause
  exit 1
fi

if open_path "$resolved"; then
  tmux display-message "tmux-open-path: opened $resolved" 2>/dev/null || true
else
  status=$?
  printf 'tmux-open-path: open failed with status %s\n\nPath: %s\nLog:  %s\n' "$status" "$resolved" "$log"
  pause
  exit "$status"
fi
