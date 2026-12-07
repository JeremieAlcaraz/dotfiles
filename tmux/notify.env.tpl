# Optional local notification config for tmux/scripts/tmux-notify.sh.
# Copy to ~/.config/tmux/notify.env and chmod 600.
# Do not commit real secrets.

# Telegram Bot API
TMUX_ALERT_TELEGRAM_BOT_TOKEN="op://Personal/dotfiles-tmux-notify-env/TMUX_ALERT_TELEGRAM_BOT_TOKEN"
TMUX_ALERT_TELEGRAM_CHAT_ID="op://Personal/dotfiles-tmux-notify-env/TMUX_ALERT_TELEGRAM_CHAT_ID"

# ntfy fallback, if you prefer ntfy or want both channels.
# TMUX_ALERT_NTFY_URL="https://ntfy.sh/j12z-tmux"
# TMUX_ALERT_NTFY_PRIORITY="high"
