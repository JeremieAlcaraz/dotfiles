# Generic Zsh plugin registry.
# Plugin adapters register metadata and callbacks; profiles only list IDs.

typeset -ga ZSH_PLUGIN_IDS=()
typeset -gA ZSH_PLUGIN_PHASE=()
typeset -gA ZSH_PLUGIN_ORDER=()
typeset -gA ZSH_PLUGIN_GROUP=()
typeset -gA ZSH_PLUGIN_LOAD_FUNCTION=()
typeset -gA ZSH_PLUGIN_DOCTOR_FUNCTION=()
typeset -gA ZSH_PLUGIN_LOADED=()

zsh_plugin_register() {
  emulate -L zsh

  local id="${1:-}"
  local phase="${2:-}"
  local order="${3:-}"
  local group="${4:-}"
  local load_function="${5:-}"
  local doctor_function="${6:-}"

  if [[ -z "$id" || -z "$phase" || -z "$order" || -z "$load_function" ]]; then
    print -ru2 -- "zsh-plugins: invalid registration (id, phase, order and load function are required)"
    return 1
  fi

  if [[ -n "${ZSH_PLUGIN_PHASE[$id]-}" ]]; then
    print -ru2 -- "zsh-plugins: duplicate plugin registration: $id"
    return 1
  fi

  ZSH_PLUGIN_IDS+=("$id")
  ZSH_PLUGIN_PHASE[$id]="$phase"
  ZSH_PLUGIN_ORDER[$id]="$order"
  ZSH_PLUGIN_GROUP[$id]="$group"
  ZSH_PLUGIN_LOAD_FUNCTION[$id]="$load_function"
  ZSH_PLUGIN_DOCTOR_FUNCTION[$id]="$doctor_function"
}
