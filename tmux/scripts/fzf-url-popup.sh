#!/usr/bin/env bash
set -euo pipefail

log="/tmp/tmux-fzf-url-popup.log"
{
  echo "----- $(date) -----"
  echo "argv: $*"
  echo "tty: $(tty 2>/dev/null || true)"
  echo "tmux pane env: ${TMUX_PANE:-}"
} >>"$log" 2>&1

pane="${1:-}"
limit="${2:-2000}"

if [[ -z "$pane" ]]; then
  tmux display-message 'tmux-fzf-url: missing target pane'
  exit 1
fi

if [[ "$limit" == "screen" ]]; then
  content="$(tmux capture-pane -t "$pane" -J -p -e 2>>"$log" | perl -pe 's/\e\[[0-9;]*[mK]//g')"
else
  content="$(tmux capture-pane -t "$pane" -J -p -e -S -"$limit" 2>>"$log" | perl -pe 's/\e\[[0-9;]*[mK]//g')"
fi
printf 'captured bytes: %s\n' "${#content}" >>"$log"

urls=$(echo "$content" | grep -oE '(https?|ftp|file):/?//[-A-Za-z0-9+&@#/%?=~_|!:,.;]*[-A-Za-z0-9+&@#/%=~_|]' || true)
wwws=$(echo "$content" | grep -oE '(http?s://)?www\.[a-zA-Z](-?[a-zA-Z0-9])+\.[a-zA-Z]{2,}(/\S+)*' | grep -vE '^https?://' | sed 's#^#http://#' || true)
ips=$(echo "$content" | grep -oE '[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}(:[0-9]{1,5})?(/\S+)*' | sed 's#^#http://#' || true)
gits=$(echo "$content" | grep -oE '(ssh://)?git@\S*' | sed 's/:/\//g' | sed 's#^\(ssh///\)\{0,1\}git@\(.*\)$#https://\2#' || true)
gh=$(echo "$content" | grep -oE "['\"]([_A-Za-z0-9-]*/[_.A-Za-z0-9-]*)['\"]" | sed "s/['\"]//g" | sed 's#.#https://github.com/&#' || true)

items=$(printf '%s\n' "$urls" "$wwws" "$gh" "$ips" "$gits" |
  awk 'NF' |
  sort -u |
  nl -w3 -s '  ')

printf 'items:\n%s\n' "$items" >>"$log"

if [[ -z "$items" ]]; then
  printf 'tmux-fzf-url: no URLs found in pane %s/history\n\nLog: %s\nPress Ctrl-C/Esc to close.\n' "$pane" "$log"
  # Keep the popup visible even when stdin is not an interactive tty.
  sleep 600
  exit 0
fi

tmp_items="$(mktemp -t tmux-fzf-url-items.XXXXXX)"
printf '%s\n' "$items" >"$tmp_items"
selected=$(fzf --multi --no-preview --prompt='   ' --border-label=' Open URL ' <"$tmp_items" 2>>"$log" || true)
rm -f "$tmp_items"
printf 'selected:\n%s\n' "$selected" >>"$log"
[[ -z "$selected" ]] && exit 0

printf '%s\n' "$selected" | while IFS= read -r line; do
  [[ -z "$line" ]] && continue
  url="$(printf '%s\n' "$line" | sed -E 's/^ *[0-9]+  //')"
  [[ -z "$url" ]] && continue
  printf 'opening: %s\n' "$url" >>"$log"

  if [[ -x /usr/bin/open ]]; then
    if /usr/bin/open "$url" >>"$log" 2>&1; then
      printf 'open status: 0\n' >>"$log"
      tmux display-message "tmux-fzf-url: opened $url"
    elif command -v osascript >/dev/null 2>&1 && osascript -e "open location \"$url\"" >>"$log" 2>&1; then
      printf 'osascript open status: 0\n' >>"$log"
      tmux display-message "tmux-fzf-url: opened $url"
    else
      status=$?
      printf 'open failed status: %s\n' "$status" >>"$log"
      tmux display-message "tmux-fzf-url: open failed, see $log"
    fi
  elif command -v xdg-open >/dev/null 2>&1; then
    if xdg-open "$url" >>"$log" 2>&1; then
      printf 'xdg-open status: 0\n' >>"$log"
      tmux display-message "tmux-fzf-url: opened $url"
    else
      printf 'xdg-open failed status: %s\n' "$?" >>"$log"
      tmux display-message "tmux-fzf-url: open failed, see $log"
    fi
  elif [[ -n "${BROWSER:-}" ]]; then
    if "$BROWSER" "$url" >>"$log" 2>&1; then
      printf 'browser status: 0\n' >>"$log"
      tmux display-message "tmux-fzf-url: opened $url"
    else
      printf 'browser failed status: %s\n' "$?" >>"$log"
      tmux display-message "tmux-fzf-url: open failed, see $log"
    fi
  else
    tmux display-message "tmux-fzf-url: no opener found for $url"
    printf 'no opener found\n' >>"$log"
  fi
done
