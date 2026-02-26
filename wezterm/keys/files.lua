-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/keys/files.lua - MISE À JOUR avec chemins raccourcis
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require('wezterm')
local act = wezterm.action
local tab_limit = require("config.tab_limit")
local utils = require('utils')

local M = {}

--- Génère le script bash pour la recherche de fichiers récents
--- @return string Le script bash complet
local function generate_recent_files_script()
  local constants = utils.constants
  local helpers = utils.helpers
  
  -- Construction des patterns d'extensions
  local find_pattern = helpers.build_find_pattern(constants.ALL_EXTENSIONS)
  local grep_pattern = helpers.build_grep_pattern(constants.ALL_EXTENSIONS)
  
  return string.format([[
# Configuration
nvim_data_dir="%s"
recent_files=""
method_used=""

echo "%s"

# ──────────────────────────────────────────────────────────────
# Méthode 1: Base de données smart_open (le plus précis)
# ──────────────────────────────────────────────────────────────
if [ -f "$nvim_data_dir/smart_open.sqlite3" ]; then
  echo "%s Méthode 1: Consultation smart_open.sqlite3..."
  recent_files=$(sqlite3 "$nvim_data_dir/smart_open.sqlite3" \
    "SELECT path FROM files WHERE path LIKE '%%.%%' ORDER BY last_open DESC LIMIT 30;" 2>/dev/null | \
    while read file; do [ -f "$file" ] && echo "$file"; done)
  
  if [ -n "$recent_files" ]; then
    method_used="smart_open.sqlite3"
  fi
fi

# ──────────────────────────────────────────────────────────────
# Méthode 2: Historique Telescope
# ──────────────────────────────────────────────────────────────
if [ -z "$recent_files" ] && [ -f "$nvim_data_dir/telescope_history" ]; then
  echo "%s Méthode 2: Lecture telescope_history..."
  recent_files=$(cat "$nvim_data_dir/telescope_history" | \
    while read file; do [ -f "$file" ] && echo "$file"; done | head -20)
  
  if [ -n "$recent_files" ]; then
    method_used="telescope_history"
  fi
fi

# ──────────────────────────────────────────────────────────────
# Méthode 3: Fichier shada (si disponible)
# ──────────────────────────────────────────────────────────────
if [ -z "$recent_files" ]; then
  shada_file="$nvim_data_dir/shada/main.shada"
  if [ -f "$shada_file" ]; then
    echo "%s Méthode 3: Extraction depuis shada..."
    recent_files=$(strings "$shada_file" | \
      grep -E '^/' | \
      grep -E '%s' | \
      head -30 | \
      while read file; do [ -f "$file" ] && echo "$file"; done)
    
    if [ -n "$recent_files" ]; then
      method_used="shada/main.shada"
    fi
  fi
fi

# ──────────────────────────────────────────────────────────────
# Méthode 4: v:oldfiles direct de Neovim
# ──────────────────────────────────────────────────────────────
if [ -z "$recent_files" ] && command -v nvim >/dev/null 2>&1; then
  echo "%s Méthode 4: Consultation v:oldfiles Neovim..."
  recent_files=$(nvim --headless \
    -c 'for file in v:oldfiles | if filereadable(file) | echo file | endif | endfor' \
    -c 'qa' 2>/dev/null | head -20)
  
  if [ -n "$recent_files" ]; then
    method_used="v:oldfiles"
  fi
fi

# ──────────────────────────────────────────────────────────────
# Méthode 5: Fichiers récemment modifiés (répertoire courant)
# ──────────────────────────────────────────────────────────────
if [ -z "$recent_files" ]; then
  echo "%s Méthode 5: Fichiers récents du répertoire courant..."
  recent_files=$(find . -type f %s -exec ls -t {} + 2>/dev/null | head -25)
  
  if [ -n "$recent_files" ]; then
    method_used="fichiers récents locaux"
  fi
fi

# ──────────────────────────────────────────────────────────────
# Méthode 6: Recherche récursive simple
# ──────────────────────────────────────────────────────────────
if [ -z "$recent_files" ]; then
  echo "%s Méthode 6: Recherche récursive simple..."
  recent_files=$(find . -type f %s 2>/dev/null | head -20)
  
  if [ -n "$recent_files" ]; then
    method_used="recherche récursive"
  fi
fi

# ──────────────────────────────────────────────────────────────
# Méthode 7: Dossiers de développement standards (fallback ultime)
# ──────────────────────────────────────────────────────────────
if [ -z "$recent_files" ]; then
  echo "%s Méthode 7: Recherche dans les dossiers de dev..."
  for dir in ~/Projects ~/Code ~/Developer ~/Documents ~/.config; do
    if [ -d "$dir" ]; then
      recent_files=$(find "$dir" -type f \( \
        -name "*.lua" -o -name "*.py" -o -name "*.js" -o -name "*.md" \
        \) -exec ls -t {} + 2>/dev/null | head -15)
      
      if [ -n "$recent_files" ]; then
        method_used="dossier $dir"
        break
      fi
    fi
  done
fi

# ──────────────────────────────────────────────────────────────
# Fonction de raccourcissement des chemins (bash)
# ──────────────────────────────────────────────────────────────
format_path() {
  local path="$1"
  # Remplacer le home par ~
  path="${path/#$HOME/~}"
  
  # Compter les niveaux de profondeur
  path_parts=$(echo "$path" | tr '/' ' ' | wc -w)
  if [ "$path_parts" -gt 4 ]; then
    # Extraire les 2-3 dernières parties du chemin
    basename_file=$(basename "$path")
    dirname_path=$(dirname "$path")
    parent_dir=$(basename "$dirname_path")
    grandparent_dir=$(basename "$(dirname "$dirname_path")")
    
    if [ "$grandparent_dir" != "." ] && [ "$grandparent_dir" != "/" ] && [ "$grandparent_dir" != "~" ]; then
      echo ".../$grandparent_dir/$parent_dir/$basename_file"
    else
      echo ".../$parent_dir/$basename_file"
    fi
  else
    echo "$path"
  fi
}

# ──────────────────────────────────────────────────────────────
# Sélection avec fzf et ouverture (avec chemins raccourcis)
# ──────────────────────────────────────────────────────────────
if [ -n "$recent_files" ]; then
  echo "%s $method_used"
  echo ""
  
  # Créer les chemins raccourcis pour l'affichage
  display_files=""
  original_files=""
  while IFS= read -r file; do
    if [ -n "$file" ]; then
      short_path=$(format_path "$file")
      display_files="$display_files$short_path"$'\n'
      original_files="$original_files$file"$'\n'
    fi
  done <<< "$recent_files"
  
  # Utiliser fzf avec les chemins raccourcis
  selected_short=$(echo -n "$display_files" | fzf \
    --preview 'head -20 {}' \
    --height=50%% \
    --reverse \
    --header="📁 Fichiers récents ($method_used)")
  
  if [ -n "$selected_short" ]; then
    # Retrouver le chemin complet original
    line_num=$(echo -n "$display_files" | grep -n "^$selected_short$" | cut -d: -f1)
    selected_full=$(echo -n "$original_files" | sed -n "${line_num}p")
    
    echo "%s $selected_full"
    nvim "$selected_full"
  fi
else
  echo "%s"
  echo "Vérifiez que Neovim a été utilisé récemment ou qu'il y a des fichiers de code dans les dossiers courants."
  read -p "Appuyez sur Entrée pour fermer..."
fi
]],
    constants.PATHS.NVIM_DATA,
    constants.MESSAGES.SEARCH_START,
    constants.EMOJIS.DATABASE,
    constants.EMOJIS.TELESCOPE,
    constants.EMOJIS.MEMORY,
    grep_pattern,
    constants.EMOJIS.LIGHTNING,
    constants.EMOJIS.FOLDER,
    find_pattern,
    constants.EMOJIS.SEARCH,
    find_pattern,
    constants.EMOJIS.HOME,
    constants.MESSAGES.SUCCESS,
    constants.MESSAGES.OPENING,
    constants.MESSAGES.NO_FILES
  )
