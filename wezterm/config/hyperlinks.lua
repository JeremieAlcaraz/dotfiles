-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/hyperlinks.lua
-- Rend les chemins de fichiers cliquables → ouvre dans un onglet neovim
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local helpers = require("utils.helpers")
local M = {}

wezterm.on("open-uri", function(window, pane, uri)
	local file_path = uri:match("^nvim://(.+)$")
	if not file_path then return end

	-- Décodage URL (%20, %0A, etc.)
	file_path = file_path:gsub("%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end)

	-- Supprime les sauts de ligne résiduels (hard-newline agents)
	file_path = file_path:gsub("\r?\n%s*", "")

	-- Extrait le numéro de ligne optionnel : /path/file.lua:42
	local path, line = file_path:match("^(.+):(%d+):?%d*$")
	if not (path and path:match("^/")) then
		path = file_path
		line = nil
	end

	-- Résout les chemins tronqués par le soft-wrap
	path = helpers.resolve_path(path)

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
