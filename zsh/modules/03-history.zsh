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
#
# NOTE: this file is `source`d directly at the top level of the interactive
# shell (not inside a function), so `local keymap` here would NOT scope the
# variable - it behaves like a global declaration. If `keymap` leaks as a
# global with a value (e.g. "vicmd" from the last loop iteration), a later
# bare `local keymap`/`typeset keymap` elsewhere (e.g. fzf-tab.zsh) triggers
# zsh's typeset introspection behavior and prints `keymap=<value>` to stdout.
# That's the stray "keymap=vicmd" line seen at shell startup. Fix: iterate in
# a subshell-free loop but always unset the variable when done so it never
# leaks into global scope.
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
unset keymap
