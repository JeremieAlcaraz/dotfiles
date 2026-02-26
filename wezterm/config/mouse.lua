-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/mouse.lua
-- Triple-clic sur un chemin absolu → ouvre dans un nouvel onglet neovim
-- WezTerm sélectionne la "logical line" complète (incluant les lignes
-- wrappées), donc fonctionne même si le chemin est coupé sur 2 lignes.
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local M = {}

function M.apply(config)
  config.mouse_bindings = {
    -- Triple-clic (3× Down) : sélectionne la ligne logique entière
    {
      event = { Down = { streak = 3, button = "Left" } },
      mods = "NONE",
      action = wezterm.action.SelectTextAtMouseCursor("Line"),
    },

    -- Triple-clic (3× Up) : si la sélection contient un chemin absolu,
    -- l'ouvre dans nvim ; sinon conserve juste la sélection
    {
      event = { Up = { streak = 3, button = "Left" } },
      mods = "NONE",
      action = wezterm.action_callback(function(window, pane)
        local sel = window:get_selection_text_for_pane(pane)
        if not sel or sel == "" then return end

        -- Supprime sauts de ligne + indentation (chemins wrappés)
        local flat = sel:gsub("\r?\n%s*", ""):gsub("^%s+", ""):gsub("%s+$", "")

        -- Extrait le premier chemin absolu trouvé dans la sélection
        local file_path = flat:match("(/[%w%.%-%_%@~%%/]+)")
        if not file_path then return end

        window:perform_action(
          wezterm.action.SpawnCommandInNewTab({ args = { "nvim", file_path } }),
          pane
        )
      end),
    },
  }
end

return M
