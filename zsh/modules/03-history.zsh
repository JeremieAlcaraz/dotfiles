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
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[1;9A' beginning-of-buffer-or-history
bindkey '^[[1;9B' end-of-buffer-or-history
