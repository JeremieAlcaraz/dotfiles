#!/usr/bin/env bash
set -euo pipefail

# Stress test for tmux-resurrect + tmux-assistant-resurrect + safe save wrapper.
# It simulates several save cycles (labelled as separate "days"), a corrupt
# state-only save attempt, then kills/restores an isolated tmux server.
# It never touches the live tmux socket or ~/.tmux/resurrect.

TMUX_BIN="${TMUX_BIN:-tmux}"
RESURRECT_PLUGIN_DIR="${RESURRECT_PLUGIN_DIR:-$HOME/.config/tmux/plugins/tmux-resurrect}"
ASSIST_PLUGIN_DIR="${ASSIST_PLUGIN_DIR:-$HOME/.config/tmux/plugins/tmux-assistant-resurrect}"
SAFE_SAVE="${SAFE_SAVE:-$HOME/.config/tmux/scripts/tmux-resurrect-save-safe.sh}"
TEST_TMUX_REAL="${TMUX_REAL:-$HOME/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux}"
if [[ ! -x "$TEST_TMUX_REAL" ]]; then
  TEST_TMUX_REAL="$(command -v "$TMUX_BIN")"
fi
TEST_NAME="pi-multi-save-restore-test-$$"
TMP_DIR="$(mktemp -d -t pi-multi-save-restore.XXXXXX)"
TMP_HOME="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/home")"
TMP_BIN="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/bin")"
AGENT_DIR="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/pi-agent")"
RESURRECT_DIR="$TMP_HOME/.tmux/resurrect"
CONF_FILE="$TMP_DIR/tmux.conf"
TEST_CWD_A="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/project-a")"
TEST_CWD_B="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/project-b")"
TEST_CWD_C="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$TMP_DIR/project-c")"
SESSION_A="$AGENT_DIR/sessions/project-a/session-a.jsonl"
SESSION_B="$AGENT_DIR/sessions/project-b/session-b.jsonl"
SESSION_C="$AGENT_DIR/sessions/project-c/session-c.jsonl"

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
assert_valid_snapshot() {
  local f="$1"
  assert_file "$f"
  grep -q $'^pane\t' "$f" || fail "snapshot has no pane lines: $f"
  grep -q $'^window\t' "$f" || fail "snapshot has no window lines: $f"
}

for path in "$RESURRECT_PLUGIN_DIR/scripts/save.sh" "$RESURRECT_PLUGIN_DIR/scripts/restore.sh" \
            "$ASSIST_PLUGIN_DIR/scripts/save-assistant-sessions.sh" "$ASSIST_PLUGIN_DIR/scripts/restore-assistant-sessions.sh" \
            "$ASSIST_PLUGIN_DIR/scripts/restore-last-good.sh" "$SAFE_SAVE"; do
  [[ -x "$path" ]] || fail "missing executable: $path"
done

mkdir -p "$TMP_HOME" "$TMP_BIN" "$AGENT_DIR/runtime/active-sessions" \
  "$(dirname "$SESSION_A")" "$(dirname "$SESSION_B")" "$(dirname "$SESSION_C")" \
  "$TEST_CWD_A" "$TEST_CWD_B" "$TEST_CWD_C" "$RESURRECT_DIR"
cat >"$SESSION_A" <<JSON
{"type":"session_meta","payload":{"id":"session-a","timestamp":"2026-01-01T00:00:00.000Z","cwd":"$TEST_CWD_A"}}
JSON
cat >"$SESSION_B" <<JSON
{"type":"session_meta","payload":{"id":"session-b","timestamp":"2026-01-02T00:00:00.000Z","cwd":"$TEST_CWD_B"}}
JSON
cat >"$SESSION_C" <<JSON
{"type":"session_meta","payload":{"id":"session-c","timestamp":"2026-01-03T00:00:00.000Z","cwd":"$TEST_CWD_C"}}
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
{"type":"active_session","version":1,"tool":"pi","pid":$$,"ppid":$PPID,"tmuxPane":"${TMUX_PANE:-}","cwd":"$(pwd)","sessionFile":"$session","sessionId":"$(basename "$session" .jsonl)","updatedAt":"2026-01-01T00:00:00.000Z"}
JSON
echo "FAKE_PI_STARTED session=$session cwd=$(pwd) pane=${TMUX_PANE:-none}"
sleep 300
FAKEPI
chmod +x "$TMP_BIN/pi"

cat >"$CONF_FILE" <<EOF
set -g default-shell /bin/bash
set -g base-index 1
set -g pane-base-index 0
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

