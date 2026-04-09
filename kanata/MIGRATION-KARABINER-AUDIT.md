# Audit Karabiner -> Kanata (profil actif)

Source auditée:
- `karabiner/.config/karabiner/karabiner.json`
- Profil sélectionné: `Default profile`

## Règles actives détectées (enabled)

1. Désactiver Option+Shift+O (Ø) globalement
2. jk rapide (<250 ms) → Escape
3. jl rapide (<200 ms) → Ctrl+Shift+J
4. jh rapide (<200 ms) → Ctrl+Shift+K
5. Tab to CMD+OPTION+CTRL when held, Tab when tapped
6. Inverser < et @ ainsi que > et # (avec Option/Alt)
7. (sans description): caps_lock -> Hyper (Cmd+Ctrl+Option+Shift)

## Faisabilité de migration

- 1) Option+Shift+O -> vk_none: **migrable**
- 2/3/4) Chords simultanés jk/jl/jh: **migrable** (combos/chords Kanata, timing à ajuster)
- 5) Tab dual-role tap/hold: **migrable** (`tap-hold`)
- 6) Inversion de touches avec variantes Option/Shift+Option: **migrable**
- 7) Caps -> Hyper: **migrable**

## Risques / points d’attention

- Conflit possible avec config Kanata actuelle (home-row mods, caps déjà mappé).
- Les timings Karabiner (200ms) peuvent nécessiter tuning côté Kanata.
- AZERTY / `non_us_backslash` / `grave_accent_and_tilde`: vérifier les keycodes Kanata exacts sur ta machine.

## Plan d’intégration dans `kanata/kanata.kbd`

1. Commenter l’intégralité de la config actuelle.
2. Ajouter une section `migrated-from-karabiner` à la suite.
3. Implémenter les 7 règles ci-dessus dans un layer principal.
4. Lancer tests manuels ciblés (chords, tab hold, inversion symboles, caps hyper).
5. Ajuster les timings.
