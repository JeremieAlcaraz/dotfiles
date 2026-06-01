#!/usr/bin/env bash
# Best-effort notification helper for tmux persistence incidents.
# No secrets are hardcoded. Telegram/ntfy are used only when configured via env
# or an optional config file.
set -u

TITLE="${1:-tmux alert}"
BODY="${2:-}"
LEVEL="${3:-warning}"
STATE_DIR="${TMUX_STATE_DIR:-$HOME/.local/state/tmux}"
LOG_FILE="$STATE_DIR/notify.log"
CONFIG_FILE="${TMUX_NOTIFY_CONFIG:-$HOME/.config/tmux/notify.env}"
mkdir -p "$STATE_DIR"

log() {
  printf '[%s] level=%s title=%q %s\n' "$(date '+%Y-%m-%d %H:%M:%S%z')" "$LEVEL" "$TITLE" "$*" >> "$LOG_FILE"
}

# Optional config. Expected keys, if desired:
#   TMUX_ALERT_TELEGRAM_BOT_TOKEN=...
#   TMUX_ALERT_TELEGRAM_CHAT_ID=...
#   TMUX_ALERT_NTFY_URL=https://ntfy.sh/topic or https://server/topic
if [ -f "$CONFIG_FILE" ]; then
  # shellcheck disable=SC1090
  . "$CONFIG_FILE" 2>/dev/null || true
fi

if [ "${TMUX_NOTIFY_DRY_RUN:-0}" = "1" ]; then
  log "dry-run body=$(printf '%q' "$BODY")"
  exit 0
fi

sent=0

# Local tmux feedback when a client is visible.
if command -v tmux >/dev/null 2>&1; then
  tmux display-message -d 10000 "⚠️ $TITLE" >/dev/null 2>&1 && sent=1 || true
fi

# macOS notification. This is useful when the affected tmux client is not visible.
if command -v osascript >/dev/null 2>&1; then
  osascript -e 'on run argv
    display notification (item 2 of argv) with title (item 1 of argv)
  end run' "$TITLE" "$BODY" >/dev/null 2>&1 && sent=1 || true
fi

# ntfy, if configured.
if [ -n "${TMUX_ALERT_NTFY_URL:-}" ] && command -v curl >/dev/null 2>&1; then
  curl -fsS \
    -H "Title: $TITLE" \
    -H "Priority: ${TMUX_ALERT_NTFY_PRIORITY:-high}" \
    -d "$BODY" \
    "$TMUX_ALERT_NTFY_URL" >/dev/null 2>&1 && sent=1 || log "ntfy failed url=$TMUX_ALERT_NTFY_URL"
fi

# Telegram Bot API, if configured. Secrets must come from env/config, never repo.
if [ -n "${TMUX_ALERT_TELEGRAM_BOT_TOKEN:-}" ] && [ -n "${TMUX_ALERT_TELEGRAM_CHAT_ID:-}" ] && command -v curl >/dev/null 2>&1; then
  text="$TITLE

$BODY"
  curl -fsS \
    -X POST "https://api.telegram.org/bot${TMUX_ALERT_TELEGRAM_BOT_TOKEN}/sendMessage" \
    --data-urlencode "chat_id=${TMUX_ALERT_TELEGRAM_CHAT_ID}" \
    --data-urlencode "text=${text}" \
    --data-urlencode "disable_web_page_preview=true" >/dev/null 2>&1 && sent=1 || log "telegram failed chat_id=$TMUX_ALERT_TELEGRAM_CHAT_ID"
fi

if [ "$sent" -eq 1 ]; then
  log "sent body=$(printf '%q' "$BODY")"
else
  log "no-channel-configured body=$(printf '%q' "$BODY")"
fi

exit 0
