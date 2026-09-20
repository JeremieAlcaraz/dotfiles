# Régressions du healer — issue #164

```sh
python3 aerospace/tests/test_healer.py
shellcheck aerospace/aerospace-login-healer.sh aerospace/reload-sketchybar-when-ready.sh
```

Les tests remplacent sondes, lancement, sommeil et détection des processus. Aucun
`launchctl`, `open`, kill ou redémarrage des applications utilisateur n'est exécuté.

## Politique de récupération

- Sonde via `/opt/homebrew/bin/aerospace`, jamais le wrapper auto-lanceur.
- Trois essais, délai de cinq secondes entre essais, timeout avec kill-after pour
  le **client uniquement**. Sans outil timeout, aucune récupération.
- AeroSpace présent mais injoignable : conserver l'instance, journaliser, demander
  une investigation manuelle. Un blocage réel peut donc nécessiter une intervention.
- AeroSpace absent : recontrôler sa présence, puis `launchctl kickstart` **sans -k**.
  `open -g` est réservé au cas où le job est absent (code 113), jamais à un timeout.
- SketchyBar présent : query + événement, jamais de restart/reload automatique.
- Le hook historique `reload-sketchybar-when-ready.sh` synchronise désormais en place.
  Son lien est déclaré dans `install.conf.yaml`.

Les erreurs de sonde contiennent code retour, durée et sortie bornée à 500 caractères,
mais aucune requête sur les titres de fenêtres. Les sondes réussies restent silencieuses.
Le verrou empêche le chevauchement des passages du healer ; le hook de démarrage
peut envoyer le même événement, sans reconstruire la barre.

## Validation runtime sans perturber le workspace

Comparer les PID AeroSpace/SketchyBar et le compteur `runs` du LaunchAgent avant/après
un passage naturel (60 secondes). Ne pas utiliser `kickstart -k` pour valider.
Lire `~/Library/Logs/aerospace-login-healer.log` pour les échecs transitoires.
Le correctif supprime les redémarrages destructifs ; il ne prétend pas résoudre
la cause interne de toute lenteur AeroSpace.
