#!/usr/bin/env bash
set -euo pipefail

# End-to-end tmux-resurrect + tmux-assistant-resurrect Pi session test.
# Runs on an isolated tmux socket and temporary HOME, so the live tmux server,
# ~/.tmux/resurrect, and real Pi sessions are not modified.

TMUX_BIN="${TMUX_BIN:-tmux}"
RESURRECT_PLUGIN_DIR="${RESURRECT_PLUGIN_DIR:-$HOME/.config/tmux/plugins/tmux-resurrect}"
ASSIST_PLUGIN_DIR="${ASSIST_PLUGIN_DIR:-$HOME/.config/tmux/plugins/tmux-assistant-resurrect}"
SAFE_SAVE="${SAFE_SAVE:-$HOME/.config/tmux/scripts/tmux-resurrect-save-safe.sh}"
TEST_TMUX_REAL="${TMUX_REAL:-$HOME/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux}"
if [[ ! -x "$TEST_TMUX_REAL" ]]; then
  TEST_TMUX_REAL="$(command -v "$TMUX_BIN")"
fi
TEST_NAME="pi-session-chain-test-$$"
TMP_DIR="$(mktemp -d -t pi-session-chain.XXXXXX)"
TMP_HOME="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/home")"
TMP_BIN="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/bin")"
AGENT_DIR="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/pi-agent")"
RESURRECT_DIR="$TMP_HOME/.tmux/resurrect"
CONF_FILE="$TMP_DIR/tmux.conf"
SESSION_FILE="$AGENT_DIR/sessions/test-cwd/session-123.jsonl"
TEST_CWD="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/project")"

cleanup() {
  "$TMUX_BIN" -L "$TEST_NAME" kill-server >/dev/null 2>&1 || true
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

fail() { echo "ASSERTION FAILED: $*" >&2; exit 1; }
assert_file() { [[ -f "$1" ]] || fail "missing file: $1"; }
assert_contains() {
  local needle="$1" haystack="$2" label="$3"
  grep -Fq "$needle" <<<"$haystack" || fail "expected $label to contain: $needle\n--- $label ---\n$haystack"
}

for path in "$RESURRECT_PLUGIN_DIR/scripts/save.sh" "$RESURRECT_PLUGIN_DIR/scripts/restore.sh" \
            "$ASSIST_PLUGIN_DIR/scripts/save-assistant-sessions.sh" "$ASSIST_PLUGIN_DIR/scripts/restore-assistant-sessions.sh" \
            "$SAFE_SAVE"; do
  [[ -x "$path" ]] || fail "missing executable: $path"
done

mkdir -p "$TMP_HOME" "$TMP_BIN" "$AGENT_DIR/runtime/active-sessions" "$(dirname "$SESSION_FILE")" "$TEST_CWD" "$RESURRECT_DIR"
cat >"$SESSION_FILE" <<JSON
{"type":"session_meta","payload":{"id":"session-123","timestamp":"2026-01-01T00:00:00.000Z","cwd":"$TEST_CWD"}}
JSON

cat >"$TMP_BIN/pi" <<'FAKEPI'
#!/usr/bin/env bash
set -euo pipefail
session=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --session) session="${2:-}"; shift 2 ;;
    --session=*) session="${1#--session=}"; shift ;;
    *) shift ;;
  esac
done
safe=$(printf '%s' "${TMUX_PANE:-none}" | tr -c 'A-Za-z0-9_.-' '_')
agent_dir="${PI_CODING_AGENT_DIR:?PI_CODING_AGENT_DIR missing}"
mkdir -p "$agent_dir/runtime/active-sessions"
cat >"$agent_dir/runtime/active-sessions/tmux-pane-${safe}.json" <<JSON
{"type":"active_session","version":1,"tool":"pi","pid":$$,"ppid":$PPID,"tmuxPane":"${TMUX_PANE:-}","cwd":"$(pwd)","sessionFile":"$session","sessionId":"session-123","updatedAt":"2026-01-01T00:00:00.000Z"}
JSON
echo "FAKE_PI_STARTED session=$session cwd=$(pwd) pane=${TMUX_PANE:-none}"
sleep 300
FAKEPI
chmod +x "$TMP_BIN/pi"

