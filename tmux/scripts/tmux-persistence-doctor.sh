#!/usr/bin/env bash
# Read-only diagnostics for tmux persistence, crash recovery, and snapshot health.
set -euo pipefail

TMUX_BIN_STR="${TMUX_BIN:-tmux}"
SNAPSHOT_DIR="${TMUX_SNAPSHOT_DIR:-$HOME/.local/state/tmux/snapshots}"
RESURRECT_DIR="${TMUX_RESURRECT_DIR:-$HOME/.tmux/resurrect}"
CRASH_DIR="${TMUX_CRASH_DIR:-$HOME/Library/Logs/DiagnosticReports}"
TOP_N="${TMUX_DOCTOR_TOP_N:-10}"

hr() { printf '\n== %s ==\n' "$*"; }
info() { printf '%s\n' "$*"; }
exists() { [ -e "$1" ]; }

run_tmux() {
  # shellcheck disable=SC2086 # TMUX_BIN_STR intentionally supports e.g. "tmux -L name".
  env -u TMUX $TMUX_BIN_STR "$@" 2>/dev/null || true
}

json_metrics() {
  local label="$1" file="$2"
  if [ ! -f "$file" ]; then
    printf '%-10s missing path=%s\n' "$label" "$file"
    return 0
  fi
  python3 - "$label" "$file" <<'PY'
import json, sys
label, path = sys.argv[1:3]
generic = {"", "zsh", "bash", "sh", "fish", "dash", "ksh", "tcsh", "csh", "nu", "node", "python", "python3", "ruby", "irb", "nvim", "vim", "vi"}
try:
    with open(path, encoding="utf-8") as fh:
        snap = json.load(fh)
except Exception as exc:
    print(f"{label:<10} invalid path={path} error={type(exc).__name__}: {exc}")
    raise SystemExit(0)
sessions = snap.get("sessions") or []
windows = [w for s in sessions for w in (s.get("windows") or [])]
panes = [p for w in windows for p in (w.get("panes") or [])]
names = [str(w.get("name") or "") for w in windows]
non_generic = [n for n in names if n.lower() not in generic]
print(f"{label:<10} ts={snap.get('timestamp','unknown')} sessions={len(sessions)} windows={len(windows)} panes={len(panes)} non_generic_names={len(non_generic)} path={path}")
PY
}

