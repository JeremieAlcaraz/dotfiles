-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/utils/helpers.lua - Fonctions utilitaires
-- ══════════════════════════════════════════════════════════════════════

local constants = require('utils.constants')

local M = {}

-- ═══════════════════════════════════════════════════════════════════
-- Helpers pour les chemins
-- ═══════════════════════════════════════════════════════════════════

--- Remplace le chemin home par ~
--- @param path string Le chemin à raccourcir
--- @return string Le chemin raccourci
function M.shorten_path(path)
  if not path then return "" end
  return path:gsub("^" .. constants.PATHS.HOME, "~")
end

--- Raccourcit un chemin en gardant seulement les 2-3 derniers niveaux
--- @param path string Le chemin à raccourcir
--- @return string Le chemin raccourci avec ...
function M.truncate_path(path)
  if not path then return "" end
  
  local shortened = M.shorten_path(path)
  local parts = {}
  for part in shortened:gmatch("[^/]+") do
    table.insert(parts, part)
  end
  
  if #parts > 4 then
    local basename = parts[#parts]
    local parent = parts[#parts - 1]
    local grandparent = parts[#parts - 2]
    return ".../" .. grandparent .. "/" .. parent .. "/" .. basename
  end
  
  return shortened
end

--- Vérifie si un fichier existe
--- @param filepath string Le chemin du fichier
--- @return boolean true si le fichier existe
function M.file_exists(filepath)
  if not filepath then return false end
  local file = io.open(filepath, "r")
  if file then
    file:close()
    return true
  end
  return false
end

-- ═══════════════════════════════════════════════════════════════════
-- Résolution de chemins tronqués (soft-wrap terminal)
-- ═══════════════════════════════════════════════════════════════════

local wezterm_ok, wezterm = pcall(require, "wezterm")

local function fs_run(args)
	if not wezterm_ok then return false, "", "" end
	local ok, stdout, stderr = wezterm.run_child_process(args)
	return ok, stdout or "", stderr or ""
end

local function fs_is_file(p)
	local ok, _, _ = fs_run({ "/bin/test", "-f", p })
	return ok
end

local function fs_is_dir(p)
	local ok, _, _ = fs_run({ "/bin/test", "-d", p })
	return ok
end

local function fs_list(dir)
	local ok, stdout, _ = fs_run({ "/bin/ls", "-1p", dir })
	if not ok then return {} end
	local entries = {}
	for entry in stdout:gmatch("[^\n]+") do
		table.insert(entries, {
			name = entry:gsub("/$", ""),
			is_dir = entry:sub(-1) == "/",
		})
	end
	return entries
end

--- Tente de reconstruire un chemin tronqué par le soft-wrap terminal.
--- WezTerm applique les hyperlink_rules par ligne visuelle : la regex
--- s'arrête à la limite de colonne (ex: ".../WorkPal/S" au lieu de
--- ".../WorkPal/Search/RecipeSearchDocument.swift").
---
--- Étapes :
---   1. Chemin est un fichier → ok
---   2. Chemin n'existe pas → cherche dans le parent un nom avec ce préfixe
---   3. Résultat est un dossier avec 1 seul fichier → ouvre ce fichier
--- @param path string Chemin potentiellement tronqué
--- @return string Chemin résolu (ou original si échec)
function M.resolve_path(path)
	if fs_is_file(path) then return path end

	local resolved = path

	-- Étape 2 : expansion du composant tronqué
	if not fs_is_dir(path) then
		local parent = path:match("^(.*)/[^/]+$")
		local prefix = path:match("^.*/([^/]+)$")

		if parent and prefix and prefix ~= "" and fs_is_dir(parent) then
			for _, entry in ipairs(fs_list(parent)) do
				if #entry.name > #prefix and entry.name:sub(1, #prefix) == prefix then
					resolved = parent .. "/" .. entry.name
					break
				end
			end
		end
	end

	-- Étape 3 : si c'est un dossier avec un seul fichier, l'utiliser
	if fs_is_dir(resolved) then
		local files = {}
		for _, entry in ipairs(fs_list(resolved)) do
			if not entry.is_dir then
				table.insert(files, resolved .. "/" .. entry.name)
			end
		end
		if #files == 1 then return files[1] end
	end

	return resolved
end

-- ═══════════════════════════════════════════════════════════════════
-- Helpers pour les extensions de fichiers
-- ═══════════════════════════════════════════════════════════════════

--- Génère un pattern find pour les extensions données
--- @param extensions table Liste des extensions
--- @return string Pattern pour la commande find
function M.build_find_pattern(extensions)
  local patterns = {}
  for _, ext in ipairs(extensions) do
    table.insert(patterns, "-name '*." .. ext .. "'")
  end
  return "\\( " .. table.concat(patterns, " -o ") .. " \\)"
end

--- Génère un pattern grep pour les extensions données
--- @param extensions table Liste des extensions
--- @return string Pattern pour grep
function M.build_grep_pattern(extensions)
  local patterns = {}
  for _, ext in ipairs(extensions) do
    table.insert(patterns, "\\." .. ext .. "$")
  end
  return "\\(" .. table.concat(patterns, "\\|") .. "\\)"
end

-- ═══════════════════════════════════════════════════════════════════
-- Helpers pour les tableaux
-- ═══════════════════════════════════════════════════════════════════

--- Étend un tableau avec les éléments d'un autre
--- @param target table Le tableau cible
--- @param source table Le tableau source
function M.table_extend(target, source)
  for _, item in ipairs(source) do
    table.insert(target, item)
  end
end

--- Filtre un tableau avec une fonction de prédicat
--- @param tbl table Le tableau à filtrer
--- @param predicate function La fonction de test
--- @return table Le tableau filtré
function M.table_filter(tbl, predicate)
  local result = {}
  for _, item in ipairs(tbl) do
    if predicate(item) then
      table.insert(result, item)
    end
  end
  return result
end

-- ═══════════════════════════════════════════════════════════════════
-- Helpers pour les commandes shell
-- ═══════════════════════════════════════════════════════════════════

--- Échappe une chaîne pour une utilisation sécurisée dans le shell
--- @param str string La chaîne à échapper
--- @return string La chaîne échappée
function M.shell_escape(str)
  if not str then return "''" end
  return "'" .. str:gsub("'", "'\\''") .. "'"
end

--- Formate un message avec des paramètres
--- @param template string Le template avec %s
--- @param ... any Les paramètres à injecter
--- @return string Le message formaté
function M.format_message(template, ...)
  return string.format(template, ...)
end

return M