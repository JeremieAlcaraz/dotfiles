-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/hyperlinks.lua
-- Rend les chemins de fichiers cliquables → ouvre dans un onglet neovim
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local M = {}

-- Helpers filesystem (synchrones via wezterm.run_child_process)
local function fs_exists(p)
	local ok, _, _ = wezterm.run_child_process({ "/bin/test", "-e", p })
	return ok
end

local function fs_is_file(p)
	local ok, _, _ = wezterm.run_child_process({ "/bin/test", "-f", p })
	return ok
end

local function fs_list(dir)
	local ok, stdout, _ = wezterm.run_child_process({ "/bin/ls", "-1p", dir })
	if not ok or not stdout then return {} end
	local entries = {}
	for entry in stdout:gmatch("[^\n]+") do
		table.insert(entries, {
			name = entry:gsub("/$", ""),
			is_dir = entry:sub(-1) == "/",
		})
	end
	return entries
end

-- Tente de reconstruire un chemin potentiellement tronqué par le soft-wrap.
-- WezTerm applique hyperlink_rules par ligne visuelle : la regex s'arrête
-- à la limite de colonne, capturant un chemin partiel (ex: ".../WorkPal/S").
--
-- Logique :
--   1. Le chemin est un fichier qui existe → l'utiliser
--   2. Le chemin n'existe pas → chercher dans le parent un nom commençant
--      par le préfixe (ex: "S" → "Search/")
--   3. Si le résultat est un dossier avec UN seul fichier → ouvrir ce fichier
--   4. Sinon → utiliser le dossier (nvim affichera l'explorateur)
local function resolve_path(path)
	-- Cas 1 : existe tel quel comme fichier
	if fs_is_file(path) then return path end

	local resolved = path

	-- Cas 2 : n'existe pas → expansion du dernier composant tronqué
	if not fs_exists(path) then
		local parent = path:match("^(.*)/[^/]+$")
		local prefix = path:match("^.*/([^/]+)$")

		if parent and prefix and prefix ~= "" then
			for _, entry in ipairs(fs_list(parent)) do
				if #entry.name > #prefix and entry.name:sub(1, #prefix) == prefix then
					resolved = parent .. "/" .. entry.name
					break
				end
			end
		end
	end

	-- Cas 3 : résultat est un dossier → chercher le seul fichier dedans
	if fs_exists(resolved) and not fs_is_file(resolved) then
		local files = {}
		for _, entry in ipairs(fs_list(resolved)) do
			if not entry.is_dir then
				table.insert(files, resolved .. "/" .. entry.name)
			end
		end
		if #files == 1 then
			return files[1]
		end
	end

	return resolved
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

	-- Résolution du chemin tronqué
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
	-- Note: appliqué par ligne visuelle → resolve_path() gère la troncature
	table.insert(rules, {
		regex = [[((?:/[\w.\-_@~%]+)+(?::\d+(?::\d+)?)?)(?=[\s()\[\]{}"'`<>]|$)]],
		format = "nvim://$1",
	})

	config.hyperlink_rules = rules
end

return M
