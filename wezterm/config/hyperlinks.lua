-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/hyperlinks.lua
-- Rend les chemins de fichiers cliquables → ouvre dans un onglet neovim
-- ══════════════════════════════════════════════════════════════════════
--
-- Note: WezTerm applique hyperlink_rules par ligne visuelle (physique).
-- Pour les chemins qui wrappent, utiliser LEADER+o (sélection manuelle)
-- ou LEADER+p (QuickSelect sur toutes les paths de l'écran).
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local M = {}

wezterm.on("open-uri", function(window, pane, uri)
	local file_path = uri:match("^nvim://(.+)$")
	if not file_path then return end

	file_path = file_path:gsub("%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end)
	file_path = file_path:gsub("\r?\n%s*", "")

	local path, line = file_path:match("^(.+):(%d+):?%d*$")
	if not (path and path:match("^/")) then
		path = file_path
		line = nil
	end

	local args = line and { "nvim", "+" .. line, path } or { "nvim", path }
	window:perform_action(wezterm.action.SpawnCommandInNewTab({ args = args }), pane)
	return false
end)

function M.apply(config)
	local rules = wezterm.default_hyperlink_rules()
	table.insert(rules, {
		regex = [[((?:/[\w.\-_@~%]+)+(?::\d+(?::\d+)?)?)(?=[\s()\[\]{}"'`<>]|$)]],
		format = "nvim://$1",
	})
	config.hyperlink_rules = rules
end

return M
