#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-assistant-detect.sh
source "$SCRIPT_DIR/lib-assistant-detect.sh"

STATE_DIR="${ZELLIJ_ASSISTANT_RESURRECT_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/zellij/assistant-resurrect}"
OUTPUT_FILE="$STATE_DIR/assistant-sessions.json"
LAST_GOOD_FILE="$STATE_DIR/assistant-sessions.last-good.json"
LAYOUT_FILE="$STATE_DIR/layout.kdl"
LOG_FILE="$STATE_DIR/save.log"
mkdir -p -m 0700 "$STATE_DIR"
chmod 0700 "$STATE_DIR" 2>/dev/null || true

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT INT TERM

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

zellij_session_name() {
  "$ZELLIJ_BIN" list-sessions --no-formatting 2>/dev/null | awk '/\(current\)/ { sub(/ \[Created.*/, ""); print; exit }' || true
}

append_unique_dir() {
  local dir="$1" file="$2"
  [ -n "$dir" ] || return 0
  dir="${dir/#\~/$HOME}"
  [ -d "$dir" ] || return 0
  grep -Fxq "$dir" "$file" 2>/dev/null || printf '%s\n' "$dir" >> "$file"
}

active_session_dirs_file=""
active_session_dirs() {
  active_session_dirs_file="${active_session_dirs_file:-$tmpdir/active-session-dirs.txt}"
  if [ ! -f "$active_session_dirs_file" ]; then
    : > "$active_session_dirs_file"
    append_unique_dir "${PI_ACTIVE_SESSIONS_DIR:-}" "$active_session_dirs_file"
    append_unique_dir "${PI_CODING_AGENT_DIR:-}/runtime/active-sessions" "$active_session_dirs_file"
    append_unique_dir "$HOME/code/agents/harness/pi/runtime/active-sessions" "$active_session_dirs_file"
    append_unique_dir "$HOME/.pi/agent/runtime/active-sessions" "$active_session_dirs_file"
    append_unique_dir "$STATE_DIR" "$active_session_dirs_file" # legacy/prototype wrapper records
  fi
  cat "$active_session_dirs_file"
}

find_pi_zellij_record() {
  local pane_id="$1" dir record
  while IFS= read -r dir; do
    record="$dir/zellij-pane-${pane_id}.json"
    [ -f "$record" ] && { printf '%s\n' "$record"; return 0; }
    # Legacy/prototype wrapper name, kept as fallback only.
    record="$dir/pi-pane-${pane_id}.json"
    [ -f "$record" ] && { printf '%s\n' "$record"; return 0; }
  done < <(active_session_dirs)
  return 1
}

live_pid() {
  local pid="$1"
  case "$pid" in ''|null|*[!0-9]*) return 1 ;; esac
  kill -0 "$pid" 2>/dev/null
}

