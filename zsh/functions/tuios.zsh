# TUIOS corrigé (~/code/tuios-patched) : les mises à jour passent par son gestionnaire.
# Le `tuios update` officiel installerait la release stock par-dessus le binaire
# actif et ferait perdre le patch ; on l’intercepte donc ici.
#   tuios update [VERSION]   télécharger, patcher, tester, puis activer
#   tuios patched status     version active et version de retour arrière
#   tuios patched rollback   revenir au client précédent (aussi : install, use-stock)
# La reprise protégée est activée seulement sur les machines initialisées.
tuios() {
  local manager="$HOME/code/tuios-patched/tuiosctl"
  local recovery="$HOME/dotfiles/tuios/recovery.py"
  local state="$HOME/.local/state/tuios-recovery"
  case "${1:-}" in
    recovery)
      shift
      command python3 "$recovery" "${@:-status}"
      ;;
    ''|kill-server)
      if [[ -d "$state" && $# -le 1 ]]; then
        local action=open
        [[ ${1:-} == kill-server ]] && action=stop
        command python3 "$recovery" "$action"
      else
        command tuios "$@"
      fi
      ;;
    update)
      shift
      "$manager" update "$@"
      ;;
    patched)
      shift
      "$manager" "${@:-status}"
      ;;
    *)
      command tuios "$@"
      ;;
  esac
}
