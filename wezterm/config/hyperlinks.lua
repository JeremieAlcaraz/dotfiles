-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/hyperlinks.lua
-- Rend les chemins de fichiers cliquables → ouvre dans un onglet neovim
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local M = {}

-- WezTerm applique les hyperlink_rules PAR LIGNE VISUELLE (physique).
-- Quand un chemin dépasse la largeur du terminal, la regex s'arrête à $
-- (fin de ligne) et capture un chemin tronqué, ex: "/foo/Search/S".
--
-- resolve_path() tente de reconstruire le chemin complet :
--   1. Le chemin existe tel quel → l'utiliser directement
--   2. Sinon : chercher dans le répertoire parent un fichier/dossier
--      dont le nom commence par le préfixe tronqué
local function resolve_path(path)
	-- Vérification d'existence directe
	local ok, _, _ = wezterm.run_child_process({ "/bin/test", "-e", path })
	if ok then return path end

	-- Chemin tronqué : extraire répertoire parent + préfixe du dernier composant
	local parent = path:match("^(.*)/[^/]+$")
	local prefix = path:match("^.*/([^/]+)$")
	if not parent or not prefix or prefix == "" then return path end

	-- Vérifier que le répertoire parent existe
	local parent_ok, _, _ = wezterm.run_child_process({ "/bin/test", "-d", parent })
	if not parent_ok then return path end

	-- Lister le répertoire et trouver le premier fichier commençant par le préfixe
	local list_ok, stdout, _ = wezterm.run_child_process({ "/bin/ls", "-1p", parent })
	if not list_ok or not stdout then return path end

	for filename in stdout:gmatch("[^\n]+") do
		-- Ignorer les entrées qui sont juste "/" (sous-dossiers dans ls -p)
		local name = filename:gsub("/$", "")
		if #name > #prefix and name:sub(1, #prefix) == prefix then
			return parent .. "/" .. name
		end
	end

	return path
end

-- Handler global : intercepte les URIs nvim:// au clic
wezterm.on("open-uri", function(window, pane, uri)
	local file_path = uri:match("^nvim://(.+)$")
	if not file_path then
		return -- laisser le comportement par défaut (ouvre le navigateur)
	end

	-- Décodage URL (%20, %0A, etc.)
	file_path = file_path:gsub("%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end)

	-- Supprime les sauts de ligne résiduels (cas hard-newline agents)
	file_path = file_path:gsub("\r?\n%s*", "")

	-- Extrait le numéro de ligne optionnel : /path/file.lua:42 ou :42:5
	local path, line = file_path:match("^(.+):(%d+):?%d*$")
	if not (path and path:match("^/")) then
		path = file_path
		line = nil
	end

	-- Tente de résoudre les chemins tronqués par le soft-wrap terminal
	path = resolve_path(path)

	local args
	if line then
		args = { "nvim", "+" .. line, path }
	else
		args = { "nvim", path }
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
	-- Note: appliqué par ligne visuelle → resolve_path() gère la troncature
	table.insert(rules, {
		regex = [[((?:/[\w.\-_@~%]+)+(?::\d+(?::\d+)?)?)(?=[\s()\[\]{}"'`<>]|$)]],
		format = "nvim://$1",
	})

	config.hyperlink_rules = rules
end

return M
