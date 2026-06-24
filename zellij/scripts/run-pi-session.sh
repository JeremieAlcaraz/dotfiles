#!/usr/bin/env bash
set -euo pipefail

STATE_DIR="${ZELLIJ_ASSISTANT_RESURRECT_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/zellij/assistant-resurrect}"
PI_BIN="${PI_BIN:-$HOME/.local/bin/pi}"
PI_CODING_AGENT_DIR="${PI_CODING_AGENT_DIR:-$HOME/code/agents/harness/pi}"
SESSION_ID="${ZELLIJ_PI_SESSION_ID:-}"

mkdir -p -m 0700 "$STATE_DIR"
chmod 0700 "$STATE_DIR" 2>/dev/null || true

if [ -z "$SESSION_ID" ]; then
  if command -v uuidgen >/dev/null 2>&1; then
    SESSION_ID=$(uuidgen | tr 'A-Z' 'a-z')
  elif [ -r /proc/sys/kernel/random/uuid ]; then
    SESSION_ID=$(cat /proc/sys/kernel/random/uuid)
  else
    SESSION_ID="zellij-$(date +%s)-$$"
  fi
fi

pane_id="${ZELLIJ_PANE_ID:-unknown}"
cwd="$PWD"
record="$STATE_DIR/pi-pane-${pane_id}.json"

tmp="${record}.tmp"
jq -n \
  --arg tool "pi" \
  --arg source "zellij-run-pi-session" \
  --arg pane_id "$pane_id" \
  --arg session_id "$SESSION_ID" \
  --arg cwd "$cwd" \
  --arg pi_bin "$PI_BIN" \
  --arg pi_dir "$PI_CODING_AGENT_DIR" \
  --arg updated_at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  '{tool:$tool, source:$source, pane_id:$pane_id, session_id:$session_id, cwd:$cwd, pi_bin:$pi_bin, pi_coding_agent_dir:$pi_dir, updated_at:$updated_at}' \
  > "$tmp"
mv "$tmp" "$record"

export PI_CODING_AGENT=true
export PI_CODING_AGENT_DIR
exec "$PI_BIN" --session-id "$SESSION_ID" "$@"
