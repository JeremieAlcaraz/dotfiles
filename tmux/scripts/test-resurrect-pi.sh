#!/usr/bin/env bash
set -euo pipefail

# Isolated tmux-resurrect smoke test for pi-like panes.
# Uses a dedicated tmux socket (-L) and temporary resurrect directory, so the
# live tmux server and its sessions are never touched.

TMUX_BIN="${TMUX_BIN:-tmux}"
RESURRECT_DIR_DEFAULT="$HOME/.config/tmux/plugins/tmux-resurrect"
RESURRECT_PLUGIN_DIR="${RESURRECT_PLUGIN_DIR:-$RESURRECT_DIR_DEFAULT}"
TEST_NAME="pi-resurrect-test-$$"
TMP_DIR="$(mktemp -d -t pi-resurrect-test.XXXXXX)"
CONF_FILE="$TMP_DIR/tmux.conf"
RESURRECT_DIR="$TMP_DIR/resurrect"

cleanup() {
  "$TMUX_BIN" -L "$TEST_NAME" kill-server >/dev/null 2>&1 || true
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

if [[ ! -x "$RESURRECT_PLUGIN_DIR/scripts/save.sh" || ! -x "$RESURRECT_PLUGIN_DIR/scripts/restore.sh" ]]; then
  echo "tmux-resurrect scripts not found in: $RESURRECT_PLUGIN_DIR" >&2
  exit 1
fi

mkdir -p "$RESURRECT_DIR"
cat >"$CONF_FILE" <<EOF
set -g default-shell /bin/bash
set -g @resurrect-dir '$RESURRECT_DIR'
set -g @resurrect-capture-pane-contents 'on'
set -g @resurrect-processes '"pi->bash -lc '\''exec -a pi sleep 300'\''"'
run-shell '$RESURRECT_PLUGIN_DIR/resurrect.tmux'
EOF

assert_contains() {
  local needle="$1"
  local haystack="$2"
  local label="$3"
  if ! grep -Fq "$needle" <<<"$haystack"; then
    echo "ASSERTION FAILED: expected $label to contain: $needle" >&2
    echo "--- $label ---" >&2
    printf '%s\n' "$haystack" >&2
    exit 1
  fi
}

pane_child_commands() {
  local pane_pid="$1"
  ps -ao ppid,comm,args | awk -v p="$pane_pid" '$1 == p { print }'
}

# Start a pane shell, then run a foreground child whose argv0 is `pi`.
"$TMUX_BIN" -L "$TEST_NAME" -f "$CONF_FILE" new-session -d -s respi -n agent
sleep 0.2
"$TMUX_BIN" -L "$TEST_NAME" send-keys -t respi:0.0 \
  "echo PI_RESURRECT_MARKER; bash -lc 'exec -a pi sleep 300'" C-m
sleep 0.5

pane_pid="$($TMUX_BIN -L "$TEST_NAME" display-message -p -t respi:0.0 '#{pane_pid}')"
before_children="$(pane_child_commands "$pane_pid")"
assert_contains " pi 300" "$before_children" "pre-save child processes"

"$TMUX_BIN" -L "$TEST_NAME" run-shell "$RESURRECT_PLUGIN_DIR/scripts/save.sh"
sleep 0.8

save_file="$RESURRECT_DIR/last"
if [[ ! -f "$save_file" ]]; then
  echo "ASSERTION FAILED: resurrect save file was not created" >&2
  exit 1
fi
if [[ ! -s "$RESURRECT_DIR/pane_contents.tar.gz" ]]; then
  echo "ASSERTION FAILED: pane_contents.tar.gz was not created" >&2
  exit 1
fi
save_contents="$(cat "$save_file")"
assert_contains $'\t:pi 300' "$save_contents" "resurrect save"

"$TMUX_BIN" -L "$TEST_NAME" kill-server
sleep 0.2

# Restore into a fresh isolated server.
"$TMUX_BIN" -L "$TEST_NAME" -f "$CONF_FILE" new-session -d -s 0
sleep 0.2
"$TMUX_BIN" -L "$TEST_NAME" run-shell "$RESURRECT_PLUGIN_DIR/scripts/restore.sh"
sleep 1.2

restored_panes="$($TMUX_BIN -L "$TEST_NAME" list-panes -a -F '#{session_name}:#{window_index}.#{pane_index} pid=#{pane_pid} cmd=#{pane_current_command}')"
assert_contains "respi:0.0" "$restored_panes" "restored panes"

restored_pid="$($TMUX_BIN -L "$TEST_NAME" display-message -p -t respi:0.0 '#{pane_pid}')"
restored_children="$(pane_child_commands "$restored_pid")"
assert_contains " pi 300" "$restored_children" "restored child processes"

restored_capture="$($TMUX_BIN -L "$TEST_NAME" capture-pane -p -t respi:0.0 -S -50)"
assert_contains "PI_RESURRECT_MARKER" "$restored_capture" "restored pane capture"

echo "ok: isolated tmux-resurrect pi process and pane-content restore passed"
