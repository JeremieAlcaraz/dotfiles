#!/usr/bin/env bash
# Capture the current tmux workspace into an independent JSON snapshot.
# This is intentionally separate from tmux-resurrect so a resurrect state-only
# save cannot be the only record of the live workspace.
set -euo pipefail

STATE_DIR="${TMUX_SNAPSHOT_DIR:-$HOME/.local/state/tmux/snapshots}"
DENY_REGEX="${TMUX_SNAPSHOT_DENY_REGEX:-^(__kitty_restore_bootstrap|__ghostty_restore_bootstrap|ghosttest|mintest|ghost-|demo$)}"
TMUX_BIN_STR="${TMUX_BIN:-tmux}"
PROMOTE_MODE="${TMUX_SNAPSHOT_PROMOTE:-auto}"
QUIET=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --quiet) QUIET=1 ;;
    --promote-force) PROMOTE_MODE="force" ;;
    --promote-never) PROMOTE_MODE="never" ;;
    -h|--help)
      cat <<'EOF'
Usage: tmux-snapshot-json.sh [--quiet] [--promote-force|--promote-never]

Capture current tmux workspace to latest.json and a timestamped history file.
By default, promote healthy snapshots to last-good.json while rejecting degraded
post-restore states. Use --promote-force after an intentional large workspace
reset, or --promote-never to only write latest/history.
EOF
      exit 0
      ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

mkdir -p "$STATE_DIR"
TMP_FILE="$STATE_DIR/latest.json.tmp.$$"
LATEST_FILE="$STATE_DIR/latest.json"
LAST_GOOD_FILE="$STATE_DIR/last-good.json"
PROMOTION_LOG="$STATE_DIR/promotion.log"
TS_UTC="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
STAMP="$(date -u '+%Y%m%dT%H%M%SZ')"
HISTORY_FILE="$STATE_DIR/$STAMP.json"

cleanup() {
  rm -f "$TMP_FILE"
}
trap cleanup EXIT INT TERM

python3 - "$TMP_FILE" "$TS_UTC" "$DENY_REGEX" "$TMUX_BIN_STR" <<'PY'
import json
import os
import re
import shlex
import subprocess
import sys

out_path, timestamp, deny_regex, tmux_bin_str = sys.argv[1:5]
try:
    deny = re.compile(deny_regex) if deny_regex else None
except re.error as exc:
    raise SystemExit(f"invalid TMUX_SNAPSHOT_DENY_REGEX: {exc}")

US = "\x1f"
TMUX_CMD = shlex.split(tmux_bin_str) or ["tmux"]

