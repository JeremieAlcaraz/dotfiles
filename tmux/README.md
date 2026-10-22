# ~/.config/tmux/tmux.conf

## Install
Once everything has been installed it's time to run TPM, install first:
```bash
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
```

## Run
`Ctrl+I`

## Pi Work Graph — `Ctrl+A`, puis `g`

Dans un pane où Pi est au premier plan, **préfixe tmux → g** ouvre Work Graph ;
un second appui ou `Échap` ferme le panneau. Le préfixe reste `Ctrl+A`.
Le raccourci Pi direct `Ctrl+Shift+W` reste disponible.

- Le binding appelle `scripts/pi-work-graph.sh` avec l’ID du pane actif capturé.
- Il transmet uniquement `ESC [ 119 ; 6 u` (CSI-u `Ctrl+Shift+w`), jamais
  `/work-graph`, `Entrée` ou `Ctrl+w`. Le brouillon n’est ni effacé ni soumis.
- Un shell, un autre processus Node, un Pi en arrière-plan/suspendu ou le mode
  copie ne reçoit aucune touche : tmux affiche seulement une indication.
- La détection lit les noms de processus du groupe au premier plan sur le TTY,
  sans lire leurs arguments/environnements. `pane_current_command` ne suffit pas :
  il peut afficher `node` même quand le titre du processus Pi est `pi`.
- Limite volontaire : la détection vise le runtime Pi local dont le nom de
  processus est `pi`. Elle ne reconnaît pas un Pi distant via SSH ; un programme
  sans rapport nommé exactement `pi` pourrait être confondu. Ce n’est pas une
  frontière de sécurité. Comme tout envoi de touche, un changement de premier
  plan concurrent entre la vérification et l’envoi reste une course possible.

Le lien `~/.config/tmux/scripts/pi-work-graph.sh` doit pointer vers
`tmux/scripts/pi-work-graph.sh` et rester exécutable. Il est déclaré dans
`install.conf.yaml` : sans ce lien, tmux retourne `127` même si le binding est présent.

La configuration versionnée est `tmux/tmux.conf`, chargée via
`~/.config/tmux/tmux.conf` puis `~/.tmux.conf`. Le watcher existant la recharge
à la sauvegarde ; au besoin : `tmux source-file ~/.config/tmux/tmux.conf`.
**Aucun reload/redémarrage de Pi n’est requis**, si `pi-work-graph` est déjà chargé.
Vérifier le mapping avec `tmux list-keys -T prefix | grep 'pi-work-graph'`.

### Recette isolée

```bash
bash -n tmux/scripts/pi-work-graph.sh
python3 tmux/scripts/test-pi-work-graph.py
# Sur le Mac avec le wrapper tmux basé sur $HOME, sélectionner le binaire réel :
python3 tmux/scripts/test-pi-work-graph.py \
  --tmux "$HOME/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux" --check-installed
```

La recette lance un serveur/client tmux dédié sur PTY et un vrai Pi avec la vraie
extension Work Graph, dans un HOME temporaire, sans identifiants, modèle, MCP,
réseau de démarrage ou session persistée. Le dossier de test n’a pas de dépôt
Git : le panneau affiche donc son erreur locale attendue, sans requête Gitea.
Elle vérifie `Ctrl+A g`, fermeture/réouverture, rechargement du binding, brouillon
préservé, absence de saisie hors Pi et isolation des panes. Elle exige le mapping
Dotbot ; `--check-installed` vérifie aussi le lien exécutable dans le HOME réel.
Le serveur et les
processus de test sont arrêtés en fin de recette. Chemins ajustables via
`--tmux`, `--pi` et `--extension`.

Référence : `dotfiles#167`. Encodage hexadécimal selon `tmux(1)`, `send-keys -H` ;
le raccourci est déclaré dans `agents/extensions/pi-work-graph/index.ts`.