extract_pi_record_session() {
  local record="$1" pane_id="$2" pane_cwd="$3"
  jq -er --arg pane_id "$pane_id" --arg pane_cwd "$pane_cwd" '
    def strval: if . == null then "" else tostring end;
    . as $r
    | ($r.zellijPaneId // $r.pane_id // $r.paneId // "" | strval) as $recordPane
    | ($r.cwd // "") as $recordCwd
    | ($r.sessionFile // $r.session_file // "") as $sessionFile
    | ($r.sessionId // $r.session_id // "") as $sessionId
    | ($r.pid // empty | strval) as $pid
    | select($recordPane == $pane_id)
    | select(($pane_cwd == "") or ($recordCwd == "") or ($recordCwd == $pane_cwd))
    | select(($sessionFile != "") or ($sessionId != ""))
    | {session: (if $sessionFile != "" then $sessionFile else $sessionId end), sessionId: $sessionId, sessionFile: $sessionFile, cwd: $recordCwd, pid: $pid, runtime: ($r.runtime // "zellij"), source: ($r.source // "unknown")}
  ' "$record" 2>/dev/null || return 1
}

command -v jq >/dev/null 2>&1 || { log "jq is required"; exit 1; }
ZELLIJ_BIN="${ZELLIJ_BIN:-zellij}"
command -v "$ZELLIJ_BIN" >/dev/null 2>&1 || { log "$ZELLIJ_BIN is required"; exit 1; }

panes_file="$tmpdir/panes.json"
tabs_file="$tmpdir/tabs.json"
processes_file="$tmpdir/processes.json"
sessions_file="$tmpdir/sessions.jsonl"
layout_tmp="$tmpdir/layout.kdl"

"$ZELLIJ_BIN" action list-panes --json --all --state --tab --command > "$panes_file"
"$ZELLIJ_BIN" action list-tabs --json --all > "$tabs_file"
"$ZELLIJ_BIN" action dump-layout > "$layout_tmp" || :
assistant_processes_json > "$processes_file"

pane_count=$(jq '[.[] | select(.is_plugin == false)] | length' "$panes_file")
proc_count=$(jq 'length' "$processes_file")
log "inspecting $pane_count terminal pane(s), $proc_count assistant process candidate(s)"

while IFS= read -r pane_b64; do
  pane_json=$(printf '%s' "$pane_b64" | base64 --decode)
  pane_id=$(jq -r '.id' <<< "$pane_json")
  tab_name=$(jq -r '.tab_name // empty' <<< "$pane_json")
  title=$(jq -r '.title // empty' <<< "$pane_json")
  pane_cwd=$(jq -r '.pane_cwd // empty' <<< "$pane_json")
  pane_command=$(jq -r '.pane_command // .terminal_command // empty' <<< "$pane_json")

  if [ -z "$pane_cwd" ] && [[ "$tab_name" == pi-* ]]; then
    guessed_cwd="$HOME/code/${tab_name#pi-}"
    [ -d "$guessed_cwd" ] && pane_cwd="$guessed_cwd"
  fi

  tool=$(detect_tool "$pane_command")
  if [ -z "$tool" ]; then
    tool=$(detect_tool "$title")
  fi
  [ -n "$tool" ] || continue

  effective_cwd="$pane_cwd"
  session_result=""
  session_id=""
  session_source=""
  pid="0"
  proc_json=$(jq -cn --arg tool "$tool" --arg args "$pane_command" --arg cwd "$effective_cwd" '{pid:null, ppid:null, tool:$tool, args:$args, cwd:$cwd, match:"unmatched"}')

  if [ "$tool" = "pi" ]; then
    record_path=$(find_pi_zellij_record "$pane_id" || true)
    if [ -n "$record_path" ]; then
      record_json=$(extract_pi_record_session "$record_path" "$pane_id" "$pane_cwd" || true)
      if [ -n "$record_json" ]; then
        record_pid=$(jq -r '.pid // empty' <<< "$record_json")
        record_cwd=$(jq -r '.cwd // empty' <<< "$record_json")
        record_session_file=$(jq -r '.sessionFile // empty' <<< "$record_json")
        record_session_id=$(jq -r '.sessionId // empty' <<< "$record_json")
        record_basename=$(basename "$record_path")
        if [ -n "$record_pid" ] && ! live_pid "$record_pid"; then
          log "pane terminal_$pane_id (pi): ignoring stale active-session record $record_basename pid=$record_pid"
        elif [ -n "$record_session_file" ] && [ ! -f "$record_session_file" ] && [ -z "$record_session_id" ]; then
          log "pane terminal_$pane_id (pi): ignoring active-session record $record_basename with missing sessionFile=$record_session_file and no sessionId fallback"
        else
          if [ -n "$record_session_file" ] && [ -f "$record_session_file" ]; then
            session_id="$record_session_file"
          elif [ -n "$record_session_file" ] && [ ! -f "$record_session_file" ]; then
            session_id="$record_session_id"
            log "pane terminal_$pane_id (pi): active-session record $record_basename has missing sessionFile=$record_session_file, falling back to sessionId"
          else
            session_id="$record_session_id"
          fi
          case "$record_basename" in
            zellij-pane-*) session_source="pi-active-session-publisher" ;;
            *) session_source="zellij-pane-state-legacy" ;;
          esac
          effective_cwd="${record_cwd:-$pane_cwd}"
          proc_json=$(jq -cn --arg record_path "$record_path" --arg pid "$record_pid" --arg cwd "$effective_cwd" '{pid: (if $pid == "" then null else ($pid|tonumber? // null) end), ppid:null, tool:"pi", args:"pi", cwd:$cwd, match:"pi-active-session-record", record_path:$record_path}')
          log "pane terminal_$pane_id (pi cwd=$effective_cwd): using active-session record $record_basename"
        fi
      else
        log "pane terminal_$pane_id (pi): active-session record $(basename "$record_path") failed validation"
      fi
    fi
  fi

  if [ -z "$session_id" ]; then
    candidates=$(jq -c --arg tool "$tool" --arg cwd "$pane_cwd" '
      [.[] | select(.tool == $tool) | select(($cwd == "") or (.cwd == $cwd) or (.cwd == ""))]
    ' "$processes_file")
    candidate_count=$(jq 'length' <<< "$candidates")
    if [ "$candidate_count" -eq 0 ]; then
      log "pane terminal_$pane_id ($tool cwd=$pane_cwd): no matching assistant process"
      continue
    fi

    if [ "$candidate_count" -gt 1 ]; then
      exact=$(jq -c --arg cmd "$pane_command" '[.[] | select(.args == $cmd or (.args | startswith($cmd + " ")))]' <<< "$candidates")
      exact_count=$(jq 'length' <<< "$exact")
      if [ "$exact_count" -eq 1 ]; then
        candidates="$exact"
        candidate_count=1
      fi
    fi

    if [ "$candidate_count" -gt 1 ]; then
      # Zellij does not expose pane PIDs, so multiple same-tool/same-cwd
      # processes can be ambiguous. For tools with cwd-based native stores
      # (Pi/OpenCode/Codex), try a pane-only fallback before skipping.
      effective_cwd="$pane_cwd"
      session_result=$(extract_session_for_tool "$tool" "0" "$pane_command" "$effective_cwd" "$STATE_DIR" || true)
      if [ -n "$session_result" ]; then
        proc_json=$(jq -cn --arg tool "$tool" --arg args "$pane_command" --arg cwd "$effective_cwd" '{pid:null, ppid:null, tool:$tool, args:$args, cwd:$cwd, match:"pane-only-ambiguous-fallback"}')
        pid="0"
        log "pane terminal_$pane_id ($tool cwd=$pane_cwd): used pane-only fallback despite $candidate_count process candidates"
      else
        log "pane terminal_$pane_id ($tool cwd=$pane_cwd): ambiguous process match ($candidate_count candidates), skipping"
        continue
      fi
    else
      proc_json=$(jq -c '.[0]' <<< "$candidates")
      pid=$(jq -r '.pid' <<< "$proc_json")
      args=$(jq -r '.args' <<< "$proc_json")
      proc_cwd=$(jq -r '.cwd // empty' <<< "$proc_json")
      effective_cwd="${pane_cwd:-$proc_cwd}"
      session_result=$(extract_session_for_tool "$tool" "$pid" "$args" "$effective_cwd" "$STATE_DIR" || true)
    fi

    if [ -z "$session_result" ]; then
      # Some assistants (notably a freshly opened Pi with no user turn yet) do
      # not have a persisted session id. Keep a placeholder so the pane layout
      # and configured assistant command still resurrect instead of vanishing.
      session_id=""
      session_source="no-session-yet"
      log "pane terminal_$pane_id ($tool pid=$pid cwd=$effective_cwd): no session id yet, saving command-only placeholder"
    else
      session_id=${session_result%%$'\t'*}
      session_source=${session_result#*$'\t'}
    fi
  fi

  restore_command=$(restore_command_json "$tool" "$session_id")
  jq -cn \
    --arg tool "$tool" \
    --arg session_id "$session_id" \
    --arg session_source "$session_source" \
    --arg cwd "$effective_cwd" \
    --argjson pane "$pane_json" \
    --argjson process "$proc_json" \
    --argjson restore_command "$restore_command" \
    '{tool:$tool, session_id:$session_id, session_source:$session_source, cwd:$cwd, pane:$pane, process:$process, restore:{mode:"in_place", command:$restore_command}}' \
    >> "$sessions_file"
  log "captured $tool session for terminal_$pane_id from $session_source"
done < <(jq -r '.[] | select(.is_plugin == false) | @base64' "$panes_file")

if [ -f "$sessions_file" ]; then
  jq -s \
    --arg version "1" \
    --arg saved_at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg zellij_session "$(zellij_session_name)" \
    --slurpfile panes "$panes_file" \
    --slurpfile tabs "$tabs_file" \
    '{version:($version|tonumber), saved_at:$saved_at, zellij_session:$zellij_session, panes:$panes[0], tabs:$tabs[0], sessions:.}' \
    "$sessions_file" > "$OUTPUT_FILE.tmp"
else
  jq -n \
    --arg version "1" \
    --arg saved_at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg zellij_session "$(zellij_session_name)" \
    --slurpfile panes "$panes_file" \
    --slurpfile tabs "$tabs_file" \
    '{version:($version|tonumber), saved_at:$saved_at, zellij_session:$zellij_session, panes:$panes[0], tabs:$tabs[0], sessions:[]}' \
    > "$OUTPUT_FILE.tmp"
fi

new_count=$(jq '.sessions | length' "$OUTPUT_FILE.tmp")
old_count=$(json_count "$OUTPUT_FILE")
good_count=$(json_count "$LAST_GOOD_FILE")
if [ "${ZELLIJ_ASSISTANT_RESURRECT_FORCE_SAVE:-}" != 1 ] && [ "$new_count" -le 2 ] && { [ "$old_count" -ge 3 ] || [ "$good_count" -ge 3 ]; }; then
  log "refusing suspicious downgrade new=$new_count current=$old_count last_good=$good_count"
  rm -f "$OUTPUT_FILE.tmp"
  exit 2
fi

mv "$OUTPUT_FILE.tmp" "$OUTPUT_FILE"
cp -f "$layout_tmp" "$LAYOUT_FILE" 2>/dev/null || true
if [ "$new_count" -gt 0 ]; then
  cp -f "$OUTPUT_FILE" "$LAST_GOOD_FILE"
fi
log "saved $new_count assistant session(s) to $OUTPUT_FILE"
printf '%s\n' "$OUTPUT_FILE"
