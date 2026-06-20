#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-assistant-detect.sh
source "$SCRIPT_DIR/lib-assistant-detect.sh"

fail() { echo "FAIL: $*" >&2; exit 1; }

[ "$(detect_tool 'claude --resume abc')" = claude ] || fail claude
[ "$(detect_tool '/opt/bin/opencode -s ses_123')" = opencode ] || fail opencode
[ -z "$(detect_tool 'opencode run lsp')" ] || fail opencode-run-excluded
[ "$(detect_tool 'codex resume xyz')" = codex ] || fail codex
[ "$(detect_tool 'pi --session /tmp/s.jsonl')" = pi ] || fail pi

quoted=$(posix_quote "a'b")
[ "$quoted" = "'a'\"'\"'b'" ] || fail posix_quote

claude=$(extract_claude_session 999 'claude --resume claude-session-1' '' | cut -f1)
[ "$claude" = claude-session-1 ] || fail extract_claude

opencode=$(extract_opencode_session 999 'opencode -s ses_abc' '' '' 0 | cut -f1)
[ "$opencode" = ses_abc ] || fail extract_opencode

codex=$(extract_codex_session 999 'codex resume thread_abc' '' | cut -f1)
[ "$codex" = thread_abc ] || fail extract_codex

pi=$(extract_pi_session 999 'pi --session /tmp/pi.jsonl' '' | cut -f1)
[ "$pi" = /tmp/pi.jsonl ] || fail extract_pi

echo "ok"
