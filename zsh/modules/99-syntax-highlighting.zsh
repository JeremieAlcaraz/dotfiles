# Widget-wrapping plugins and syntax highlighting must load last.
# The active profile guarantees ordering and exclusive suggestion engines.

if typeset -f zsh_plugins_load_phase >/dev/null 2>&1; then
  zsh_plugins_load_phase widgets
else
  echo "warning: Zsh plugin system not loaded; suggestions and syntax highlighting are unavailable" >&2
fi
