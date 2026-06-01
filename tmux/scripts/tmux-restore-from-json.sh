#!/usr/bin/env bash
# Additively restore missing tmux sessions/windows from an independent JSON snapshot.
# Safe-by-default: dry-run unless --apply is passed. Never deletes or renames
# existing tmux objects.
set -euo pipefail

SNAPSHOT_DIR="${TMUX_SNAPSHOT_DIR:-$HOME/.local/state/tmux/snapshots}"
SNAPSHOT="${TMUX_SNAPSHOT_FILE:-$SNAPSHOT_DIR/latest.json}"
MODE="dry-run"
SESSION_FILTER=""
DEDUPE_BY_CWD=0
TMUX_BIN_STR="${TMUX_BIN:-tmux}"

usage() {
  cat <<'EOF'
Usage: tmux-restore-from-json.sh [--dry-run|--apply] [--snapshot PATH|--last-good] [--session NAME] [--dedupe-by-cwd]

Additively recreate missing tmux sessions/windows from a JSON snapshot produced by
 tmux-snapshot-json.sh. Existing windows are not modified or removed.

Options:
  --dry-run       Print planned actions without changing tmux (default)
  --apply         Create missing sessions/windows
  --snapshot PATH Read this snapshot instead of ~/.local/state/tmux/snapshots/latest.json
  --last-good     Restore from ~/.local/state/tmux/snapshots/last-good.json
  --session NAME  Restore only one session
  --dedupe-by-cwd Also skip windows when any live window in the same session has the same cwd
  -h, --help      Show this help
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --apply) MODE="apply" ;;
    --snapshot) SNAPSHOT="${2:?--snapshot requires a path}"; shift ;;
    --last-good) SNAPSHOT="$SNAPSHOT_DIR/last-good.json" ;;
    --session) SESSION_FILTER="${2:?--session requires a name}"; shift ;;
    --dedupe-by-cwd) DEDUPE_BY_CWD=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if [ ! -f "$SNAPSHOT" ]; then
  echo "snapshot not found: $SNAPSHOT" >&2
  exit 1
fi

python3 - "$MODE" "$SNAPSHOT" "$SESSION_FILTER" "$TMUX_BIN_STR" "$DEDUPE_BY_CWD" <<'PY'
import json
import os
import shlex
import subprocess
import sys

mode, snapshot_path, session_filter, tmux_bin_str, dedupe_by_cwd_raw = sys.argv[1:6]
dedupe_by_cwd = dedupe_by_cwd_raw == "1"
tmux_cmd = shlex.split(tmux_bin_str) or ["tmux"]
US = "\x1f"

with open(snapshot_path, "r", encoding="utf-8") as fh:
    snapshot = json.load(fh)

def tmux(*args, check=False):
    env = os.environ.copy()
    if "-L" in tmux_cmd or "-S" in tmux_cmd:
        env.pop("TMUX", None)
    proc = subprocess.run([*tmux_cmd, *args], text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
    if check and proc.returncode != 0:
        raise RuntimeError(proc.stderr.strip() or f"tmux {' '.join(args)} failed")
    return proc

def lines(proc):
    return proc.stdout.splitlines() if proc.stdout else []

def shell_for(cwd):
    return os.environ.get("SHELL") or "/bin/zsh"

live_sessions = set()
for line in lines(tmux("list-sessions", "-F", "#{session_name}")):
    live_sessions.add(line)

live_windows = set()
live_cwds_by_session = {}
fmt = US.join(["#{session_name}", "#{window_name}", "#{pane_current_path}"])
for line in lines(tmux("list-windows", "-a", "-F", fmt)):
    parts = line.split(US)
    while len(parts) < 3:
        parts.append("")
    sess, win, cwd = parts[:3]
    live_windows.add((sess, win, cwd))
    live_cwds_by_session.setdefault(sess, set()).add(cwd)

plans = []
warnings = []
for session in snapshot.get("sessions", []):
    sess_name = session.get("name") or ""
    if not sess_name:
        continue
    if session_filter and sess_name != session_filter:
        continue
    if sess_name.startswith("__"):
        continue

    session_exists = sess_name in live_sessions
    first_created_for_session = False

    for window in sorted(session.get("windows", []), key=lambda w: w.get("index", 0)):
        panes = window.get("panes") or []
        if not panes:
            warnings.append(f"skip {sess_name}:{window.get('index')} {window.get('name','')} reason=no-panes")
            continue
        active = next((p for p in panes if p.get("active")), panes[0])
        cwd = active.get("cwd") or os.path.expanduser("~")
        name = window.get("name") or "zsh"
        index = window.get("index")

        if not os.path.isdir(cwd):
            warnings.append(f"skip {sess_name}:{index} {name} cwd={cwd} reason=cwd-missing")
            continue

        # Duplicate guard: exact window name + cwd in same session OR same cwd in
        # same session only when explicitly requested. Multiple legitimate windows may
        # share a cwd, so the default duplicate check is exact session/name/cwd.
        if (sess_name, name, cwd) in live_windows:
            continue
        if dedupe_by_cwd and cwd in live_cwds_by_session.get(sess_name, set()):
            continue

        if not session_exists and not first_created_for_session:
            plans.append({"action": "new-session", "session": sess_name, "window": name, "cwd": cwd, "index": index})
            session_exists = True
            first_created_for_session = True
            live_sessions.add(sess_name)
            live_windows.add((sess_name, name, cwd))
            live_cwds_by_session.setdefault(sess_name, set()).add(cwd)
        else:
            plans.append({"action": "new-window", "session": sess_name, "window": name, "cwd": cwd, "index": index})
            live_windows.add((sess_name, name, cwd))
            live_cwds_by_session.setdefault(sess_name, set()).add(cwd)

print(f"snapshot={snapshot_path}")
print(f"snapshot_timestamp={snapshot.get('timestamp', 'unknown')}")
print(f"mode={mode}")
if session_filter:
    print(f"session_filter={session_filter}")

if warnings:
    print("warnings:")
    for warning in warnings:
        print(f"  - {warning}")

if not plans:
    print("plan: no missing windows to restore")
    sys.exit(0)

print("plan:")
for i, plan in enumerate(plans, 1):
    print(f"  {i}. {plan['action']} session={plan['session']} window={plan['window']} cwd={plan['cwd']}")

if mode != "apply":
    print("dry-run: no changes made")
    sys.exit(0)

print("applying:")
for plan in plans:
    if plan["action"] == "new-session":
        cmd = ["new-session", "-d", "-s", plan["session"], "-n", plan["window"], "-c", plan["cwd"], shell_for(plan["cwd"])]
    else:
        cmd = ["new-window", "-d", "-t", f"{plan['session']}:", "-n", plan["window"], "-c", plan["cwd"], shell_for(plan["cwd"])]
    proc = tmux(*cmd)
    if proc.returncode == 0:
        print(f"  ok {plan['action']} session={plan['session']} window={plan['window']} cwd={plan['cwd']}")
    else:
        print(f"  fail {plan['action']} session={plan['session']} window={plan['window']} cwd={plan['cwd']} error={proc.stderr.strip()}", file=sys.stderr)
        sys.exit(proc.returncode or 1)
PY
