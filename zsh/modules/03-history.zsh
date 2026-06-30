# Configuration historique basique
HISTFILE=$HOME/.zhistory
SAVEHIST=1000
HISTSIZE=999
setopt share_history
setopt hist_ignore_dups

# Navigation historique
bindkey '^[[A' history-search-backward
bindkey '^[[B' history-search-forward

# Terminal navigation sequences used by Kitty Cmd+Arrow mappings.
# Keep common Home/End variants because tmux/terminal modes may translate them.
for keymap in emacs viins vicmd; do
  bindkey -M "$keymap" '^[[H' beginning-of-line
  bindkey -M "$keymap" '^[[F' end-of-line
  bindkey -M "$keymap" '^[[1~' beginning-of-line
  bindkey -M "$keymap" '^[[4~' end-of-line
  bindkey -M "$keymap" '^[OH' beginning-of-line
  bindkey -M "$keymap" '^[OF' end-of-line
  bindkey -M "$keymap" '^[[1;9A' beginning-of-buffer-or-history
  bindkey -M "$keymap" '^[[1;9B' end-of-buffer-or-history

  # Kitty Option+Arrow mappings send Meta-b/Meta-f for word movement. Also keep
  # standard Alt+Arrow escape sequences for terminals/modes that emit CSI forms.
  bindkey -M "$keymap" '^[b' backward-word
  bindkey -M "$keymap" '^[f' forward-word
  bindkey -M "$keymap" '^[^[[D' backward-word
  bindkey -M "$keymap" '^[^[[C' forward-word
  bindkey -M "$keymap" '^[[1;3D' backward-word
  bindkey -M "$keymap" '^[[1;3C' forward-word
done
