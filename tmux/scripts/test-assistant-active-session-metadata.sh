#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SAVE_SCRIPT="$ROOT_DIR/tmux/plugins/tmux-assistant-resurrect/scripts/save-assistant-sessions.sh"
SOCKET="assistant-active-session-test-$$"
TMPDIR_TEST="$(mktemp -d)"
TMUX_ENV=""

cleanup() {
  env -u TMUX tmux -L "$SOCKET" kill-server 2>/dev/null || true
  rm -rf "$TMPDIR_TEST"
}
trap cleanup EXIT INT TERM

mkdir -p "$TMPDIR_TEST/bin" "$TMPDIR_TEST/active" "$TMPDIR_TEST/session-dir" "$TMPDIR_TEST/home" "$TMPDIR_TEST/project-shell" "$TMPDIR_TEST/project-resumed"
cat >"$TMPDIR_TEST/bin/pi" <<'PI'
#!/usr/bin/env bash
sleep 600
PI
chmod +x "$TMPDIR_TEST/bin/pi"

session_file="$TMPDIR_TEST/session-dir/active-session.jsonl"
cat >"$session_file" <<EOF_JSONL
{"type":"session","version":3,"id":"active-session-id","timestamp":"2026-06-02T00:00:00.000Z","cwd":"$TMPDIR_TEST/project-resumed"}
EOF_JSONL

env -u TMUX tmux -L "$SOCKET" -f /dev/null new-session -d -s work -n test -c "$TMPDIR_TEST/project-shell" \
  "PATH='$TMPDIR_TEST/bin':\$PATH pi"
sleep 0.5

socket_path="$(env -u TMUX tmux -L "$SOCKET" display-message -p '#{socket_path}')"
server_pid="$(env -u TMUX tmux -L "$SOCKET" display-message -p '#{pid}')"
TMUX_ENV="$socket_path,$server_pid,0"

pane_target="$(env -u TMUX tmux -L "$SOCKET" display-message -p -t work:0.0 '#{session_name}:#{window_index}.#{pane_index}')"
tmux_pane_id="$(env -u TMUX tmux -L "$SOCKET" display-message -p -t work:0.0 '#{pane_id}')"
pane_pid="$(env -u TMUX tmux -L "$SOCKET" display-message -p -t work:0.0 '#{pane_pid}')"
pi_pid="$pane_pid"

safe_pane="$(printf '%s' "$tmux_pane_id" | tr -c 'A-Za-z0-9_.-' '_')"
cat >"$TMPDIR_TEST/active/tmux-pane-${safe_pane}.json" <<EOF_JSON
{
  "schemaVersion": 1,
  "source": "pi-active-session-publisher",
  "extensionVersion": "0.1.0",
  "updatedAt": "2026-06-02T00:01:00.000Z",
  "reason": "resume",
  "pid": $pi_pid,
  "ppid": $pane_pid,
  "tmuxPane": "$tmux_pane_id",
  "sessionId": "active-session-id",
  "sessionFile": "$session_file",
  "cwd": "$TMPDIR_TEST/project-resumed"
}
EOF_JSON

mkdir -p "$TMPDIR_TEST/home/.tmux/resurrect"
printf 'pane\twork\t0\t0\n' >"$TMPDIR_TEST/home/.tmux/resurrect/test-layout"
ln -sf "$TMPDIR_TEST/home/.tmux/resurrect/test-layout" "$TMPDIR_TEST/home/.tmux/resurrect/last"

HOME="$TMPDIR_TEST/home" \
PI_ACTIVE_SESSIONS_DIR="$TMPDIR_TEST/active" \
TMUX="$TMUX_ENV" \
PATH="$TMPDIR_TEST/bin:$PATH" \
bash "$SAVE_SCRIPT"

output="$TMPDIR_TEST/home/.tmux/resurrect/assistant-sessions.json"
actual_session="$(jq -r '.sessions[] | select(.pane == "'"$pane_target"'") | .session_id' "$output")"
actual_cwd="$(jq -r '.sessions[] | select(.pane == "'"$pane_target"'") | .cwd' "$output")"
actual_source="$(jq -r '.sessions[] | select(.pane == "'"$pane_target"'") | .session_source' "$output")"

[ "$actual_session" = "$session_file" ] || { echo "expected active session file, got: $actual_session" >&2; exit 1; }
[ "$actual_cwd" = "$TMPDIR_TEST/project-resumed" ] || { echo "expected resumed cwd, got: $actual_cwd" >&2; exit 1; }
[ "$actual_source" = "active-pane" ] || { echo "expected active-pane source, got: $actual_source" >&2; exit 1; }

echo "ok: active Pi pane metadata selected for $pane_target"
