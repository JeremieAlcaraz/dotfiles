# AeroSpace : configuration et dépannage

La configuration AeroSpace est dans `aerospace.toml` et son installation Homebrew dans `../Brewfile`. Sur Marigold, le LaunchAgent principal est déclaré dans `~/code/infra/nix/home/aerospace.nix` ; `aerospace-login-healer.sh` effectue des contrôles de disponibilité et tente une récupération limitée lorsque le profil AeroSpace est actif. Consulter ces fichiers pour le comportement exact.

## Diagnostic

Si AeroSpace ne démarre pas ou si le tiling ne répond plus :

1. Vérifier dans Réglages Système → Confidentialité et sécurité → Accessibilité que l’accès est accordé à AeroSpace.
2. Consulter les logs et le LaunchAgent :

   ```bash
   /usr/bin/log show --last 5m --predicate 'process == "AeroSpace"' --style compact
   launchctl print "gui/$(id -u)/com.nikitabobko.aerospace"
   tail -n 50 ~/Library/Logs/AeroSpace/stderr.log
   ```

3. Vérifier la configuration et les scripts de ce dossier avant de modifier le service ou les permissions. En cas de problème après mise à jour, comparer aussi l’application installée et le `Brewfile`.

Les anciens comptes rendus `docs/AEROSPACE-BUG.md` et `docs/AEROSPACE-FIX.md`, retirés d’infra et consultables dans son historique Git (`git show 5c6c55cc:docs/AEROSPACE-FIX.md`), décrivaient notamment un refus d’accessibilité et un conflit de versions. Ces observations ne démontrent pas la cause d’un nouvel incident. Un redémarrage de service ne garantit pas la correction des permissions macOS ; éviter de réinitialiser TCC ou de désinstaller l’application sans diagnostic adapté.