save_safe() {
  "$TMUX_BIN" -L "$TEST_NAME" run-shell "HOME='$TMP_HOME' PATH='$TMP_BIN:$PATH' TMUX_REAL='$TEST_TMUX_REAL' PI_CODING_AGENT_DIR='$AGENT_DIR' TMUX_RESURRECT_DIR='$RESURRECT_DIR' TMUX_RESURRECT_REAL_SAVE='$RESURRECT_PLUGIN_DIR/scripts/save.sh' '$SAFE_SAVE' quiet"
  sleep 1.1
  local last
  last="$(readlink "$RESURRECT_DIR/last" 2>/dev/null || true)"
  [[ -n "$last" ]] || fail "last symlink missing after save"
  assert_valid_snapshot "$RESURRECT_DIR/$last"
  assert_file "$RESURRECT_DIR/assistant-sessions.json"
  jq -e --arg a "$SESSION_A" --arg b "$SESSION_B" --arg c "$SESSION_C" '
    [.sessions[] | select(.tool=="pi") | .session_id] as $ids |
    ($ids | index($a)) and ($ids | index($b)) and ($ids | index($c))
  ' "$RESURRECT_DIR/assistant-sessions.json" >/dev/null || fail "assistant sidecar missing expected Pi session ids"
  assert_file "$RESURRECT_DIR/assistant-sessions.${last%.txt}.json"
  printf '%s\n' "$last"
}

# Start three Pi panes in separate windows.
"$TMUX_BIN" -L "$TEST_NAME" -f "$CONF_FILE" new-session -d -s chain -n alpha -c "$TEST_CWD_A"
sleep 0.2
"$TMUX_BIN" -L "$TEST_NAME" send-keys -t chain:1.0 "'$TMP_BIN/pi' --session '$SESSION_A'" C-m
"$TMUX_BIN" -L "$TEST_NAME" new-window -t chain:2 -n beta -c "$TEST_CWD_B"
sleep 0.2
"$TMUX_BIN" -L "$TEST_NAME" send-keys -t chain:2.0 "'$TMP_BIN/pi' --session '$SESSION_B'" C-m
"$TMUX_BIN" -L "$TEST_NAME" new-window -t chain:3 -n gamma -c "$TEST_CWD_C"
sleep 0.2
"$TMUX_BIN" -L "$TEST_NAME" send-keys -t chain:3.0 "'$TMP_BIN/pi' --session '$SESSION_C'" C-m
sleep 0.8

# Simulate saves over several days by producing multiple valid snapshots and
# stamping older ones backwards. The actual tmux-resurrect filename still uses
# current wall clock; mtime labels exercise retention/last-good behavior.
declare -a saves=()
for day in 1 2 3; do
  # Change harmless tmux metadata so tmux-resurrect keeps a distinct snapshot.
  "$TMUX_BIN" -L "$TEST_NAME" rename-window -t chain:1 "alpha-day${day}"
  s="$(save_safe)"
  touch -t "2026050${day}1200" "$RESURRECT_DIR/$s"
  saves+=("$s")
  sleep 1.1
done

# Stress overlapping save requests. The safe wrapper should serialize them and
# leave last pointing at a valid full snapshot.
for _ in 1 2 3 4; do
  "$TMUX_BIN" -L "$TEST_NAME" run-shell "HOME='$TMP_HOME' PATH='$TMP_BIN:$PATH' TMUX_REAL='$TEST_TMUX_REAL' PI_CODING_AGENT_DIR='$AGENT_DIR' TMUX_RESURRECT_DIR='$RESURRECT_DIR' TMUX_RESURRECT_REAL_SAVE='$RESURRECT_PLUGIN_DIR/scripts/save.sh' '$SAFE_SAVE' quiet" &
done
wait
sleep 4
last_after_parallel="$(readlink "$RESURRECT_DIR/last")"
assert_valid_snapshot "$RESURRECT_DIR/$last_after_parallel"

# Simulate the post-crash race: panes exist but Pi processes are not running yet,
# then an autosave fires. The assistant sidecar must refuse the 0-session partial
# view and keep the richer last-good/current mapping.
for target in chain:1.0 chain:2.0 chain:3.0; do
  "$TMUX_BIN" -L "$TEST_NAME" send-keys -t "$target" C-c
done
sleep 0.8
"$TMUX_BIN" -L "$TEST_NAME" run-shell "HOME='$TMP_HOME' PATH='$TMP_BIN:$PATH' TMUX_REAL='$TEST_TMUX_REAL' PI_CODING_AGENT_DIR='$AGENT_DIR' TMUX_RESURRECT_DIR='$RESURRECT_DIR' TMUX_RESURRECT_REAL_SAVE='$RESURRECT_PLUGIN_DIR/scripts/save.sh' '$SAFE_SAVE' quiet"
sleep 1.1
partial_last="$(readlink "$RESURRECT_DIR/last" 2>/dev/null || true)"
assert_valid_snapshot "$RESURRECT_DIR/$partial_last"
partial_count="$(jq '.sessions | length' "$RESURRECT_DIR/assistant-sessions.json")"
[[ "$partial_count" -eq 3 ]] || fail "partial autosave clobbered assistant sidecar: count=$partial_count"
assert_file "$RESURRECT_DIR/assistant-sessions.last-good.json"
restore_log_after_partial="$(cat "$RESURRECT_DIR/assistant-save.log" 2>/dev/null || true)"
assert_contains "refused suspicious assistant session downgrade" "$restore_log_after_partial" "assistant save log"