def tmux(*args, check=True):
    proc = subprocess.run([*TMUX_CMD, *args], text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if check and proc.returncode != 0:
        raise SystemExit(proc.stderr.strip() or f"tmux {' '.join(args)} failed")
    return proc.stdout.rstrip("\n")

def split_lines(raw):
    if not raw:
        return []
    return raw.splitlines()

def denied(name):
    return bool(deny and deny.search(name or ""))

server = {
    "pid": tmux("display-message", "-p", "#{pid}", check=False),
    "socket_path": tmux("display-message", "-p", "#{socket_path}", check=False),
    "client_tty": tmux("display-message", "-p", "#{client_tty}", check=False),
    "client_session": tmux("display-message", "-p", "#{client_session}", check=False),
    "client_last_session": tmux("display-message", "-p", "#{client_last_session}", check=False),
}

sessions = {}
session_fmt = US.join([
    "#{session_name}", "#{session_id}", "#{session_windows}", "#{session_attached}",
    "#{session_created}", "#{session_grouped}", "#{session_group}",
])
for line in split_lines(tmux("list-sessions", "-F", session_fmt)):
    parts = line.split(US)
    while len(parts) < 7:
        parts.append("")
    name, sid, windows, attached, created, grouped, group = parts[:7]
    if denied(name):
        continue
    sessions[name] = {
        "name": name,
        "id": sid,
        "window_count": int(windows or 0),
        "attached_count": int(attached or 0),
        "created": int(created or 0),
        "grouped": grouped == "1",
        "group": group,
        "windows": [],
    }

window_fmt = US.join([
    "#{session_name}", "#{window_index}", "#{window_id}", "#{window_name}",
    "#{window_active}", "#{window_flags}", "#{window_layout}", "#{window_panes}",
    "#{window_zoomed_flag}", "#{window_last_flag}",
])
window_by_key = {}
for line in split_lines(tmux("list-windows", "-a", "-F", window_fmt)):
    parts = line.split(US)
    while len(parts) < 10:
        parts.append("")
    sess, index, wid, name, active, flags, layout, panes, zoomed, last = parts[:10]
    if sess not in sessions:
        continue
    win = {
        "index": int(index or 0),
        "id": wid,
        "name": name,
        "active": active == "1",
        "flags": flags,
        "layout": layout,
        "pane_count": int(panes or 0),
        "zoomed": zoomed == "1",
        "last": last == "1",
        "panes": [],
    }
    sessions[sess]["windows"].append(win)
    window_by_key[(sess, index)] = win

pane_fmt = US.join([
    "#{session_name}", "#{window_index}", "#{pane_index}", "#{pane_id}",
    "#{pane_active}", "#{pane_current_path}", "#{pane_current_command}",
    "#{pane_pid}", "#{pane_title}", "#{pane_dead}", "#{history_size}",
    "#{cursor_x}", "#{cursor_y}",
])
for line in split_lines(tmux("list-panes", "-a", "-F", pane_fmt)):
    parts = line.split(US)
    while len(parts) < 13:
        parts.append("")
    sess, win_index, pane_index, pane_id, active, cwd, command, pid, title, dead, history, cx, cy = parts[:13]
    win = window_by_key.get((sess, win_index))
    if not win:
        continue
    win["panes"].append({
        "index": int(pane_index or 0),
        "id": pane_id,
        "active": active == "1",
        "cwd": cwd,
        "command": command,
        "pid": int(pid or 0),
        "title": title,
        "dead": dead == "1",
        "history_size": int(history or 0),
        "cursor": {"x": int(cx or 0), "y": int(cy or 0)},
    })

for session in sessions.values():
    session["windows"].sort(key=lambda w: w["index"])
    for window in session["windows"]:
        window["panes"].sort(key=lambda p: p["index"])

snapshot = {
    "version": 1,
    "timestamp": timestamp,
    "reason": os.environ.get("TMUX_SNAPSHOT_REASON", "manual"),
    "server": server,
    "deny_regex": deny_regex,
    "sessions": sorted(sessions.values(), key=lambda s: s["name"]),
}

with open(out_path, "w", encoding="utf-8") as fh:
    json.dump(snapshot, fh, indent=2, sort_keys=True)
    fh.write("\n")
PY

# Validate before publishing. `python -m json.tool` keeps the script independent
# from jq, while tests can still use jq for convenience.
python3 -m json.tool "$TMP_FILE" >/dev/null
mv -f "$TMP_FILE" "$LATEST_FILE"
cp -f "$LATEST_FILE" "$HISTORY_FILE"

python3 - "$LATEST_FILE" "$LAST_GOOD_FILE" "$PROMOTION_LOG" "$PROMOTE_MODE" <<'PY'
import json
import os
import shutil
import sys
from datetime import datetime, timezone

latest_path, last_good_path, log_path, mode = sys.argv[1:5]
GENERIC_WINDOW_NAMES = {
    "", "zsh", "bash", "sh", "fish", "dash", "ksh", "tcsh", "csh", "nu",
    "node", "python", "python3", "ruby", "irb", "nvim", "vim", "vi",
}

def load(path):
    with open(path, "r", encoding="utf-8") as fh:
        return json.load(fh)

def metrics(snapshot):
    sessions = snapshot.get("sessions") or []
    windows = []
    for session in sessions:
        windows.extend(session.get("windows") or [])
    names = [str(window.get("name") or "") for window in windows]
    non_generic = [name for name in names if name.lower() not in GENERIC_WINDOW_NAMES]
    return {
        "sessions": len(sessions),
        "windows": len(windows),
        "non_generic_names": len(non_generic),
        "timestamp": snapshot.get("timestamp", ""),
    }

def log(decision, reason, new, old=None):
    os.makedirs(os.path.dirname(log_path), exist_ok=True)
    ts = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    old_bits = "" if old is None else f" old_sessions={old['sessions']} old_windows={old['windows']} old_non_generic={old['non_generic_names']}"
    with open(log_path, "a", encoding="utf-8") as fh:
        fh.write(
            f"[{ts}] decision={decision} reason={reason} "
            f"new_sessions={new['sessions']} new_windows={new['windows']} new_non_generic={new['non_generic_names']}"
            f"{old_bits}\n"
        )

latest = load(latest_path)
new = metrics(latest)

if mode == "never":
    log("skip", "disabled", new)
    raise SystemExit(0)

if mode == "force":
    shutil.copyfile(latest_path, last_good_path)
    log("promote", "forced", new)
    raise SystemExit(0)

if new["windows"] <= 0:
    log("skip", "empty-snapshot", new)
    raise SystemExit(0)

if not os.path.exists(last_good_path):
    shutil.copyfile(latest_path, last_good_path)
    log("promote", "initial", new)
    raise SystemExit(0)

try:
    old_snapshot = load(last_good_path)
except Exception as exc:
    corrupt_path = f"{last_good_path}.corrupt-{datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')}"
    try:
        shutil.move(last_good_path, corrupt_path)
        reason = f"last-good-corrupt-moved:{type(exc).__name__}"
    except Exception as move_exc:
        reason = f"last-good-corrupt-move-failed:{type(exc).__name__}:{type(move_exc).__name__}"
    shutil.copyfile(latest_path, last_good_path)
    log("promote", reason, new)
    raise SystemExit(0)
old = metrics(old_snapshot)

# Conservative degradation guard: do not let a post-crash/post-restore partial
# state replace a richer known-good snapshot. This intentionally favors recovery
# over tracking deliberate mass window closures; use TMUX_SNAPSHOT_PROMOTE=force
# for intentional resets.
min_sessions = max(1, int(old["sessions"] * 0.8))
min_windows = max(1, int(old["windows"] * 0.8))
min_non_generic = max(0, int(old["non_generic_names"] * 0.7))

if new["sessions"] < min_sessions:
    log("skip", "session-count-regressed", new, old)
    raise SystemExit(0)
if new["windows"] < min_windows:
    log("skip", "window-count-regressed", new, old)
    raise SystemExit(0)
if new["non_generic_names"] < min_non_generic:
    log("skip", "window-names-regressed", new, old)
    raise SystemExit(0)

shutil.copyfile(latest_path, last_good_path)
log("promote", "healthy", new, old)
PY

if [ "$QUIET" -ne 1 ]; then
  printf 'tmux snapshot written: %s\n' "$LATEST_FILE"
  if [ -f "$LAST_GOOD_FILE" ]; then
    printf 'tmux last-good snapshot: %s\n' "$LAST_GOOD_FILE"
  fi
fi
