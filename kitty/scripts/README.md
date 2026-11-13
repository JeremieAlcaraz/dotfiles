# Shell Kitty et lancement tmux facultatif

Kitty ouvre désormais le shell par défaut (`shell .` dans `conf.d/shell.conf`), sans attachement automatique à tmux. Choisir ensuite `tmux attach` pour rejoindre tmux, `tuios` pour ouvrir TUIOS ou `mimirelation` pour rejoindre directement la session distante sur Jasmine. Les sessions déjà ouvertes continuent de fonctionner.

Le helper de restauration/attachement reste utilisable explicitement avec `~/.config/kitty/scripts/tmux-entry.sh`. Il ne dépend d’aucun nom de session fixe.

Après une modification, recharger la configuration avec **Ctrl+Cmd+,** sur macOS ; le choix du shell concerne les nouveaux terminaux. Référence : [documentation Kitty — shell et rechargement](https://sw.kovidgoyal.net/kitty/conf/#opt-kitty.shell).

## Stratégie

- **Une session réelle existe** : ne pas restaurer le layout et ne pas recharger les plugins. Attacher la dernière session utilisée (`session_last_attached`), ou une session disponible si aucune n’a encore été attachée. Utiliser son ID tmux pour éviter les ambiguïtés et résister aux renommages.
- **Préférence facultative** : `KITTY_TMUX_PREFERRED_SESSION` privilégie un nom exact s’il existe. Son absence ne déclenche jamais une restauration.
- **Aucune session réelle** : créer un bootstrap temporaire et exécuter `restore-last-good.sh`, qui restaure le snapshot complet, pas une session particulière. Les bootstraps Kitty/Ghostty ne comptent pas comme des sessions réelles.
- **Lancements simultanés** : verrou par socket tmux avec PID propriétaire, récupération des verrous dont le propriétaire est mort. Le chargement de configuration et la restauration sont sérialisés. L’auto-restauration concurrente de continuum est inhibée pendant le chargement de ses plugins.
- **Restauration terminée** : enregistrer son code de sortie puis choisir une session récupérée. Nettoyer le bootstrap si des sessions réelles ont été restaurées.
- **Échec, script absent ou fenêtre disparue** : attacher ce qui est disponible, sinon créer une session de secours (`main` par défaut).
- **Timeout** : après 180 secondes par défaut, rendre Kitty utilisable sans tuer la restauration en cours. Son runner conserve le verrou jusqu’à sa fin ; les sessions suivantes peuvent continuer à apparaître. Le bootstrap peut rester présent après ce cas dégradé.
- **Attachement impossible** : essayer à nouveau une session disponible, puis la session de secours, puis un shell de connexion.

La réconciliation des assistants reste en arrière-plan pour les sessions déjà vivantes. La récupération dépend des snapshots et sidecars effectivement enregistrés : ce mécanisme ne sauvegarde pas rétroactivement les changements non enregistrés. Un serveur encore vivant n’est pas fusionné automatiquement avec un ancien snapshot, qui pourrait recréer des sessions volontairement renommées ou supprimées.

## Options

- `KITTY_TMUX_PREFERRED_SESSION` : préférence facultative, aucun nom imposé.
- `KITTY_TMUX_SESSION` : nom de la session de secours, défaut `main`.
- `KITTY_TMUX_RESTORE_TIMEOUT_SECONDS` : attente maximale, défaut `180`.
- `TMUX_BIN`, `TMUX_RESTORE_SCRIPT`, `TMUX_ASSISTANT_RESTORE_SCRIPT` : overrides pour tests ou intégrations.

Journal : `~/.tmux/resurrect/kitty-entry.log`.

## Tests

```bash
bash kitty/scripts/test-tmux-entry.sh
```

Les tests utilisent un socket isolé et un HOME temporaire. Les attachements interactifs sont simulés, les créations, renommages, suppressions et restaurations de sessions utilisent un vrai tmux avec zsh. Le test du tri par dernière utilisation injecte des timestamps dans la sortie du serveur isolé. Aucune session ni sauvegarde personnelle n’est modifiée.

Références : manuel officiel `tmux(1)` (IDs, `session_last_attached`, `new-window`) et scripts locaux `tmux-continuum/continuum.tmux`, `tmux-continuum/scripts/continuum_restore.sh`, `tmux-assistant-resurrect/scripts/restore-last-good.sh`.
