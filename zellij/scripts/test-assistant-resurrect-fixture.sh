#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT INT TERM

cat > "$TMP/zellij" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
  "action list-panes --json --all --state --tab --command")
    cat "$FIXTURE_DIR/panes.json"
    ;;
  "action list-tabs --json --all")
    cat "$FIXTURE_DIR/tabs.json"
    ;;
  "action dump-layout")
    cat "$FIXTURE_DIR/layout.kdl"
    ;;
  "list-sessions")
    echo "fixture (current)"
    ;;
  *)
    printf 'zellij %s\n' "$*" >> "$FIXTURE_DIR/calls.log"
    ;;
esac
SH
chmod +x "$TMP/zellij"

cat > "$TMP/panes.json" <<'JSON'
[
  {
    "id": 1,
    "is_plugin": false,
    "is_focused": true,
    "is_floating": false,
    "title": "pi fixture",
    "terminal_command": "pi",
    "pane_command": "pi",
    "pane_cwd": "/tmp/project",
    "tab_id": 7,
    "tab_position": 0,
    "tab_name": "work"
  }
]
JSON
cat > "$TMP/tabs.json" <<'JSON'
[
  {"tab_id": 7, "position": 0, "name": "work", "active": true}
]
JSON
cat > "$TMP/layout.kdl" <<'KDL'
layout { tab name="work" { pane command="pi" cwd="/tmp/project" } }
KDL
cat > "$TMP/ps.txt" <<'PS'
123 1 pi --session /tmp/project/session.jsonl
PS
: > "$TMP/calls.log"

export FIXTURE_DIR="$TMP"
export ZELLIJ_BIN="$TMP/zellij"
export ZELLIJ_AR_PS_SNAPSHOT_FILE="$TMP/ps.txt"
export ZELLIJ_ASSISTANT_RESURRECT_DIR="$TMP/state"

"$ROOT_DIR/zellij/scripts/save-assistant-sessions.sh" >/dev/null
[ "$(jq -r '.sessions[0].tool' "$TMP/state/assistant-sessions.json")" = pi ]
[ "$(jq -r '.sessions[0].session_id' "$TMP/state/assistant-sessions.json")" = /tmp/project/session.jsonl ]
"$ROOT_DIR/zellij/scripts/restore-assistant-sessions.sh" --dry-run >/dev/null

echo "ok"
