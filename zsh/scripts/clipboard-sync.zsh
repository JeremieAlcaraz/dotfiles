#!/usr/bin/env zsh
# clipboard-sync.zsh - Sync clipboard between Mac and Android via ntfy
# Usage:
#   clip-send "text to send"    - Send text to ntfy topic
#   clip-send                    - Send current clipboard content
#   clip-receive                 - Receive latest clipboard from ntfy topic

TOPIC="jeremie-clipboard"
SERVER="ntfy.sh"

clip-send() {
  local message="${1:-$(pbpaste)}"
  local title="${2:-Clipboard from Mac}"
  
  echo "📤 Sending to $SERVER/$TOPIC..."
  ntfy send -t "$title" "$SERVER/$TOPIC" "$message"
  echo "✅ Sent!"
}

clip-receive() {
  echo "📥 Fetching latest clipboard from ntfy.sh/$TOPIC..."
  # Use ntfy cat to read last message (requires polling)
  # Alternative: subscribe once and grab the message
  echo "💡 Install ntfy app on Android and subscribe to: $TOPIC"
  echo "   Then use 'ntfy listen $TOPIC' to receive on Mac"
}

# Quick one-liner to receive clipboard (background listener)
clip-listen() {
  echo "👂 Listening on $SERVER/$TOPIC..."
  echo "📋 Copy to clipboard: pbcopy"
  ntfy subscribe "$SERVER/$TOPIC" | while read -r msg; do
    echo "$msg" | pbcopy
    echo "✅ Copied to clipboard: $msg"
  done
}

# Send current clipboard
clip-push() {
  local content
  content=$(pbpaste)
  clip-send "$content" "Clipboard pushed from Mac"
}

# Show topic info
clip-info() {
  echo "📌 Ntfy Clipboard Sync"
  echo "   Topic: $TOPIC"
  echo "   Server: $SERVER"
  echo ""
  echo "   On Android:"
  echo "   1. Install 'ntfy' app"
  echo "   2. Subscribe to: $TOPIC"
  echo ""
  echo "   On Mac:"
  echo "   clip-push      - Push clipboard to phone"
  echo "   clip-listen    - Listen for clipboard from phone"
}
