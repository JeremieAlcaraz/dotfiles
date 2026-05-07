# One-command remote dev entrypoint for j12zdotcom on Acacia.
#
# Preferred usage from a normal Ghostty shell:
#   acdev
#
# Sesh usage:
#   sesh connect j12z-acacia
#
# When launched by the `j12z-acacia` sesh session, local tmux prefix bindings
# forward p/r/l to the remote tmux session so the remote session can own the
# project controls without disabling tmux-floax globally.

acdev() {
  local host="${ACDEV_HOST:-acacia}"
  local session="${ACDEV_SESSION:-j12z-acacia}"
  local repo="${ACDEV_REPO:-/srv/j12zdotcom/repo}"

  # If acdev is started inside a local tmux session named j12z-acacia (the sesh
  # path), bridge the project keys to the nested remote tmux. Outside that
  # session, preserve the global behavior: p => floax, r => rename-window,
  # l => refresh-client.
  if [[ -n "${TMUX:-}" ]] && command -v tmux >/dev/null 2>&1; then
    tmux bind-key p run-shell "if [ '#{session_name}' = '$session' ]; then tmux send-prefix; tmux send-keys p; else '$HOME/.config/tmux/plugins/tmux-floax/scripts/floax.sh'; fi"
    tmux bind-key r run-shell "if [ '#{session_name}' = '$session' ]; then tmux send-prefix; tmux send-keys r; else tmux command-prompt 'rename-window %%'; fi"
    tmux bind-key l run-shell "if [ '#{session_name}' = '$session' ]; then tmux send-prefix; tmux send-keys l; else tmux refresh-client; fi"
  fi

  local remote_script
  remote_script=$(cat <<REMOTE
set -euo pipefail
session='${session}'
repo='${repo}'
cd "\$repo"

# Create the persistent remote tmux session once. Subsequent acdev calls attach.
if ! tmux has-session -t "\$session" 2>/dev/null; then
  tmux new-session -d -s "\$session" -c "\$repo" 'nvim; exec \${SHELL:-/bin/bash} -i'
  tmux rename-window -t "\$session:1" editor 2>/dev/null || true
fi

# Remote, project-specific controls. tmux key bindings are server-global, so each
# bind is guarded by session_name. This effectively disables floax only for this
# session while preserving normal behavior elsewhere.
tmux bind-key p run-shell "if [ '#{session_name}' = '\$session' ]; then tmux display-popup -E -w 95% -h 85% -d '\$repo' -T 'j12z process-compose' 'process-compose attach -p 8080'; else \$HOME/.config/tmux/plugins/tmux-floax/scripts/floax.sh 2>/dev/null || tmux display-message 'tmux-floax unavailable'; fi"

tmux bind-key r run-shell "if [ '#{session_name}' = '\$session' ]; then tmux confirm-before -p 'Restart j12z dev runtime? (y/n)' 'run-shell \"sudo systemctl restart j12z-dev-runtime.service\"'; else tmux command-prompt 'rename-window %%'; fi"

tmux bind-key l run-shell "if [ '#{session_name}' = '\$session' ]; then tmux display-popup -E -w 95% -h 80% -d '\$repo' -T 'j12z logs' 'process-compose process logs core,web,db -p 8080 -f -n 200'; else tmux refresh-client; fi"

tmux attach-session -t "\$session"
REMOTE
)

  local encoded
  encoded=$(printf '%s' "$remote_script" | base64 | tr -d '\n')
  ssh -t "$host" "tmp=\$(mktemp /tmp/acdev.XXXXXX.sh); printf '%s' '$encoded' | base64 -d > \$tmp; bash \$tmp; status=\$?; rm -f \$tmp; exit \$status"
}
