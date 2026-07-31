# Entry point for the repository-native Zsh plugin system.

typeset -g ZSH_PLUGIN_SYSTEM_DIR="${ZSH_PLUGIN_SYSTEM_DIR:-${ZSH_CONFIG_DIR}/plugin-system}"

source "$ZSH_PLUGIN_SYSTEM_DIR/registry.zsh"

for plugin_adapter in "$ZSH_PLUGIN_SYSTEM_DIR"/plugins/*.zsh(N); do
  source "$plugin_adapter"
done
unset plugin_adapter

source "$ZSH_PLUGIN_SYSTEM_DIR/loader.zsh"
zsh_plugins_initialize
