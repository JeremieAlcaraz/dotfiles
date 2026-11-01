# TUIOS corrigé (~/code/tuios-patched) : les mises à jour passent par son gestionnaire.
# Le `tuios update` officiel installerait la release stock par-dessus le binaire
# actif et ferait perdre le patch ; on l’intercepte donc ici.
#   tuios update [VERSION]   télécharger, patcher, tester, puis activer
#   tuios patched status     version active et version de retour arrière
#   tuios patched rollback   revenir au client précédent (aussi : install, use-stock)
# Toute autre commande est transmise telle quelle au vrai binaire.
tuios() {
  local manager="$HOME/code/tuios-patched/tuiosctl"
  case "$1" in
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