cat >"$CONF_FILE" <<EOF
set -g default-shell /bin/bash
set -g default-command 'env HOME="$TMP_HOME" PATH="$TMP_BIN:$PATH" TMUX_REAL="$TEST_TMUX_REAL" PI_CODING_AGENT_DIR="$AGENT_DIR" /bin/bash'
set-environment -g HOME '$TMP_HOME'
set-environment -g PATH '$TMP_BIN:$PATH'
set-environment -g TMUX_REAL '$TEST_TMUX_REAL'
set-environment -g PI_CODING_AGENT_DIR '$AGENT_DIR'
set -g @resurrect-dir '$RESURRECT_DIR'
set -g @resurrect-capture-pane-contents 'on'
set -g @resurrect-processes 'ssh mosh-client'
set -g @resurrect-hook-post-save-all "HOME='$TMP_HOME' PATH='$TMP_BIN:$PATH' TMUX_REAL='$TEST_TMUX_REAL' PI_CODING_AGENT_DIR='$AGENT_DIR' bash '$ASSIST_PLUGIN_DIR/scripts/save-assistant-sessions.sh'"
set -g @resurrect-hook-post-restore-all "HOME='$TMP_HOME' PATH='$TMP_BIN:$PATH' TMUX_REAL='$TEST_TMUX_REAL' PI_CODING_AGENT_DIR='$AGENT_DIR' bash '$ASSIST_PLUGIN_DIR/scripts/restore-assistant-sessions.sh'"
run-shell '$RESURRECT_PLUGIN_DIR/resurrect.tmux'
EOF

# 1. Start fake Pi with a known --session JSONL.
"$TMUX_BIN" -L "$TEST_NAME" -f "$CONF_FILE" new-session -d -s chain -n agent -c "$TEST_CWD"
sleep 0.3
"$TMUX_BIN" -L "$TEST_NAME" send-keys -t chain:0.0 "'$TMP_BIN/pi' --session '$SESSION_FILE'" C-m
sleep 0.8
pane_pid="$("$TMUX_BIN" -L "$TEST_NAME" display-message -p -t chain:0.0 '#{pane_pid}')"
children="$(ps -ao ppid,args | awk -v p="$pane_pid" '$1 == p { $1=""; print }')"
assert_contains "pi --session $SESSION_FILE" "$children" "pre-save fake pi process"

# 2. Save through the safe wrapper. This must produce both tmux layout and assistant sidecar.
"$TMUX_BIN" -L "$TEST_NAME" run-shell "HOME='$TMP_HOME' PATH='$TMP_BIN:$PATH' TMUX_REAL='$TEST_TMUX_REAL' PI_CODING_AGENT_DIR='$AGENT_DIR' TMUX_RESURRECT_REAL_SAVE='$RESURRECT_PLUGIN_DIR/scripts/save.sh' '$SAFE_SAVE' quiet"
sleep 1.2
last="$(readlink "$RESURRECT_DIR/last" 2>/dev/null || true)"
[[ -n "$last" ]] || fail "resurrect last symlink was not created"
assert_file "$RESURRECT_DIR/$last"
grep -q $'^pane\t' "$RESURRECT_DIR/$last" || fail "saved tmux snapshot has no pane lines"
grep -q $'^window\t' "$RESURRECT_DIR/$last" || fail "saved tmux snapshot has no window lines"
assert_file "$RESURRECT_DIR/assistant-sessions.json"
sidecar="$(jq -r '.sessions[] | select(.tool=="pi") | [.pane,.cwd,.session_id] | @tsv' "$RESURRECT_DIR/assistant-sessions.json")"
assert_contains "chain:0.0" "$sidecar" "assistant sidecar"
assert_contains "$TEST_CWD" "$sidecar" "assistant sidecar"
assert_contains "$SESSION_FILE" "$sidecar" "assistant sidecar"

# 3. Kill and restore on the same isolated socket.
"$TMUX_BIN" -L "$TEST_NAME" kill-server
sleep 0.3
"$TMUX_BIN" -L "$TEST_NAME" -f "$CONF_FILE" new-session -d -s bootstrap -n shell -c "$TMP_DIR"
sleep 0.3
"$TMUX_BIN" -L "$TEST_NAME" run-shell "HOME='$TMP_HOME' PATH='$TMP_BIN:$PATH' TMUX_REAL='$TEST_TMUX_REAL' PI_CODING_AGENT_DIR='$AGENT_DIR' '$RESURRECT_PLUGIN_DIR/scripts/restore.sh'"
sleep 3

restored_panes="$("$TMUX_BIN" -L "$TEST_NAME" list-panes -a -F '#{session_name}:#{window_index}.#{pane_index} pid=#{pane_pid} cmd=#{pane_current_command} cwd=#{pane_current_path}')"
assert_contains "chain:0.0" "$restored_panes" "restored panes"
restored_pid="$("$TMUX_BIN" -L "$TEST_NAME" display-message -p -t chain:0.0 '#{pane_pid}')"
restored_children="$(ps -ao ppid,args | awk -v p="$restored_pid" '$1 == p { $1=""; print }')"
assert_contains "pi --session $SESSION_FILE" "$restored_children" "restored fake pi process"
restore_log="$(cat "$RESURRECT_DIR/assistant-restore.log" 2>/dev/null || true)"
assert_contains "restored 1 of 1 assistant session(s)" "$restore_log" "assistant restore log"

echo "ok: full Pi tmux save/sidecar/restore chain works"
echo "  snapshot: $last"
echo "  sidecar:  $(jq -c '.sessions[0] | {pane,tool,cwd,session_id}' "$RESURRECT_DIR/assistant-sessions.json")"