# Simulate a corrupt future state-only save attempt. The safe wrapper must
# restore the previous good last pointer instead of accepting the bad snapshot.
prev_good="$(readlink "$RESURRECT_DIR/last")"
cat >"$TMP_DIR/fake-bad-save.sh" <<'BAD'
#!/usr/bin/env bash
set -euo pipefail
mkdir -p "$TMUX_RESURRECT_DIR"
printf 'state_bad_only\n' > "$TMUX_RESURRECT_DIR/tmux_resurrect_bad_state_only.txt"
ln -fs tmux_resurrect_bad_state_only.txt "$TMUX_RESURRECT_DIR/last"
BAD
chmod +x "$TMP_DIR/fake-bad-save.sh"
HOME="$TMP_HOME" PATH="$TMP_BIN:$PATH" TMUX_REAL="$TEST_TMUX_REAL" PI_CODING_AGENT_DIR="$AGENT_DIR" \
  TMUX_RESURRECT_DIR="$RESURRECT_DIR" TMUX_RESURRECT_REAL_SAVE="$TMP_DIR/fake-bad-save.sh" \
  "$SAFE_SAVE" quiet >/dev/null 2>&1 || true
restored_after_bad="$(readlink "$RESURRECT_DIR/last")"
[[ "$restored_after_bad" = "$prev_good" ]] || fail "bad save was not rejected: before=$prev_good after=$restored_after_bad"
assert_valid_snapshot "$RESURRECT_DIR/$restored_after_bad"

# Simulate a manual restore of an older tmux snapshot. Restore should use the
# assistant sidecar paired with that snapshot, not whichever mutable global file
# happened to be written last.
manual_snapshot="${saves[0]}"
ln -fs "$manual_snapshot" "$RESURRECT_DIR/last"
assert_file "$RESURRECT_DIR/assistant-sessions.${manual_snapshot%.txt}.json"

# Kill and restore into a fresh isolated server.
"$TMUX_BIN" -L "$TEST_NAME" kill-server
sleep 0.3
"$TMUX_BIN" -L "$TEST_NAME" -f "$CONF_FILE" new-session -d -s bootstrap -n shell -c "$TMP_DIR"
sleep 0.3
"$TMUX_BIN" -L "$TEST_NAME" run-shell "HOME='$TMP_HOME' PATH='$TMP_BIN:$PATH' TMUX_REAL='$TEST_TMUX_REAL' PI_CODING_AGENT_DIR='$AGENT_DIR' '$RESURRECT_PLUGIN_DIR/scripts/restore.sh'"
sleep 4

restored_panes="$("$TMUX_BIN" -L "$TEST_NAME" list-panes -a -F '#{session_name}:#{window_index}.#{pane_index} pid=#{pane_pid} cmd=#{pane_current_command} cwd=#{pane_current_path}')"
assert_contains "chain:1.0" "$restored_panes" "restored panes"
assert_contains "chain:2.0" "$restored_panes" "restored panes"
assert_contains "chain:3.0" "$restored_panes" "restored panes"

for target in chain:1.0 chain:2.0 chain:3.0; do
  pane_pid="$("$TMUX_BIN" -L "$TEST_NAME" display-message -p -t "$target" '#{pane_pid}')"
  children="$(ps -ao ppid,args | awk -v p="$pane_pid" '$1 == p { $1=""; print }')"
  case "$target" in
    chain:1.0) assert_contains "pi --session $SESSION_A" "$children" "restored $target process" ;;
    chain:2.0) assert_contains "pi --session $SESSION_B" "$children" "restored $target process" ;;
    chain:3.0) assert_contains "pi --session $SESSION_C" "$children" "restored $target process" ;;
  esac
done
restore_log="$(cat "$RESURRECT_DIR/assistant-restore.log" 2>/dev/null || true)"
assert_contains "using assistant sidecar paired with $manual_snapshot" "$restore_log" "assistant restore log"
assert_contains "restored 3 of 3 assistant session(s)" "$restore_log" "assistant restore log"

echo "ok: multi-save, corrupt-save rejection, kill, and restore chain works"
echo "  valid snapshots: ${saves[*]}"
echo "  last after parallel: $last_after_parallel"
echo "  rejected corrupt snapshot, restored last: $restored_after_bad"
echo "  sidecar count: $(jq '.sessions | length' "$RESURRECT_DIR/assistant-sessions.json")"
