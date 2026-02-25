# ~/.config/zsh/functions/sesh-sessions.zsh

if command -v sesh >/dev/null 2>&1 && command -v fzf >/dev/null 2>&1; then
  sesh-sessions() {
    {
      exec </dev/tty
      exec <&1
      local session
      session=$(sesh list -t -c --icons | fzf --height 40% --reverse --border --border-label ' sesh ' --prompt '⚡  ')
      zle reset-prompt >/dev/null 2>&1 || true
      [[ -z "$session" ]] && return
      sesh connect "$session"
    }
  }

  zle -N sesh-sessions
  bindkey -M emacs '^[s' sesh-sessions
  bindkey -M vicmd '^[s' sesh-sessions
  bindkey -M viins '^[s' sesh-sessions
fi
