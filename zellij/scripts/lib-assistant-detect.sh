#!/usr/bin/env bash
# Shared helpers for Zellij assistant resurrection scripts.

# Match assistant binary names in a command line.
detect_tool() {
  local args="$1"
  case "$args" in
    claude|claude\ *|*/claude|*/claude\ *) echo "claude" ;;
    opencode|opencode\ *|*/opencode|*/opencode\ *)
      case "$args" in *"opencode run "*) ;; *) echo "opencode" ;; esac
      ;;
    codex|codex\ *|*/codex|*/codex\ *) echo "codex" ;;
    pi|pi\ *|*/pi|*/pi\ *) echo "pi" ;;
  esac
}

posix_quote() {
  local val="$1"
  val="${val//\'/\'\"\'\"\'}"
  printf "'%s'" "$val"
}

process_cwd() {
  local pid="$1"
  [ -n "$pid" ] || return 1

  if [ -e "/proc/$pid/cwd" ]; then
    readlink "/proc/$pid/cwd" 2>/dev/null && return 0
  fi

  if command -v lsof >/dev/null 2>&1; then
    lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -1 && return 0
  fi

  return 1
}

ps_snapshot() {
  if [ -n "${ZELLIJ_AR_PS_SNAPSHOT_FILE:-}" ] && [ -f "$ZELLIJ_AR_PS_SNAPSHOT_FILE" ]; then
    cat "$ZELLIJ_AR_PS_SNAPSHOT_FILE"
  else
    ps -eo pid=,ppid=,args= 2>/dev/null
  fi
}

assistant_processes_json() {
  local snapshot="${1:-$(ps_snapshot)}"
  local line pid ppid args tool cwd first=1
  printf '['
  while IFS= read -r line; do
    pid=$(printf '%s\n' "$line" | awk '{print $1}')
    ppid=$(printf '%s\n' "$line" | awk '{print $2}')
    args=$(printf '%s\n' "$line" | awk '{print substr($0, index($0,$3))}')
    [ -n "$pid" ] && [ -n "$args" ] || continue
    tool=$(detect_tool "$args")
    [ -n "$tool" ] || continue
    cwd=$(process_cwd "$pid" 2>/dev/null || true)
    [ "$first" = 1 ] || printf ','
    first=0
    jq -cn --arg pid "$pid" --arg ppid "$ppid" --arg tool "$tool" --arg args "$args" --arg cwd "$cwd" \
      '{pid:($pid|tonumber), ppid:($ppid|tonumber? // 0), tool:$tool, args:$args, cwd:$cwd}'
  done <<< "$snapshot"
  printf ']\n'
}

extract_claude_session() {
  local pid="$1" args="$2" state_dir="${3:-}"
  local sid=""
  if [ -n "$state_dir" ] && [ -f "$state_dir/claude-${pid}.json" ]; then
    sid=$(jq -r '.session_id // empty' "$state_dir/claude-${pid}.json" 2>/dev/null || true)
    [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "hook-state"; return 0; }
  fi
  sid=$(printf '%s\n' "$args" | sed -n "s/.*--resume[= ] *\([A-Za-z0-9_-]*\).*/\1/p" | head -1)
  [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "cli-args"; return 0; }
  return 1
}

extract_opencode_session() {
  local pid="$1" args="$2" cwd="${3:-}" state_dir="${4:-}" allow_db="${5:-1}"
  local sid=""
  sid=$(printf '%s\n' "$args" | sed -n 's/.*-s \(ses_[A-Za-z0-9_]*\).*/\1/p' | head -1)
  [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "cli-args"; return 0; }
  sid=$(printf '%s\n' "$args" | sed -n 's/.*--session[= ] *\(ses_[A-Za-z0-9_]*\).*/\1/p' | head -1)
  [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "cli-args"; return 0; }
  if [ -n "$state_dir" ] && [ -f "$state_dir/opencode-${pid}.json" ]; then
    sid=$(jq -r '.session_id // empty' "$state_dir/opencode-${pid}.json" 2>/dev/null || true)
    [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "plugin-state"; return 0; }
  fi
  local db_file="$HOME/.local/share/opencode/opencode.db"
  if [ "$allow_db" = 1 ] && [ -n "$cwd" ] && [ -f "$db_file" ] && command -v python3 >/dev/null 2>&1; then
    sid=$(python3 - "$db_file" "$cwd" <<'PY' 2>/dev/null || true
import sqlite3, sys
try:
    con = sqlite3.connect('file:' + sys.argv[1] + '?mode=ro', uri=True)
    cur = con.cursor()
    cur.execute('SELECT id FROM session WHERE directory = ? ORDER BY time_updated DESC LIMIT 1', (sys.argv[2],))
    row = cur.fetchone()
    if row: print(row[0])
finally:
    try: con.close()
    except Exception: pass
PY
)
    [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "opencode-db"; return 0; }
  fi
  return 1
}

