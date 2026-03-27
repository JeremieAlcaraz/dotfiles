-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/keys/resurrect.lua
-- Raccourcis clavier pour resurrect.wezterm
-- LEADER+s = save workspace
-- LEADER+r = restore (fuzzy finder)
-- LEADER+d = delete (fuzzy finder)
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local resurrect = require("plugins.resurrect").resurrect

local M = {}

function M.get_keys()
	return {
		-- LEADER+s : sauvegarder le workspace courant (prompt pour le nom)
		{
			key = "s",
			mods = "LEADER",
			action = wezterm.action.PromptInputLine({
				description = "Nom de la sauvegarde (vide = nom du workspace)",
				action = wezterm.action_callback(function(win, pane, line)
					local state = resurrect.workspace_state.get_workspace_state()
					local name = (line ~= nil and line ~= "") and line or nil
					resurrect.state_manager.save_state(state, name)
					local display = name or state.workspace
					win:toast_notification("resurrect", "Workspace sauvegardé : " .. display, nil, 4000)
				end),
			}),
		},
		-- LEADER+r : restaurer un état (fuzzy finder)
		{
			key = "r",
			mods = "LEADER",
			action = wezterm.action_callback(function(win, pane)
				resurrect.fuzzy_loader.fuzzy_load(win, pane, function(id, label, save_state_dir)
					-- id = "workspace/default.json" → type="workspace", name="default"
					local type, name = id:match("^([^/]+)/(.+)%.")
					if not type or not name then return end
					local state = resurrect.state_manager.load_state(name, type)
					if type == "workspace" then
						resurrect.workspace_state.restore_workspace(state, {
							window = win:mux_window(),
							close_open_tabs = true,
							relative = true,
							restore_text = true,
							on_pane_restore = resurrect.tab_state.default_on_pane_restore,
						})
					elseif type == "window" then
						resurrect.window_state.restore_window(
							win:mux_window(),
							state,
							{ restore_text = true, on_pane_restore = resurrect.tab_state.default_on_pane_restore }
						)
					elseif type == "tab" then
						resurrect.tab_state.restore_tab(
							win:mux_window():active_tab(),
							state,
							{ restore_text = true, on_pane_restore = resurrect.tab_state.default_on_pane_restore }
						)
					end
				end)
			end),
		},
		-- LEADER+d : supprimer un état (fuzzy finder)
		{
			key = "d",
			mods = "LEADER",
			action = wezterm.action_callback(function(win, pane)
				resurrect.fuzzy_loader.fuzzy_load(win, pane, function(id, label)
					resurrect.state_manager.delete_state(id)
				end)
			end),
		},
	}
end

return M