end

function M.get_keys()
  return {
    -- ═══════════════════════════════════════════════════════════════════
    -- Raccourci fichiers récents avec fzf + neovim (chemins raccourcis)
    -- ═══════════════════════════════════════════════════════════════════
    {
      key = "r",
      mods = "CMD|OPT|CTRL|SHIFT",
      action = tab_limit.guard_action(act.SpawnCommandInNewTab {
        args = { "/usr/bin/env", "bash", "-lc", generate_recent_files_script() },
      }),
    },

    -- ═══════════════════════════════════════════════════════════════════
    -- LEADER+o : ouvre la sélection comme chemin de fichier dans neovim
    -- Utile pour les chemins wrappés sur plusieurs lignes (output AI)
    -- Usage : sélectionner le chemin à la souris → CTRL+B puis o
    -- ═══════════════════════════════════════════════════════════════════
    {
      key = "o",
      mods = "LEADER",
      action = wezterm.action_callback(function(window, pane)
        local sel = window:get_selection_text_for_pane(pane)
        if not sel or sel == "" then return end

        -- Supprime sauts de ligne + indentation (wrapping terminal)
        local path = sel:gsub("\r?\n%s*", ""):gsub("^%s+", ""):gsub("%s+$", "")

        -- Extrait le chemin absolu (ignore le texte autour)
        local file_path = path:match("(/[%w%.%-%_%@~%%/]+)")
        if not file_path then return end

        -- Extrait numéro de ligne optionnel (/path/file:42)
        local p, line = sel:gsub("\r?\n%s*", ""):match("^(.+):(%d+):?%d*$")
        local args
        if p and line and p:match("^/") then
          args = { "nvim", "+" .. line, p }
        else
          args = { "nvim", file_path }
        end

        window:perform_action(
          wezterm.action.SpawnCommandInNewTab({ args = args }),
          pane
        )
      end),
    },

    -- ═══════════════════════════════════════════════════════════════════
    -- LEADER+p : picker fuzzy de tous les chemins absolus visibles.
    -- Utilise pane:get_logical_lines_as_text() qui joint les lignes
    -- soft-wrappées → trouve les chemins complets même wrappés.
    -- Joint aussi les hard-newlines d'agents (pattern: fin / + indent).
    -- Usage : CTRL+B puis p → fuzzy search → Enter pour ouvrir
    -- ═══════════════════════════════════════════════════════════════════
    {
      key = "p",
      mods = "LEADER",
      action = wezterm.action_callback(function(window, pane)
        -- Récupère les lignes logiques (joint le soft-wrap)
        local text = ""
        local ok = pcall(function() text = pane:get_logical_lines_as_text(300) end)

        if not ok or text == "" then
          -- Fallback : QuickSelect classique si l'API n'est pas dispo
          window:perform_action(wezterm.action.QuickSelectArgs({
            label = "ouvrir dans nvim",
            patterns = { "/[\\w./_\\-@~%]+" },
            action = wezterm.action_callback(function(win, p)
              local path = win:get_selection_text_for_pane(p)
              if path and path ~= "" then
                win:perform_action(
                  wezterm.action.SpawnCommandInNewTab({ args = { "nvim", path:gsub("%s+", "") } }), p
                )
              end
            end),
          }), pane)
          return
        end

        -- Joint les hard-newlines des agents (chemin/-\n    suite)
        text = text:gsub("/\n%s+([^%s/\n])", "/%1")

        -- Extrait tous les chemins absolus uniques
        local paths, seen = {}, {}
        for path in text:gmatch("(/[%w./_%-@~%%]+)") do
          if not seen[path] and #path > 5 then
            seen[path] = true
            table.insert(paths, { id = path, label = path })
          end
        end

        if #paths == 0 then return end

        window:perform_action(wezterm.action.InputSelector({
          title = "  Ouvrir dans neovim",
          choices = paths,
          fuzzy = true,
          action = wezterm.action_callback(function(win, p, id, _label)
            if id then
              win:perform_action(
                wezterm.action.SpawnCommandInNewTab({ args = { "nvim", id } }), p
              )
            end
          end),
        }), pane)
      end),
    },
  }
end

return M