extract_codex_session() {
  local pid="$1" args="$2" cwd="${3:-}"
  local sid=""
  local tags_file="$HOME/.codex/session-tags.jsonl"
  if [ -f "$tags_file" ]; then
    sid=$(grep "\"pid\": *${pid}[,}]" "$tags_file" 2>/dev/null | tail -1 | jq -r '.session // empty' 2>/dev/null || true)
    [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "session-tags"; return 0; }
  fi
  sid=$(printf '%s\n' "$args" | sed -n "s/.*resume  *\([A-Za-z0-9_-]*\).*/\1/p" | head -1)
  [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "cli-args"; return 0; }
  if [ -n "$cwd" ] && command -v python3 >/dev/null 2>&1; then
    sid=$(python3 - "$HOME/.codex" "$cwd" <<'PY' 2>/dev/null || true
import glob, os, sqlite3, sys
home, cwd = sys.argv[1], sys.argv[2]
dbs = sorted(glob.glob(os.path.join(home, 'state_*.sqlite')), key=os.path.getmtime, reverse=True)
for db in dbs[:1]:
    try:
        con = sqlite3.connect(f'file:{db}?mode=ro', uri=True)
        cur = con.cursor()
        cur.execute('SELECT id FROM threads WHERE cwd = ? AND archived = 0 ORDER BY updated_at DESC LIMIT 1', (cwd,))
        row = cur.fetchone()
        if row:
            print(row[0]); break
    except Exception:
        pass
    finally:
        try: con.close()
        except Exception: pass
PY
)
    [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "codex-db"; return 0; }
  fi
  return 1
}

pi_session_root_for_cwd() {
  local cwd="$1" session_dir="${PI_CODING_AGENT_SESSION_DIR:-}"
  if [ -n "$session_dir" ]; then
    printf '%s\n' "$session_dir"
    return
  fi
  local agent_dir="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
  local safe="--${cwd#/}--"
  safe="${safe//\//-}"
  safe="${safe//\\/-}"
  safe="${safe//:/-}"
  printf '%s/sessions/%s\n' "$agent_dir" "$safe"
}

extract_pi_session() {
  local _pid="$1" args="$2" cwd="${3:-}"
  local sid=""
  sid=$(python3 - "$args" "$cwd" <<'PY' 2>/dev/null || true
import shlex, sys
args, cwd = sys.argv[1], sys.argv[2]
try: tokens = shlex.split(args)
except Exception: tokens = args.split()
for i, tok in enumerate(tokens):
    if tok == '--session' and i + 1 < len(tokens): print(tokens[i+1] + '\tcli-args'); sys.exit(0)
    if tok.startswith('--session='): print(tok.split('=', 1)[1] + '\tcli-args'); sys.exit(0)
    if tok == '--session-id' and i + 1 < len(tokens): print(tokens[i+1] + '\tcli-session-id'); sys.exit(0)
    if tok.startswith('--session-id='): print(tok.split('=', 1)[1] + '\tcli-session-id'); sys.exit(0)
PY
)
  [ -n "$sid" ] && { printf '%s\n' "$sid"; return 0; }
  [ -n "$cwd" ] || return 1
  local root
  root=$(pi_session_root_for_cwd "$cwd")
  [ -d "$root" ] || return 1
  sid=$(python3 - "$root" "$cwd" <<'PY' 2>/dev/null || true
import json, sys
from pathlib import Path
root, cwd = Path(sys.argv[1]), sys.argv[2]
candidates = []
for path in root.glob('*.jsonl'):
    try:
        st = path.stat()
        matches = 0
        with path.open('r', encoding='utf-8') as f:
            for line in f:
                if not line.strip(): continue
                obj = json.loads(line)
                if obj.get('type') == 'session' and obj.get('cwd') == cwd: matches = 1
                break
        candidates.append((matches, st.st_mtime, str(path)))
    except Exception:
        pass
if candidates:
    print(max(candidates)[2])
PY
)
  [ -n "$sid" ] && { printf '%s\t%s\n' "$sid" "inferred-cwd"; return 0; }
  return 1
}

extract_session_for_tool() {
  local tool="$1" pid="$2" args="$3" cwd="${4:-}" state_dir="${5:-}"
  case "$tool" in
    claude) extract_claude_session "$pid" "$args" "$state_dir" ;;
    opencode) extract_opencode_session "$pid" "$args" "$cwd" "$state_dir" ;;
    codex) extract_codex_session "$pid" "$args" "$cwd" ;;
    pi) extract_pi_session "$pid" "$args" "$cwd" ;;
    *) return 1 ;;
  esac
}

restore_command_json() {
  local tool="$1" session_id="${2:-}"
  if [ -z "$session_id" ]; then
    case "$tool" in
      claude) jq -cn '["claude"]' ;;
      opencode) jq -cn '["opencode"]' ;;
      codex) jq -cn '["codex"]' ;;
      pi) jq -cn '["zsh", "-lic", "exec pi"]' ;;
      *) return 1 ;;
    esac
    return
  fi

  case "$tool" in
    claude) jq -cn --arg sid "$session_id" '["claude", "--resume", $sid]' ;;
    opencode) jq -cn --arg sid "$session_id" '["opencode", "-s", $sid]' ;;
    codex) jq -cn --arg sid "$session_id" '["codex", "resume", $sid]' ;;
    pi)
      local quoted_sid pi_session_flag
      quoted_sid=$(posix_quote "$session_id")
      if [ -f "$session_id" ] || [[ "$session_id" == */* ]]; then
        pi_session_flag="--session"
      else
        pi_session_flag="--session-id"
      fi
      jq -cn --arg cmd "exec pi $pi_session_flag $quoted_sid" '["zsh", "-lic", $cmd]'
      ;;
    *) return 1 ;;
  esac
}
