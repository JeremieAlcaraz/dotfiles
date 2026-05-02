# Keymap migration AI (Avante)

## Namespace retenu
- `<leader>a` → AI (racine)
- `<leader>ac*` → Avante
- `<leader>av*` → CodeCompanion
- `<leader>ao*` / `<leader>aa` / `<leader>ax` → OpenCode

## Matrice
| Keymap | Outil | Statut | Raison |
|---|---|---|---|
| `<leader>acc` | Avante Chat | gardé | préfixe Avante dédié |
| `<leader>act` | Avante Toggle | gardé | préfixe Avante dédié |
| `<leader>acr` | Avante Refresh | gardé | préfixe Avante dédié |
| `<leader>av` | CodeCompanion Chat | gardé | existant, pas de collision |
| `<leader>ay` | CodeCompanion Inline | gardé | existant, pas de collision |
| `<leader>at` | CodeCompanion Actions | gardé | existant, pas de collision |
| `<leader>ao` | OpenCode Toggle | gardé | existant, pas de collision |
| `<leader>aa` | OpenCode Ask | gardé | existant, pas de collision |
| `<leader>ax` | OpenCode Select | gardé | existant, pas de collision |

## Résultat
Aucune collision active sur `<leader>a*`.
