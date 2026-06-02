#!/usr/bin/env bash
set -euo pipefail

# Verifies restore-last-good applies a deterministic final focus on an isolated
# tmux socket. It never touches the default server.

REAL_TMUX="${TMUX_BIN:-$(command -v tmux)}"
ASSIST_PLUGIN_DIR="${ASSIST_PLUGIN_DIR:-$HOME/.config/tmux/plugins/tmux-assistant-resurrect}"
TEST_NAME="restore-final-focus-test-$$"
TMP_DIR="$(mktemp -d -t restore-final-focus.XXXXXX)"
RESURRECT_DIR="$TMP_DIR/resurrect"
TMP_BIN="$TMP_DIR/bin"

cleanup() {
  exec 3>&- 2>/dev/null || true
  env -u TMUX "$REAL_TMUX" -L "$TEST_NAME" kill-server >/dev/null 2>&1 || true
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

fail() { echo "ASSERTION FAILED: $*" >&2; exit 1; }
assert_contains() {
  local needle="$1" haystack="$2" label="$3"
  grep -Fq "$needle" <<<"$haystack" || fail "expected $label to contain: $needle
--- $label ---
$haystack"
}

mkdir -p "$RESURRECT_DIR" "$TMP_BIN"

cat >"$TMP_BIN/tmux" <<EOF
#!/usr/bin/env bash
exec "$REAL_TMUX" -L "$TEST_NAME" "\$@"
EOF
chmod +x "$TMP_BIN/tmux"

cat >"$TMP_DIR/fake-restore.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
# Simulate upstream tmux-resurrect leaving focus on the saved/stale session.
tmux switch-client -t main 2>/dev/null || true
EOF
chmod +x "$TMP_DIR/fake-restore.sh"

cat >"$RESURRECT_DIR/tmux_resurrect_focus.txt" <<'EOF'
pane	main	1	1	:*	0	marigold	:/tmp	1	zsh	:
window	main	1	:one	1	:*	layout	off
pane	work	1	1	:*	0	marigold	:/tmp	1	zsh	:
window	work	1	:one	1	:*	layout	off
state	main	work
EOF
ln -s tmux_resurrect_focus.txt "$RESURRECT_DIR/last"
ln -s tmux_resurrect_focus.txt "$RESURRECT_DIR/last-good"

env -u TMUX "$REAL_TMUX" -L "$TEST_NAME" -f /dev/null new-session -d -s main -n one
env -u TMUX "$REAL_TMUX" -L "$TEST_NAME" new-session -d -s work -n one

# Attach a control-mode client so switch-client has an actual client to move.
mkfifo "$TMP_DIR/control.in"
env -u TMUX "$REAL_TMUX" -L "$TEST_NAME" -C attach-session -t main <"$TMP_DIR/control.in" >"$TMP_DIR/control.out" 2>&1 &
CONTROL_PID=$!
exec 3>"$TMP_DIR/control.in"
sleep 0.5

PATH="$TMP_BIN:$PATH" \
  TMUX_RESURRECT_DIR="$RESURRECT_DIR" \
  TMUX_RESURRECT_RESTORE_SCRIPT="$TMP_DIR/fake-restore.sh" \
  TMUX_RESTORE_FOCUS_SESSION="work" \
  "$ASSIST_PLUGIN_DIR/scripts/restore-last-good.sh"

log="$(cat "$RESURRECT_DIR/assistant-restore.log" 2>/dev/null || true)"
assert_contains "final_focus target=work reason=preferred-session clients=1" "$log" "assistant restore log"

echo "ok: restore-last-good applies preferred final focus on isolated socket"
