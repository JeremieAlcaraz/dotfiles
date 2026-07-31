# Profile resolution, validation, phased loading and user-facing commands.

typeset -g ZSH_PLUGIN_SYSTEM_DIR="${ZSH_PLUGIN_SYSTEM_DIR:-${ZSH_CONFIG_DIR}/plugin-system}"
typeset -g ZSH_PLUGIN_STATE_DIR="${ZSH_PLUGIN_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/zsh}"
typeset -g ZSH_PLUGIN_STATE_FILE="${ZSH_PLUGIN_STATE_FILE:-${ZSH_PLUGIN_STATE_DIR}/plugin-profile}"
typeset -g ZSH_PLUGIN_DEFAULT_PROFILE="${ZSH_PLUGIN_DEFAULT_PROFILE:-stable}"
typeset -g ZSH_PLUGIN_CURRENT_PROFILE=""
typeset -g ZSH_PLUGIN_PROFILE_SOURCE=""
typeset -ga ZSH_PLUGIN_ACTIVE_PLUGINS=()

zsh_plugins_profile_names() {
  emulate -L zsh
  local file
  for file in "$ZSH_PLUGIN_SYSTEM_DIR"/profiles/*.zsh(N); do
    print -r -- "${${file:t}%.zsh}"
  done
}

zsh_plugins_resolve_profile() {
  emulate -L zsh
  local profile="${1:-}"
  local profile_file="$ZSH_PLUGIN_SYSTEM_DIR/profiles/${profile}.zsh"
  local -a profile_plugins=()

  if [[ -z "$profile" || ! -r "$profile_file" ]]; then
    print -ru2 -- "zsh-plugins: unknown profile: ${profile:-<empty>}"
    return 1
  fi

  source "$profile_file"
  reply=("${profile_plugins[@]}")
}

zsh_plugins_validate_profile() {
  emulate -L zsh
  local profile="${1:-}"
  local plugin group doctor_function
  local -A groups=()
  local -a errors=()

  zsh_plugins_resolve_profile "$profile" || return 1
  local -a plugins=("${reply[@]}")

  for plugin in "${plugins[@]}"; do
    if [[ -z "${ZSH_PLUGIN_PHASE[$plugin]-}" ]]; then
      errors+=("profile '$profile' references unknown plugin '$plugin'")
      continue
    fi

    group="${ZSH_PLUGIN_GROUP[$plugin]-}"
    if [[ -n "$group" ]]; then
      if [[ -n "${groups[$group]-}" ]]; then
        errors+=("plugins '${groups[$group]}' and '$plugin' both claim exclusive group '$group'")
      else
        groups[$group]="$plugin"
      fi
    fi

    doctor_function="${ZSH_PLUGIN_DOCTOR_FUNCTION[$plugin]-}"
    if [[ -n "$doctor_function" ]] && typeset -f "$doctor_function" >/dev/null 2>&1; then
      local diagnostic=""
      diagnostic="$($doctor_function 2>&1)" || errors+=("$plugin: ${diagnostic:-dependency check failed}")
    fi
  done

  if (( ${#errors[@]} )); then
    local error
    for error in "${errors[@]}"; do
      print -ru2 -- "zsh-plugins: $error"
    done
    return 1
  fi

  reply=("${plugins[@]}")
}

zsh_plugins_initialize() {
  emulate -L zsh
  local requested=""

  if [[ -n "${ZSH_PLUGIN_PROFILE:-}" ]]; then
    requested="$ZSH_PLUGIN_PROFILE"
    ZSH_PLUGIN_PROFILE_SOURCE="environment"
  elif [[ -r "$ZSH_PLUGIN_STATE_FILE" ]]; then
    IFS= read -r requested < "$ZSH_PLUGIN_STATE_FILE"
    ZSH_PLUGIN_PROFILE_SOURCE="state"
  else
    requested="$ZSH_PLUGIN_DEFAULT_PROFILE"
    ZSH_PLUGIN_PROFILE_SOURCE="default"
  fi

  # A temporary profile must not leak into shells started from this one.
  unset ZSH_PLUGIN_PROFILE

  if ! zsh_plugins_validate_profile "$requested"; then
    if [[ "$requested" == "$ZSH_PLUGIN_DEFAULT_PROFILE" ]]; then
      print -ru2 -- "zsh-plugins: default profile '$requested' is invalid; no managed plugins will load"
      ZSH_PLUGIN_CURRENT_PROFILE="invalid"
      ZSH_PLUGIN_ACTIVE_PLUGINS=()
      return 1
    fi

    print -ru2 -- "zsh-plugins: falling back to '$ZSH_PLUGIN_DEFAULT_PROFILE'"
    requested="$ZSH_PLUGIN_DEFAULT_PROFILE"
    ZSH_PLUGIN_PROFILE_SOURCE="fallback"
    zsh_plugins_validate_profile "$requested" || {
      ZSH_PLUGIN_CURRENT_PROFILE="invalid"
      ZSH_PLUGIN_ACTIVE_PLUGINS=()
      return 1
    }
  fi

  ZSH_PLUGIN_CURRENT_PROFILE="$requested"
  ZSH_PLUGIN_ACTIVE_PLUGINS=("${reply[@]}")
}

zsh_plugins_load_phase() {
  emulate -L zsh
  local phase="${1:-}"
  local plugin load_function entry
  local -a entries=()

  for plugin in "${ZSH_PLUGIN_ACTIVE_PLUGINS[@]}"; do
    [[ "${ZSH_PLUGIN_PHASE[$plugin]-}" == "$phase" ]] || continue
    [[ -n "${ZSH_PLUGIN_LOADED[$plugin]-}" ]] && continue
    entry="$(printf '%04d:%s' "${ZSH_PLUGIN_ORDER[$plugin]}" "$plugin")"
    entries+=("$entry")
  done

  for entry in ${(on)entries}; do
    plugin="${entry#*:}"
    load_function="${ZSH_PLUGIN_LOAD_FUNCTION[$plugin]}"
    if ! typeset -f "$load_function" >/dev/null 2>&1; then
      print -ru2 -- "zsh-plugins: loader function missing for '$plugin': $load_function"
      return 1
    fi
    "$load_function" || {
      print -ru2 -- "zsh-plugins: failed to load '$plugin'"
      return 1
    }
    ZSH_PLUGIN_LOADED[$plugin]=1
  done
}

zsh_plugins_persist_profile() {
  emulate -L zsh
  local profile="${1:-}"
  local temp_file

  zsh_plugins_validate_profile "$profile" || return 1
  command mkdir -p "$ZSH_PLUGIN_STATE_DIR" || return 1
  temp_file="${ZSH_PLUGIN_STATE_FILE}.tmp.$$"
  print -r -- "$profile" >| "$temp_file" || return 1
  command mv -f "$temp_file" "$ZSH_PLUGIN_STATE_FILE" || return 1
}

zsh_plugins_usage() {
  cat <<'EOF'
Usage: zsh-plugins <command> [profile]

Commands:
  list               List available profiles
  current            Show the active profile and its source
  doctor [profile]   Validate a profile and all its dependencies
  try <profile>      Open a temporary child shell; exit returns to this shell
  profile <profile>  Persist a profile and restart Zsh
  reset              Restore the repository default profile and restart Zsh
  help               Show this help
EOF
}

zsh-plugins() {
  emulate -L zsh
  local command_name="${1:-help}"
  local profile="${2:-}"

  case "$command_name" in
    list)
      local name marker
      for name in ${(f)"$(zsh_plugins_profile_names)"}; do
        marker=" "
        [[ "$name" == "$ZSH_PLUGIN_CURRENT_PROFILE" ]] && marker="*"
        printf '%s %s\n' "$marker" "$name"
      done
      ;;
    current)
      print -r -- "$ZSH_PLUGIN_CURRENT_PROFILE ($ZSH_PLUGIN_PROFILE_SOURCE)"
      ;;
    doctor)
      profile="${profile:-$ZSH_PLUGIN_CURRENT_PROFILE}"
      if zsh_plugins_validate_profile "$profile"; then
        print -r -- "zsh-plugins: profile '$profile' is healthy"
      else
        return 1
      fi
      ;;
    try)
      [[ -n "$profile" ]] || { print -ru2 -- "zsh-plugins: try requires a profile"; return 1; }
      zsh_plugins_validate_profile "$profile" || return 1
      print -r -- "zsh-plugins: temporary profile '$profile' (exit to return to '$ZSH_PLUGIN_CURRENT_PROFILE')"
      ZSH_PLUGIN_PROFILE="$profile" command zsh
      ;;
    profile)
      [[ -n "$profile" ]] || { print -ru2 -- "zsh-plugins: profile requires a profile name"; return 1; }
      zsh_plugins_persist_profile "$profile" || return 1
      print -r -- "zsh-plugins: selected '$profile'"
      if [[ -n "${ZSH_PLUGINS_NO_RESTART:-}" ]]; then
        print -r -- "zsh-plugins: restart skipped because ZSH_PLUGINS_NO_RESTART is set"
      else
        exec zsh
      fi
      ;;
    reset)
      command rm -f "$ZSH_PLUGIN_STATE_FILE"
      print -r -- "zsh-plugins: restored default profile '$ZSH_PLUGIN_DEFAULT_PROFILE'"
      if [[ -n "${ZSH_PLUGINS_NO_RESTART:-}" ]]; then
        print -r -- "zsh-plugins: restart skipped because ZSH_PLUGINS_NO_RESTART is set"
      else
        exec zsh
      fi
      ;;
    help|-h|--help)
      zsh_plugins_usage
      ;;
    *)
      print -ru2 -- "zsh-plugins: unknown command: $command_name"
      zsh_plugins_usage >&2
      return 1
      ;;
  esac
}
