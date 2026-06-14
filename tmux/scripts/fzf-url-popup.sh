#!/usr/bin/env bash
set -euo pipefail

# display-popup/run-shell inherit tmux's server environment, which can be a
# minimal macOS launcher PATH. Make Homebrew tools deterministic here too.
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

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
  printf 'tmux-fzf-url: missing target pane\n\nLog: %s\nPress Ctrl-C/Esc to close.\n' "$log"
  sleep 600
  exit 1
fi

if [[ "$limit" == "screen" ]]; then
  if ! content="$(tmux capture-pane -t "$pane" -J -p -e 2>>"$log" | perl -pe 's/\e\[[0-9;]*[mK]//g')"; then
    printf 'tmux-fzf-url: cannot capture pane %s\n\nLog: %s\nPress Ctrl-C/Esc to close.\n' "$pane" "$log"
    sleep 600
    exit 1
  fi
else
  if ! content="$(tmux capture-pane -t "$pane" -J -p -e -S -"$limit" 2>>"$log" | perl -pe 's/\e\[[0-9;]*[mK]//g')"; then
    printf 'tmux-fzf-url: cannot capture pane %s\n\nLog: %s\nPress Ctrl-C/Esc to close.\n' "$pane" "$log"
    sleep 600
    exit 1
  fi
fi
printf 'captured bytes: %s\n' "${#content}" >>"$log"

# Extract URLs in visual/history order, then de-duplicate by keeping the last
# occurrence and reverse the list. tmux capture-pane prints from oldest to newest,
# so the first fzf row is the most recent URL visible in the buffer.
items=$(printf '%s\n' "$content" | perl -ne '
  sub emit {
    my ($u) = @_;
    $u =~ s/[)>}\],.;:!?]+$//;
    return if $u eq "";
    print "$u\n";
  }

  while (m{(?:https?|ftp|file)://[-A-Za-z0-9+&@#/%?=~_|!:,.;()]*[-A-Za-z0-9+&@#/%=~_|)]}g) { emit($&); }
  while (m{(?<![A-Za-z0-9/@])(www\.[A-Za-z0-9](?:-?[A-Za-z0-9])*\.[A-Za-z]{2,}(?:/\S*)?)}g) { emit("http://$1"); }
  while (m{(?<![A-Za-z0-9])([0-9]{1,3}(?:\.[0-9]{1,3}){3}(?::[0-9]{1,5})?(?:/\S*)?)}g) { emit("http://$1"); }
  while (m{(?:ssh://)?git@\S+}g) { my $u = $&; $u =~ s/:/\//g; $u =~ s#^(?:ssh///)?git@(.+)$#https://$1#; emit($u); }
  while (m{["'"'"']([_A-Za-z0-9-]+/[_.A-Za-z0-9-]+)["'"'"']}g) { emit("https://github.com/$1"); }
' | awk '
  NF { last[$0] = NR; value[NR] = $0 }
  END {
    n = 0
    for (i = NR; i >= 1; i--) {
      url = value[i]
      if (url != "" && last[url] == i) ordered[++n] = url
    }
    width = length(n)
    for (i = 1; i <= n; i++) printf " %*d │\t%s\n", width, i, ordered[i]
  }
')

printf 'items:\n%s\n' "$items" >>"$log"

if [[ -z "$items" ]]; then
  printf 'tmux-fzf-url: no URLs found in pane %s/history\n\nLog: %s\nPress Ctrl-C/Esc to close.\n' "$pane" "$log"
  # Keep the popup visible even when stdin is not an interactive tty.
  sleep 600
  exit 0
fi

tmp_items="$(mktemp -t tmux-fzf-url-items.XXXXXX)"
printf '%s\n' "$items" >"$tmp_items"
set +e
selected=$(fzf \
  --multi \
  --ansi \
  --no-preview \
  --layout=reverse \
  --cycle \
  --border=rounded \
  --border-label=' 󰌹  Open URL ' \
  --prompt=' 󰖟  ' \
  --pointer='▌' \
  --marker='●' \
  --bind='tab:toggle+down,btab:toggle+up' \
  --delimiter='\t' \
  --with-nth=1,2 \
  <"$tmp_items" 2>>"$log")
fzf_status=$?
set -e
rm -f "$tmp_items"
printf 'fzf status: %s\nselected:\n%s\n' "$fzf_status" "$selected" >>"$log"
if (( fzf_status > 1 && fzf_status != 130 )); then
  printf 'tmux-fzf-url: fzf failed with status %s\n\nLog: %s\nPress Ctrl-C/Esc to close.\n' "$fzf_status" "$log"
  sleep 600
  exit "$fzf_status"
fi
[[ -z "$selected" ]] && exit 0

printf '%s\n' "$selected" | while IFS= read -r line; do
  [[ -z "$line" ]] && continue
  url="${line#*$'\t'}"
  [[ "$url" == "$line" ]] && url="$(printf '%s\n' "$line" | sed -E 's/^ *[0-9]+ *│ *//')"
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
