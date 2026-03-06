-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/mouse.lua
--
-- IMPORTANT: définir mouse_bindings remplace TOUS les défauts WezTerm.
-- Il faut donc explicitement les remettre + ajouter nos personnalisations.
--
-- Double-clic → sélectionne la ligne logique et la copie dans le clipboard
-- en supprimant l'indentation de début et les espaces de fin.
-- Triple-clic sur un chemin absolu → ouvre dans un nouvel onglet neovim.
-- Pour les chemins wrappés (hard newlines agents) : SHIFT+clic + LEADER+o.
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local act = wezterm.action
local M = {}

local function copy_trimmed_selection(window, pane)
  local sel = window:get_selection_text_for_pane(pane)
  if not sel or sel == "" then
    return
  end

  local trimmed = sel:gsub("^%s+", ""):gsub("%s+$", "")
  if trimmed == "" then
    return
  end

  window:copy_to_clipboard(trimmed, "ClipboardAndPrimarySelection")
end

function M.apply(config)
  config.mouse_bindings = {
    -- ════════════════════════════════════════════════════════════════
    -- Défauts WezTerm (obligatoires sinon tout le comportement souris
    -- est cassé quand on définit mouse_bindings)
    -- ════════════════════════════════════════════════════════════════

    -- Clic simple : positionnement du curseur
    { event = { Down = { streak = 1, button = "Left" } }, mods = "NONE",
      action = act.SelectTextAtMouseCursor("Cell") },

    -- Double-clic : sélectionne la ligne logique
    { event = { Down = { streak = 2, button = "Left" } }, mods = "NONE",
      action = act.SelectTextAtMouseCursor("Line") },

    -- Triple-clic (Down) : sélectionne la ligne logique
    { event = { Down = { streak = 3, button = "Left" } }, mods = "NONE",
      action = act.SelectTextAtMouseCursor("Line") },

    -- Drag : étend la sélection
    { event = { Drag = { streak = 1, button = "Left" } }, mods = "NONE",
      action = act.ExtendSelectionToMouseCursor("Cell") },
    { event = { Drag = { streak = 2, button = "Left" } }, mods = "NONE",
      action = act.ExtendSelectionToMouseCursor("Line") },
    { event = { Drag = { streak = 3, button = "Left" } }, mods = "NONE",
      action = act.ExtendSelectionToMouseCursor("Line") },

    -- SHIFT+clic : étend la sélection (utile pour sélectionner sur 2 lignes)
    { event = { Down = { streak = 1, button = "Left" } }, mods = "SHIFT",
      action = act.ExtendSelectionToMouseCursor("Cell") },

    -- Release clic simple : finalise la sélection sans ouvrir de lien
    { event = { Up = { streak = 1, button = "Left" } }, mods = "NONE",
      action = act.CompleteSelection("PrimarySelection") },

    -- CTRL+clic : ouvre explicitement le lien sous le curseur
    { event = { Up = { streak = 1, button = "Left" } }, mods = "CTRL",
      action = act.OpenLinkAtMouseCursor },

    -- Release double-clic : garde la ligne sélectionnée et la copie
    { event = { Up = { streak = 2, button = "Left" } }, mods = "NONE",
      action = wezterm.action_callback(function(window, pane)
        window:perform_action(act.CompleteSelection("PrimarySelection"), pane)
        copy_trimmed_selection(window, pane)
      end) },

    -- Clic milieu : colle depuis la sélection primaire
    { event = { Down = { streak = 1, button = "Middle" } }, mods = "NONE",
      action = act.PasteFrom("PrimarySelection") },

    -- Clic droit : étend la sélection
    { event = { Down = { streak = 1, button = "Right" } }, mods = "NONE",
      action = act.ExtendSelectionToMouseCursor("Cell") },

    -- ════════════════════════════════════════════════════════════════
    -- CMD+clic (SUPER) : sélectionne la ligne logique entière (inclut
    -- les lignes soft-wrappées) puis ouvre le chemin dans nvim.
    -- Plus fiable que CTRL+clic pour les chemins qui passent à la ligne.
    -- ════════════════════════════════════════════════════════════════
    { event = { Down = { streak = 1, button = "Left" } }, mods = "SUPER",
      action = act.SelectTextAtMouseCursor("Line") },
    { event = { Up = { streak = 1, button = "Left" } }, mods = "SUPER",
      action = wezterm.action_callback(function(window, pane)
        local sel = window:get_selection_text_for_pane(pane)
        if not sel or sel == "" then return end
        local flat = sel:gsub("\r?\n%s*", ""):gsub("^%s+", ""):gsub("%s+$", "")
        local file_path = flat:match("(/[%w%.%-%_%@~%%/]+)")
        if not file_path then return end
        window:perform_action(
          wezterm.action.SpawnCommandInNewTab({ args = { "nvim", file_path } }),
          pane
        )
      end),
    },

    -- ════════════════════════════════════════════════════════════════
    -- Triple-clic (Up) : si la ligne contient un chemin absolu complet,
    -- l'ouvre dans nvim. Sinon : comportement normal (sélection conservée).
    --
    -- Limitation : ne fonctionne que si le chemin tient sur une ligne.
    -- Pour les chemins wrappés par l'agent → SHIFT+clic pour sélectionner
    -- les 2 lignes, puis LEADER+o.
    -- ════════════════════════════════════════════════════════════════
    { event = { Up = { streak = 3, button = "Left" } }, mods = "NONE",
      action = wezterm.action_callback(function(window, pane)
        local sel = window:get_selection_text_for_pane(pane)
        if not sel or sel == "" then return end

        -- Nettoie les éventuels sauts de ligne résiduels
        local flat = sel:gsub("\r?\n%s*", ""):gsub("^%s+", ""):gsub("%s+$", "")

        -- Extrait le chemin absolu
        local file_path = flat:match("(/[%w%.%-%_%@~%%/]+)")
        if not file_path then
          -- Pas de chemin : conserve juste la sélection (comportement par défaut)
          window:perform_action(act.CompleteSelection("PrimarySelection"), pane)
          return
        end

        window:perform_action(
          act.SpawnCommandInNewTab({ args = { "nvim", file_path } }),
          pane
        )
      end),
    },
  }
end

return M
