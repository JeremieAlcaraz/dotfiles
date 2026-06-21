#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-assistant-detect.sh
source "$SCRIPT_DIR/lib-assistant-detect.sh"

STATE_DIR="${ZELLIJ_ASSISTANT_RESURRECT_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/zellij/assistant-resurrect}"
INPUT_FILE="$STATE_DIR/assistant-sessions.json"
LAST_GOOD_FILE="$STATE_DIR/assistant-sessions.last-good.json"
LOG_FILE="$STATE_DIR/restore.log"
DRY_RUN=0
FORCE_NEW=0

usage() {
  cat <<'EOF'
Usage: restore-assistant-sessions.sh [--dry-run] [--force-new]

Resume assistant sessions saved by save-assistant-sessions.sh.

Options:
  --dry-run    Print actions without running them
  --force-new  Always create new panes instead of replacing matching panes
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --force-new) FORCE_NEW=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

mkdir -p -m 0700 "$STATE_DIR"
chmod 0700 "$STATE_DIR" 2>/dev/null || true

log() {
  local msg="[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*"
  echo "$msg" >&2
  echo "$msg" >> "$LOG_FILE"
}

json_count() {
  local file="$1"
  [ -f "$file" ] || { echo 0; return; }
  jq '.sessions // [] | length' "$file" 2>/dev/null || echo 0
}

choose_input() {
  local current_count good_count
  current_count=$(json_count "$INPUT_FILE")
  good_count=$(json_count "$LAST_GOOD_FILE")
  if [ "$current_count" -eq 0 ] && [ "$good_count" -gt 0 ]; then
    printf '%s\n' "$LAST_GOOD_FILE"
  else
    printf '%s\n' "$INPUT_FILE"
  fi
}

lock_dir="$STATE_DIR/restore.lock"
if mkdir "$lock_dir" 2>/dev/null; then
  echo $$ > "$lock_dir/pid"
  trap 'rm -rf "$lock_dir"' EXIT INT TERM
else
  existing=$(cat "$lock_dir/pid" 2>/dev/null || true)
  if [ -n "$existing" ] && kill -0 "$existing" 2>/dev/null; then
    log "restore already running by pid $existing"
    exit 0
  fi
  rm -rf "$lock_dir"
  mkdir "$lock_dir"
  echo $$ > "$lock_dir/pid"
  trap 'rm -rf "$lock_dir"' EXIT INT TERM
fi

command -v jq >/dev/null 2>&1 || { log "jq is required"; exit 1; }
ZELLIJ_BIN="${ZELLIJ_BIN:-zellij}"
command -v "$ZELLIJ_BIN" >/dev/null 2>&1 || { log "$ZELLIJ_BIN is required"; exit 1; }

input_file=$(choose_input)
if [ ! -f "$input_file" ]; then
  log "no assistant sidecar found at $input_file"
  exit 0
fi

count=$(jq '.sessions // [] | length' "$input_file")
if [ "$count" -eq 0 ]; then
  log "no assistant sessions to restore from $input_file"
  exit 0
fi

current_panes_file="$(mktemp)"
trap 'rm -rf "$lock_dir"; rm -f "$current_panes_file"' EXIT INT TERM
"$ZELLIJ_BIN" action list-panes --json --all --state --tab --command > "$current_panes_file" || echo '[]' > "$current_panes_file"

run_cmd() {
  if [ "$DRY_RUN" = 1 ]; then
    printf 'DRY-RUN:' >&2
    local arg
    for arg in "$@"; do
      printf ' %q' "$arg" >&2
    done
    printf '\n' >&2
  else
    "$@"
  fi
}

pane_exists() {
  local pane_id="$1" tab_id="$2" cwd="$3" command="$4"
  jq -e --argjson pane_id "$pane_id" --arg tab_id "$tab_id" --arg cwd "$cwd" --arg command "$command" '
    def cmd: (.pane_command // .terminal_command // "");
    [.[] | select(.is_plugin == false)
         | select(.id == $pane_id)
         | select(.exited != true)
         | select(($tab_id == "") or ((.tab_id|tostring) == $tab_id))
         # Zellij can report null pane_cwd/pane_command after exec-based
         # commands such as `zsh -lic exec pi`. Treat missing metadata as
         # non-conflicting for the exact saved pane id, but still reject an
         # explicit cwd/command mismatch when Zellij provides those fields.
         | select(($cwd == "") or (.pane_cwd == null) or (.pane_cwd == $cwd))
         | select(($command == "") or (cmd == "") or (.pane_command == $command) or (.terminal_command == $command) or ((cmd | contains("pi")) and ($command | contains("pi"))))] | length == 1
  ' "$current_panes_file" >/dev/null
}

tab_exists() {
  local tab_id="$1"
  [ -n "$tab_id" ] || return 1
  jq -e --arg tab_id "$tab_id" '[.[] | select((.tab_id|tostring) == $tab_id)] | length > 0' "$current_panes_file" >/dev/null
}

restored=0
skipped=0
while IFS= read -r entry_b64; do
  entry=$(printf '%s' "$entry_b64" | base64 --decode)
  tool=$(jq -r '.tool' <<< "$entry")
  session_id=$(jq -r '.session_id' <<< "$entry")
  cwd=$(jq -r '.cwd // empty' <<< "$entry")
  pane_id=$(jq -r '.pane.id // empty' <<< "$entry")
  tab_id=$(jq -r '.pane.tab_id // empty' <<< "$entry")
  tab_name=$(jq -r '.pane.tab_name // empty' <<< "$entry")
  pane_command=$(jq -r '.pane.pane_command // .pane.terminal_command // .pane.command // empty' <<< "$entry")
  pane_ref="terminal_$pane_id"

  mapfile -t cmd < <(restore_command_json "$tool" "$session_id" | jq -r '.[]')
  if [ "${#cmd[@]}" -eq 0 ]; then
    log "cannot build restore command for $tool session=$session_id"
    skipped=$((skipped + 1))
    continue
  fi

  if [ "$FORCE_NEW" != 1 ] && [ -n "$pane_id" ] && pane_exists "$pane_id" "$tab_id" "$cwd" "$pane_command"; then
    log "restoring $tool into existing $pane_ref cwd=$cwd"
    run_cmd "$ZELLIJ_BIN" action focus-pane-id "$pane_ref"
    run_cmd "$ZELLIJ_BIN" run --in-place --close-replaced-pane --cwd "$cwd" -- "${cmd[@]}"
    restored=$((restored + 1))
  elif [ -n "$tab_id" ] && tab_exists "$tab_id"; then
    log "restoring $tool into new pane in tab_id=$tab_id cwd=$cwd"
    run_cmd "$ZELLIJ_BIN" run --tab-id "$tab_id" --cwd "$cwd" -- "${cmd[@]}"
    restored=$((restored + 1))
  else
    log "restoring $tool into new tab '${tab_name:-Assistant}' cwd=$cwd"
    run_cmd "$ZELLIJ_BIN" action new-tab --name "${tab_name:-Assistant}" --cwd "$cwd" -- "${cmd[@]}"
    restored=$((restored + 1))
  fi
done < <(jq -r '.sessions[] | @base64' "$input_file")

log "restore complete restored=$restored skipped=$skipped dry_run=$DRY_RUN"
