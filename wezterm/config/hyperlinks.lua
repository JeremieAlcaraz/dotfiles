-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/hyperlinks.lua
-- Rend les chemins de fichiers cliquables → ouvre dans un onglet neovim
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local M = {}

-- Handler global : intercepte les URIs nvim:// au clic
wezterm.on("open-uri", function(window, pane, uri)
	local file_path = uri:match("^nvim://(.+)$")
	if not file_path then
		return -- laisser le comportement par défaut (ouvre le navigateur)
	end

	-- Décodage URL (%20, %3A, etc.)
	file_path = file_path:gsub("%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end)

	-- Supprime les sauts de ligne + espaces d'indentation causés par le wrapping terminal
	-- Ex: "/Users/foo/2026-\n   02-bar/file.md" → "/Users/foo/2026-02-bar/file.md"
	file_path = file_path:gsub("\r?\n%s*", "")

	-- Extrait le numéro de ligne optionnel : /path/file.lua:42 ou :42:5
	local path, line = file_path:match("^(.+):(%d+):?%d*$")

	local args
	if path and line then
		-- Vérifier que `path` ressemble bien à un chemin (sinon c'est un faux positif)
		if path:match("^/") then
			args = { "nvim", "+" .. line, path }
		else
			args = { "nvim", file_path }
		end
	else
		args = { "nvim", file_path }
	end

	window:perform_action(
		wezterm.action.SpawnCommandInNewTab({ args = args }),
		pane
	)

	return false -- empêche l'ouverture dans le navigateur
end)

function M.apply(config)
	local rules = wezterm.default_hyperlink_rules()

	-- Détecte les chemins absolus Unix/macOS, avec numéro de ligne optionnel.
	-- Ex: /Users/foo/bar.lua  /home/foo/baz.md:42  /tmp/file.py:10:3
	table.insert(rules, {
		regex = [[((?:/[\w.\-_@~%]+)+(?::\d+(?::\d+)?)?)(?=[\s()\[\]{}"'`<>]|$)]],
		format = "nvim://$1",
	})

	config.hyperlink_rules = rules
end

return M