crash_summary() {
  local latest=""
  latest=$(ls -t "$CRASH_DIR"/*tmux*.ips 2>/dev/null | head -1 || true)
  if [ -z "$latest" ]; then
    info "no tmux crash reports found in $CRASH_DIR"
    return 0
  fi
  python3 - "$latest" <<'PY'
import json, re, sys
path = sys.argv[1]
text = open(path, encoding="utf-8", errors="replace").read()
first = text.splitlines()[0] if text else "{}"
try:
    header = json.loads(first)
except Exception:
    header = {}
frames = re.findall(r'"symbol":"([^"]+)"', text)
interesting = [s for s in frames if any(k in s for k in ("cmd_copy_mode", "window_copy", "grid_", "screen_reinit", "malloc"))]
indicator = re.search(r'"indicator"\s*:\s*"([^"]+)"', text)
by_pid = re.search(r'"byPid"\s*:\s*(\d+)', text)
launch = re.search(r'"procLaunch"\s*:\s*"([^"]+)"', text)
print(f"latest={path}")
print(f"timestamp={header.get('timestamp','unknown')} signal={indicator.group(1) if indicator else 'unknown'} byPid={by_pid.group(1) if by_pid else 'unknown'} launch={launch.group(1) if launch else 'unknown'}")
if interesting:
    print("signature=" + " -> ".join(interesting[:8]))
else:
    print("signature=unknown")
PY
}

copy_mode_summary() {
  local log="${TMUX_AUDIT_DIR:-$HOME/.local/state/tmux-audit}/copy-mode-enter.log"
  if [ ! -f "$log" ]; then
    info "no copy-mode entry log yet: $log"
    return 0
  fi
  info "log=$log"
  tail -24 "$log" 2>/dev/null || true
}

resurrect_summary() {
  if [ ! -d "$RESURRECT_DIR" ]; then
    info "resurrect dir missing: $RESURRECT_DIR"
    return 0
  fi
  local last last_good
  last=$(readlink "$RESURRECT_DIR/last" 2>/dev/null || true)
  last_good=$(readlink "$RESURRECT_DIR/last-good" 2>/dev/null || true)
  info "dir=$RESURRECT_DIR"
  info "last=${last:-missing}"
  info "last-good=${last_good:-missing}"
  local files=()
  while IFS= read -r f; do files+=("$f"); done < <(ls -t "$RESURRECT_DIR"/tmux_resurrect_*.txt 2>/dev/null | head -8 || true)
  if [ "${#files[@]}" -eq 0 ]; then
    info "no tmux_resurrect_*.txt files found"
    return 0
  fi
  printf '%-34s %7s %7s %s\n' "file" "windows" "panes" "status"
  local f w p status
  for f in "${files[@]}"; do
    w=$(grep -c $'^window\t' "$f" 2>/dev/null || true)
    p=$(grep -c $'^pane\t' "$f" 2>/dev/null || true)
    status="ok"
    if [ "${w:-0}" = "0" ] || [ "${p:-0}" = "0" ]; then status="bad/state-only?"; fi
    printf '%-34s %7s %7s %s\n' "$(basename "$f")" "${w:-0}" "${p:-0}" "$status"
  done
}

pane_history_summary() {
  local raw
  raw=$(run_tmux list-panes -a -F '#{session_name}:#{window_index}.#{pane_index}|#{history_size}|#{pane_current_command}|#{pane_title}|#{pane_current_path}')
  if [ -z "$raw" ]; then
    info "tmux server unavailable or no panes"
    return 0
  fi
  local tmp
  tmp=$(mktemp)
  printf '%s\n' "$raw" > "$tmp"
  python3 - "$TOP_N" "$tmp" <<'PY'
import sys
n = int(sys.argv[1])
path = sys.argv[2]
rows=[]
for line in open(path, encoding="utf-8", errors="replace"):
    parts=line.rstrip('\n').split('|',4)
    if len(parts)<5: continue
    target,hist,cmd,title,cwd=parts
    try: hist_i=int(hist or 0)
    except ValueError: hist_i=0
    rows.append((hist_i,target,cmd,title,cwd))
rows.sort(reverse=True)
print(f"top {min(n,len(rows))} panes by history_size")
for hist,target,cmd,title,cwd in rows[:n]:
    print(f"{hist:7d} {target:<18} cmd={cmd:<8} title={title[:36]!r} cwd={cwd}")
print("\nRead-only suggestions:")
print("  clear one suspected pane history: tmux clear-history -t <target>")
print("  inspect a pane target first:       tmux capture-pane -p -t <target> -S -80")
print("  restore from protected JSON:       ~/.config/tmux/scripts/tmux-restore-from-json.sh --dry-run --last-good")
PY
  rm -f "$tmp"
}

hr "tmux server"
info "tmux_bin=$TMUX_BIN_STR"
version=$(run_tmux -V || true)
[ -n "$version" ] && info "client=$version" || info "client=unavailable"
server=$(run_tmux display-message -p 'pid=#{pid} version=#{version} socket=#{socket_path} session=#{session_name}' || true)
[ -n "$server" ] && info "server=$server" || info "server=unavailable"
mouse=$(run_tmux show -gv mouse || true)
history=$(run_tmux show -gv history-limit || true)
[ -n "$mouse$history" ] && info "mouse=${mouse:-unknown} history-limit=${history:-unknown}"

hr "latest crash report"
crash_summary

hr "recent copy-mode entry attempts"
copy_mode_summary

hr "JSON snapshots"
json_metrics "latest" "$SNAPSHOT_DIR/latest.json"
json_metrics "last-good" "$SNAPSHOT_DIR/last-good.json"
if exists "$SNAPSHOT_DIR/promotion.log"; then
  info "promotion log tail:"
  tail -8 "$SNAPSHOT_DIR/promotion.log" 2>/dev/null || true
fi

hr "tmux-resurrect saves"
resurrect_summary

hr "pane scrollback"
pane_history_summary

hr "doctor result"
info "read-only check complete"
