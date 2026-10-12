-- Hammerspoon config (XDG-aware)

-- Patch window_filter.lua bug: global.active:deactivated() crashes when
-- global.active is not a proper App object (broken in Hammerspoon 1.1.1+).
-- Applied at startup so it survives Hammerspoon auto-updates.
local function patchWindowFilter()
	local path = hs.processInfo.resourcePath .. "/extensions/hs/window_filter.lua"
	local f = io.open(path, "r")
	if not f then return end
	local content = f:read("*a")
	f:close()
	local buggy   = 'if global.active then global.active:deactivated() end'
	local patched = 'if global.active and type(global.active.deactivated)=="function" then global.active:deactivated() end'
	if content:find(buggy, 1, true) then
		content = content:gsub(buggy:gsub('[%(%)%.%%%+%-%*%?%[%^%$]','%%%1'), patched, 1)
		local out = io.open(path, "w")
		if out then
			out:write(content)
			out:close()
			hs.notify.new({ title = "Hammerspoon", informativeText = "window_filter patch appliqué - reload requis" }):send()
			hs.reload()
		end
	end
end
patchWindowFilter()

hs.loadSpoon("SpoonInstall")
require("hs.ipc")
local Install = spoon.SpoonInstall

-- VimMode.spoon -- désactivé temporairement
--[[
local okVimMode, VimMode = pcall(hs.loadSpoon, "VimMode")
if not okVimMode or not VimMode then
	hs.alert.show("VimMode: échec du chargement")
else
	local vim = VimMode:new()
	_G.vim = vim -- debug console
	vim
		:disableForApp("Code")
		:disableForApp("zoom.us")
		:disableForApp("iTerm")
		:disableForApp("iTerm2")
		:disableForApp("Terminal")
	vim:shouldDimScreenInNormalMode(false)
	vim:shouldShowAlertInNormalMode(true)
	vim:setAlertFont("Courier New")
	vim:enterWithSequence("jk")
	vim:bindHotKeys({ enter = { { "ctrl" }, ";" } })
end
]]

-- 1) déclare le repo local
Install.repos["local"] = {
	desc = "Mes Spoons perso",
	url = hs.configdir .. "/Spoons",
}

-- FSEvents watcher (no polling): reload only for Lua config changes.
-- ReloadConfiguration's unfiltered recursive watcher reloaded every ~2 seconds
-- on unrelated directory events, accumulating native memory.
local reloadTimer
_G.configReloadWatcher = hs.pathwatcher.new(hs.configdir, function(paths, flags)
	for i, path in ipairs(paths) do
		local change = flags[i]
		if change and not change.itemIsDir and
			(path:match("/init%.lua$") or path:match("/Spoons/[^/]+%.spoon/[^/]+%.lua$")) then
			if reloadTimer then reloadTimer:stop() end
			reloadTimer = hs.timer.doAfter(0.5, hs.reload)
			return
		end
	end
end):start()

-- 3) FinderPath (⌃⇧F → copie le chemin du Finder)
Install:andUse("FinderPath", {
	repo = "local", -- <- important !
	hotkeys = { copyPath = { { "ctrl", "shift" }, "F" } },
	start = true,
})

-- 4) FinderWeztermNvim (⌃⇧O → ouvre la sélection Finder dans nvim/wezterm)
Install:andUse("FinderWeztermNvim", {
	repo = "local",
	hotkeys = { openSelection = { { "ctrl", "shift" }, "O" } },
	start = true,
})

-- TextConverter  (Hyper+K)
Install:andUse("TextConverter", {
	repo = "local", -- <- important !
	hotkeys = { convert = { { "ctrl", "shift", "alt", "cmd" }, "K" } },
	start = true,
})

-- Fallback bas niveau pour Hyper+K: évite les conflits de global shortcuts
-- Raycast/Karabiner/autres apps qui peuvent réserver la combinaison avant hs.hotkey.
_G.textConverterHyperKEventtap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function(event)
	local flags = event:getFlags()
	local keyCode = event:getKeyCode()
	local isHyper = flags.cmd and flags.alt and flags.ctrl and flags.shift
	if isHyper and keyCode == hs.keycodes.map.k and spoon.TextConverter then
		spoon.TextConverter:convertMultilineToSingleline()
		return true
	end
	return false
end):start()

-- jcode launcher (⌘⇧J)
hs.hotkey.bind({ "cmd", "shift" }, "J", function()
	local function shell_quote(s)
		return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
	end

	local function trim(s)
		if not s then return nil end
		s = s:gsub("^%s+", ""):gsub("%s+$", "")
		if s == "" then return nil end
		return s
	end

	local function path_exists(p)
		return p and hs.fs.attributes(p) ~= nil
	end

	local function resolve_target_dir()
		-- 1) Finder selection (folder preferred, file -> parent dir)
		local finder = hs.application.get("Finder")
		if finder then
			local script = [[
				tell application "Finder"
					if (count of selection) > 0 then
						set sel to item 1 of selection
						if class of sel is folder then
							return POSIX path of (sel as alias)
						else
							return POSIX path of (container of sel as alias)
						end if
					end if
				end tell
				return ""
			]]
			local ok, out = hs.osascript.applescript(script)
			local finderPath = trim(ok and out or nil)
			if path_exists(finderPath) then
				return finderPath
			end
		end

		-- 2) Clipboard path
		local clip = trim(hs.pasteboard.getContents())
		if clip and path_exists(clip) then
			local attr = hs.fs.attributes(clip)
			if attr and attr.mode == "directory" then
				return clip
			end
			local parent = hs.fs.pathToAbsolute(hs.fs.pathToAbsolute(clip):match("^(.*)/[^/]+$") or "")
			if path_exists(parent) then
				return parent
			end
		end

		return nil
	end

	local target_dir = resolve_target_dir()
	local cmd
	if target_dir then
		cmd = "JCODE_TARGET_DIR=" .. shell_quote(target_dir) .. " ~/.jcode/hotkey/launch_jcode.sh"
	else
		cmd = "~/.jcode/hotkey/launch_jcode.sh"
	end
	hs.task.new("/bin/zsh", nil, { "-lic", cmd }):start()
end)

local function readWmProfile()
	local envProfile = os.getenv("WM_PROFILE")
	if envProfile == "aerospace" or envProfile == "paperwm" then
		return envProfile
	end

	local home = os.getenv("HOME")
	if not home then
		return "aerospace"
	end

	local xdgState = os.getenv("XDG_STATE_HOME")
	if not xdgState or xdgState == "" then
		xdgState = home .. "/.local/state"
	end

	local profilePath = xdgState .. "/wm-switcher/active-profile"
	local file = io.open(profilePath, "r")
	if not file then
		return "aerospace"
	end

	local profile = file:read("*l")
	file:close()

	if profile == "aerospace" or profile == "paperwm" then
		return profile
	end

	return "aerospace"
end

local WM_PROFILE = readWmProfile()
hs.notify.new({ title = "WM Profile", informativeText = "Profil actif: " .. WM_PROFILE }):send()

-- Temporary PaperWM guard (gated by WM profile for now).
local PAPERWM_TEST_ENABLED = WM_PROFILE == "paperwm"

if PAPERWM_TEST_ENABLED then
	local ok, loadErr = pcall(hs.loadSpoon, "PaperWM")
	if ok and spoon.PaperWM then
		if type(spoon.PaperWM.bindHotkeys) == "function" and spoon.PaperWM.default_hotkeys then
			local hotkeys = {}
			for action, spec in pairs(spoon.PaperWM.default_hotkeys) do
				hotkeys[action] = spec
			end
			-- Direct focus shortcuts for testing: alt + 1..9
			hotkeys.focus_window_1 = { { "alt" }, "1" }
			hotkeys.focus_window_2 = { { "alt" }, "2" }
			hotkeys.focus_window_3 = { { "alt" }, "3" }
			hotkeys.focus_window_4 = { { "alt" }, "4" }
			hotkeys.focus_window_5 = { { "alt" }, "5" }
			hotkeys.focus_window_6 = { { "alt" }, "6" }
			hotkeys.focus_window_7 = { { "alt" }, "7" }
			hotkeys.focus_window_8 = { { "alt" }, "8" }
			hotkeys.focus_window_9 = { { "alt" }, "9" }
			spoon.PaperWM:bindHotkeys(hotkeys)
		end
		if type(spoon.PaperWM.start) == "function" then
			spoon.PaperWM:start()
		end
		hs.notify.new({ title = "PaperWM", informativeText = "Mode test activé" }):send()
	else
		hs.notify.new({
			title = "PaperWM",
			informativeText = "Spoon introuvable (" .. tostring(loadErr) .. ")",
		}):send()
	end
end

local function resolveWmStateDir()
	local home = os.getenv("HOME")
	if not home then
		return nil
	end
	local xdgState = os.getenv("XDG_STATE_HOME")
	if not xdgState or xdgState == "" then
		xdgState = home .. "/.local/state"
	end
	return xdgState .. "/wm-switcher"
end

local function writeFileAtomic(path, content)
	local tmpPath = path .. ".tmp"
	local file = io.open(tmpPath, "w")
	if not file then
		return false
	end
	file:write(content)
	file:close()
	os.rename(tmpPath, path)
	return true
end

local function listAllSpaceIds()
	local ok, allSpaces = pcall(hs.spaces.allSpaces)
	if not ok or type(allSpaces) ~= "table" then
		return {}
	end
	local seen = {}
	local ids = {}
	for _, perScreen in pairs(allSpaces) do
		if type(perScreen) == "table" then
			for _, sid in ipairs(perScreen) do
				local s = tostring(sid)
				if not seen[s] then
					seen[s] = true
					table.insert(ids, s)
				end
			end
		end
	end
	table.sort(ids, function(a, b)
		return tonumber(a) < tonumber(b)
	end)
	return ids
end

local function getFocusedDisplayName()
	local focusedWindow = hs.window.focusedWindow()
	if focusedWindow and focusedWindow:screen() then
		return focusedWindow:screen():name() or "unknown"
	end
	local screen = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
	if screen then
		return screen:name() or "unknown"
	end
	return "unknown"
end

local function inferLayoutFromFrames(frames)
	if #frames <= 1 then
		return nil
	end
	local minCx, maxCx = nil, nil
	local minCy, maxCy = nil, nil
	for _, frame in ipairs(frames) do
		local cx = frame.x + (frame.w / 2)
		local cy = frame.y + (frame.h / 2)
		if minCx == nil or cx < minCx then
			minCx = cx
		end
		if maxCx == nil or cx > maxCx then
			maxCx = cx
		end
		if minCy == nil or cy < minCy then
			minCy = cy
		end
		if maxCy == nil or cy > maxCy then
			maxCy = cy
		end
	end
	local spanX = (maxCx or 0) - (minCx or 0)
	local spanY = (maxCy or 0) - (minCy or 0)
	if spanX >= spanY then
		return "vertical"
	end
	return "horizontal"
end

local function readPaperwmColumns()
	local out = {
		active_column = nil,
		columns_count = 0,
		ordered_columns = {},
		windows_by_column = {},
		window_ids_by_column = {},
		column_layout_by_id = {},
		focused_window_index_by_column = {},
		dominant_index_by_column = {},
		dominant_ratio_by_column = {},
		screen_by_column = {},
		ordered_windows = {},
	}
	if not (spoon and spoon.PaperWM and spoon.PaperWM.state and spoon.PaperWM.state.get) then
		return out
	end

	local okState, state = pcall(function()
		return spoon.PaperWM.state:get()
	end)
	if not okState or type(state) ~= "table" then
		return out
	end

	local focusedWindow = hs.window.focusedWindow()
	local focusedId = focusedWindow and focusedWindow:id() or nil
	local indexTable = state.index_table or {}
	if focusedId and indexTable[focusedId] and indexTable[focusedId].col then
		out.active_column = tonumber(indexTable[focusedId].col)
	end

	local activeSpaceIndex = 1
	if focusedId and indexTable[focusedId] and indexTable[focusedId].space then
		activeSpaceIndex = tonumber(indexTable[focusedId].space) or 1
	end

	local windowList = state.window_list or {}
	local columnsForSpace = windowList[activeSpaceIndex] or {}
	for colIndex, columnRows in ipairs(columnsForSpace) do
		local colKey = tostring(colIndex)
		table.insert(out.ordered_columns, colIndex)
		local apps = {}
		local frames = {}
		local focusedIndex = nil
		local dominantIndex = nil
		local dominantArea = 0
		local totalArea = 0

		local winIds = {}
		local colScreen = nil

		if type(columnRows) == "table" then
				for rowIndex, row in ipairs(columnRows) do
					local win = nil
					if type(row) == "userdata" then
						win = row
					elseif type(row) == "table" then
						if type(row[1]) == "userdata" then
							win = row[1]
						elseif type(row.window) == "userdata" then
							win = row.window
						end
					end
				if win ~= nil then
					local app = win:application()
					local appName = app and app:name() or win:title() or "unknown"
					table.insert(apps, appName)

					local winId = win:id()
					if winId then
						table.insert(winIds, winId)
					end

					local winScreen = win:screen()
					if winScreen and colScreen == nil then
						local okName, name = pcall(function() return winScreen:name() end)
						if okName and name then
							colScreen = name
						end
					end

					local frame = win:frame()
					if frame ~= nil then
						table.insert(frames, frame)
						local area = (tonumber(frame.w) or 0) * (tonumber(frame.h) or 0)
						totalArea = totalArea + area
						if area > dominantArea then
							dominantArea = area
							dominantIndex = #apps
						end
					end

					if focusedId and win:id() == focusedId then
						focusedIndex = #apps
					elseif focusedIndex == nil and tonumber(rowIndex) == tonumber(indexTable[win:id()] and indexTable[win:id()].row) then
						focusedIndex = #apps
					end

					table.insert(out.ordered_windows, {
						id = winId,
						["app-name"] = appName,
						column = colIndex,
						screen = colScreen or "",
						focused = (focusedId ~= nil and winId == focusedId),
					})
				end
			end
		end

		out.windows_by_column[colKey] = apps
		out.window_ids_by_column[colKey] = winIds
		if colScreen then
			out.screen_by_column[colKey] = colScreen
		end
		out.column_layout_by_id[colKey] = inferLayoutFromFrames(frames)
		out.focused_window_index_by_column[colKey] = focusedIndex or 1
		out.dominant_index_by_column[colKey] = dominantIndex or 1
		if totalArea > 0 then
			out.dominant_ratio_by_column[colKey] = math.floor((dominantArea / totalArea) * 1000 + 0.5) / 1000
		else
			out.dominant_ratio_by_column[colKey] = 1.0
		end
	end

	out.columns_count = #out.ordered_columns
	if out.active_column == nil and out.columns_count > 0 then
		out.active_column = 1
	end

	return out
end

local function collectPaperwmSnapshot()
	local activeSpace = nil
	local ok, focused = pcall(hs.spaces.focusedSpace)
	if ok and focused ~= nil then
		activeSpace = tostring(focused)
	end

	local windowsBySpace = {}
	for _, win in ipairs(hs.window.orderedWindows() or {}) do
		local app = win:application()
		local appName = app and app:name() or win:title() or "unknown"
		local okSpaces, windowSpaces = pcall(hs.spaces.windowSpaces, win)
		if okSpaces and type(windowSpaces) == "table" then
			for _, sid in ipairs(windowSpaces) do
				local key = tostring(sid)
				if windowsBySpace[key] == nil then
					windowsBySpace[key] = {}
				end
				table.insert(windowsBySpace[key], appName)
			end
		end
	end

	local columns = readPaperwmColumns()

	return {
		active_space = activeSpace,
		ordered_spaces = listAllSpaceIds(),
		windows_by_space = windowsBySpace,
		active_column = columns.active_column,
		columns_count = columns.columns_count,
		ordered_columns = columns.ordered_columns,
		windows_by_column = columns.windows_by_column,
		window_ids_by_column = columns.window_ids_by_column,
		column_layout_by_id = columns.column_layout_by_id,
		focused_window_index_by_column = columns.focused_window_index_by_column,
		dominant_index_by_column = columns.dominant_index_by_column,
		dominant_ratio_by_column = columns.dominant_ratio_by_column,
		screen_by_column = columns.screen_by_column,
		ordered_windows = columns.ordered_windows,
		focused_window_id = (function()
			for _, w in ipairs(columns.ordered_windows) do
				if w.focused then return w.id end
			end
			return nil
		end)(),
		focused_display = getFocusedDisplayName(),
		timestamp = os.time(),
	}
end

local paperwmSnapshotTimer = nil
local lastFocusedWindowId = nil
local function startPaperwmSnapshotExporter()
	-- Never enumerate windows, Spaces, or PaperWM state outside the PaperWM
	-- profile. A full Hammerspoon restart on profile switches also disposes
	-- watchers created by an earlier PaperWM session.
	if not (PAPERWM_TEST_ENABLED and spoon.PaperWM) then
		return
	end
	local stateDir = resolveWmStateDir()
	if not stateDir then
		return
	end
	os.execute('mkdir -p "' .. stateDir .. '"')
	local snapshotPath = stateDir .. "/paperwm-snapshot.json"

	local function exportNow()
		local snapshot = collectPaperwmSnapshot()
		local payload = hs.json.encode(snapshot) or "{}"
		writeFileAtomic(snapshotPath, payload)
		-- Notify sketchybar when focused window changes
		local newFocusedId = snapshot.focused_window_id
		if newFocusedId ~= lastFocusedWindowId then
			lastFocusedWindowId = newFocusedId
			hs.execute("/opt/homebrew/bin/sketchybar --trigger paperwm_focus_change")
		end
	end

	exportNow()
	paperwmSnapshotTimer = hs.timer.doEvery(1.0, exportNow)
end

startPaperwmSnapshotExporter()

-- Window focus watcher: triggers sketchybar highlight update on focus change
if PAPERWM_TEST_ENABLED and spoon.PaperWM then
	local wf = hs.window.filter.defaultCurrentSpace
	wf:subscribe(hs.window.filter.windowFocused, function(win)
		hs.execute("/opt/homebrew/bin/sketchybar --trigger paperwm_focus_change")
	end)
end

-- Quitter Aerospace (désactive le tiling manager)
hs.hotkey.bind({ "cmd", "alt" }, "Q", function()
	hs.execute("killall AeroSpace")
	hs.notify.new({ title = "AeroSpace", informativeText = "AeroSpace quitté" }):send()
end)

-- Lancer Aerospace (active le tiling manager)
hs.hotkey.bind({ "cmd", "alt" }, "W", function()
	hs.execute("open -a AeroSpace")
	hs.notify.new({ title = "AeroSpace", informativeText = "AeroSpace lancé" }):send()
end)

-- Basculer la fenêtre courante en flottant/tiling (adapte le chemin si besoin)
hs.hotkey.bind({ "cmd", "alt" }, "A", function()
	hs.execute("/opt/homebrew/bin/aerospace layout floating tiling")
	hs.notify.new({ title = "AeroSpace", informativeText = "Tiling/Flottant basculé" }):send()
end)

-- Cycle apparence: auto -> dark -> light -> auto
hs.hotkey.bind({ "cmd", "alt", "shift" }, "D", function()
	local out = hs.execute("$HOME/.local/bin/macos-appearance cycle")
	local mode = (out or ""):gsub("%s+$", "")
	hs.notify.new({ title = "Apparence macOS", informativeText = "Mode " .. (mode ~= "" and mode or "mis à jour") }):send()
end)

---

local function openNewWezTermWindow()
	hs.execute("open -na WezTerm")
end

local function focusPreviousWindow()
	local orderedWindows = hs.window.orderedWindows()
	if #orderedWindows > 1 then
		orderedWindows[2]:focus()
	end
end

local function findWezTermInCurrentSpace()
	local wezTermApp = hs.application.find("WezTerm")
	if not wezTermApp then
		return nil
	end

	local currentSpace = hs.spaces.focusedSpace()
	for _, window in ipairs(wezTermApp:allWindows()) do
		local windowSpaces = hs.spaces.windowSpaces(window)
		if windowSpaces and hs.fnutils.contains(windowSpaces, currentSpace) then
			return window
		end
	end

	return nil
end

local function toggleWezTermInCurrentSpace()
	local wezTermWindow = findWezTermInCurrentSpace()
	if not wezTermWindow then
		openNewWezTermWindow()
		return
	end

	local focusedWindow = hs.window.focusedWindow()
	if focusedWindow and focusedWindow:id() == wezTermWindow:id() then
		focusPreviousWindow()
	else
		wezTermWindow:focus()
	end
end

-- Désactivé : WezTerm désinstallé, configuration conservée.
-- hs.hotkey.bind({ "alt" }, "space", toggleWezTermInCurrentSpace)

---

local KANATA_HUD_HOST = "127.0.0.1"
local KANATA_HUD_PORT = 7070
local KANATA_HUD_WIDTH = 560
local KANATA_HUD_HEIGHT = 532
local KANATA_HUD_MARGIN_X = 28
local KANATA_HUD_MARGIN_Y = 28
local KANATA_HUD_READ_TAG = 1

local kanataHudState = {
	view = nil,
	socket = nil,
	buffer = "",
	visible = false,
	connected = false,
	currentLayer = "base",
	status = "waiting for Kanata TCP",
	events = {
		"HUD ready",
		("Press Cmd+Shift+W to hide or show"),
	},
}

local function kanataHudPushEvent(message)
	table.insert(kanataHudState.events, 1, message)
	while #kanataHudState.events > 4 do
		table.remove(kanataHudState.events)
	end
end

local function kanataHudFrame()
	local screen = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
	local frame = screen:frame()

	return {
		x = frame.x + frame.w - KANATA_HUD_WIDTH - KANATA_HUD_MARGIN_X,
		y = frame.y + KANATA_HUD_MARGIN_Y,
		w = KANATA_HUD_WIDTH,
		h = KANATA_HUD_HEIGHT,
	}
end

local function kanataHudHtml()
	return [[
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <style>
    :root {
      color-scheme: dark;
      --bg: rgba(7, 10, 14, 0.82);
      --panel: rgba(14, 19, 26, 0.86);
      --line: rgba(150, 214, 255, 0.16);
      --ink: #f7fbff;
      --muted: #88a2b6;
      --accent: #91f3db;
      --accent-2: #79a7ff;
      --warn: #ffd98f;
      --shadow: rgba(4, 8, 13, 0.56);
    }

    * {
      box-sizing: border-box;
      -webkit-font-smoothing: antialiased;
    }

    html,
    body {
      width: 100%;
      height: 100%;
      margin: 0;
      background: transparent;
      overflow: hidden;
      user-select: none;
      font-family: "SF Pro Display", "Avenir Next", sans-serif;
    }

    body {
      padding: 12px;
      display: grid;
      place-items: stretch;
    }

    .panel {
      position: relative;
      width: 100%;
      height: 100%;
      border-radius: 28px;
      overflow: hidden;
      background:
        radial-gradient(circle at top left, rgba(121, 167, 255, 0.18), transparent 38%),
        radial-gradient(circle at 78% 24%, rgba(145, 243, 219, 0.18), transparent 34%),
        linear-gradient(145deg, rgba(9, 13, 18, 0.94), rgba(12, 16, 22, 0.82));
      border: 1px solid rgba(255, 255, 255, 0.05);
      box-shadow:
        inset 0 1px 0 rgba(255, 255, 255, 0.06),
        inset 0 -1px 0 rgba(255, 255, 255, 0.02);
      backdrop-filter: blur(28px) saturate(135%);
      -webkit-backdrop-filter: blur(28px) saturate(135%);
    }

    .panel::before {
      content: "";
      position: absolute;
      inset: 0;
      background:
        linear-gradient(90deg, transparent 0, transparent calc(100% - 1px), rgba(255, 255, 255, 0.03) 100%),
        linear-gradient(transparent 0, transparent calc(100% - 1px), rgba(255, 255, 255, 0.03) 100%);
      background-size: 100% 100%, 100% 100%;
      pointer-events: none;
    }

    .content {
      position: relative;
      z-index: 1;
      height: 100%;
      padding: 18px 18px 20px;
      display: grid;
      grid-template-rows: auto auto 1fr;
      gap: 16px;
    }

    .topbar {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }

    .badge {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      min-height: 36px;
      padding: 0 13px;
      border-radius: 999px;
      background: rgba(255, 255, 255, 0.04);
      border: 1px solid rgba(255, 255, 255, 0.06);
      color: var(--muted);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.16em;
      text-transform: uppercase;
    }

    .badge-dot {
      width: 8px;
      height: 8px;
      border-radius: 999px;
      background: var(--warn);
      box-shadow: 0 0 18px rgba(255, 217, 143, 0.6);
      flex: none;
    }

    .badge.online .badge-dot {
      background: var(--accent);
      box-shadow: 0 0 20px rgba(145, 243, 219, 0.7);
    }

    .meta {
      color: var(--muted);
      font-family: "SF Mono", "IBM Plex Mono", monospace;
      font-size: 11px;
      letter-spacing: 0.04em;
      text-align: right;
    }

    .hero {
      display: grid;
      grid-template-columns: 1fr auto;
      gap: 14px;
      align-items: end;
      padding: 14px 14px 12px;
      border-radius: 22px;
      background:
        linear-gradient(135deg, rgba(255, 255, 255, 0.05), rgba(255, 255, 255, 0.02)),
        rgba(255, 255, 255, 0.02);
      border: 1px solid rgba(150, 214, 255, 0.12);
    }

    .eyebrow {
      margin: 0 0 6px;
      color: var(--muted);
      font-size: 8px;
      font-weight: 700;
      letter-spacing: 0.18em;
      text-transform: uppercase;
    }

    .layer {
      margin: 0;
      color: var(--ink);
      font-size: 34px;
      line-height: 0.95;
      font-weight: 680;
      letter-spacing: -0.045em;
      text-transform: lowercase;
      text-wrap: balance;
    }

    .pulse {
      width: 54px;
      height: 54px;
      border-radius: 16px;
      background:
        radial-gradient(circle at 30% 30%, rgba(145, 243, 219, 0.9), rgba(145, 243, 219, 0.12) 38%, transparent 62%),
        linear-gradient(180deg, rgba(121, 167, 255, 0.18), rgba(121, 167, 255, 0.02));
      border: 1px solid rgba(255, 255, 255, 0.04);
      box-shadow:
        inset 0 1px 0 rgba(255, 255, 255, 0.08);
    }

    .feed {
      min-height: 0;
      padding: 14px 16px 16px;
      border-radius: 22px;
      background: rgba(255, 255, 255, 0.035);
      border: 1px solid rgba(255, 255, 255, 0.045);
      display: grid;
      grid-template-rows: auto 1fr;
      gap: 12px;
    }

    .feed-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 16px;
    }

    .feed-title {
      color: var(--ink);
      font-size: 13px;
      font-weight: 600;
      letter-spacing: 0.08em;
      text-transform: uppercase;
    }

    .feed-hint {
      color: var(--muted);
      font-size: 10px;
      letter-spacing: 0.12em;
      text-transform: uppercase;
    }

    .events {
      display: grid;
      gap: 8px;
      align-content: start;
    }

    .event {
      display: grid;
      grid-template-columns: auto 1fr;
      gap: 10px;
      align-items: start;
      padding: 11px 12px;
      border-radius: 14px;
      background: rgba(255, 255, 255, 0.03);
      border: 1px solid rgba(255, 255, 255, 0.04);
      color: #d6e2ec;
      font-family: "SF Mono", "IBM Plex Mono", monospace;
      font-size: 11px;
      line-height: 1.45;
    }

    .event-index {
      color: var(--accent-2);
      opacity: 0.9;
    }

    .empty {
      color: var(--muted);
      font-family: "SF Mono", "IBM Plex Mono", monospace;
      font-size: 12px;
    }
  </style>
</head>
<body>
  <div class="panel">
    <div class="content">
      <div class="topbar">
        <div id="badge" class="badge">
          <span class="badge-dot"></span>
          <span id="badgeLabel">Offline</span>
        </div>
        <div id="status" class="meta">waiting for Kanata TCP</div>
      </div>

      <section class="hero">
        <div>
          <p class="eyebrow">Active Layer</p>
          <h1 id="layer" class="layer">base</h1>
        </div>
        <div class="pulse" aria-hidden="true"></div>
      </section>

      <section class="feed">
        <div class="feed-head">
          <div class="feed-title">Live Feed</div>
          <div class="feed-hint">Cmd+Shift+W</div>
        </div>
        <div id="events" class="events"></div>
      </section>
    </div>
  </div>

  <script>
    const badge = document.getElementById("badge");
    const badgeLabel = document.getElementById("badgeLabel");
    const layer = document.getElementById("layer");
    const status = document.getElementById("status");
    const events = document.getElementById("events");

    function renderEvents(items) {
      if (!items || items.length === 0) {
        events.innerHTML = '<div class="empty">No events yet.</div>';
        return;
      }

      const escapeHtml = (value) =>
        String(value)
          .replaceAll("&", "&amp;")
          .replaceAll("<", "&lt;")
          .replaceAll(">", "&gt;");

      events.innerHTML = items
        .map((item, index) => (
          '<div class="event">' +
            '<div class="event-index">0' + (index + 1) + '</div>' +
            '<div>' + escapeHtml(item) + '</div>' +
          '</div>'
        ))
        .join("");
    }

    window.KanataHUD = {
      update(payload) {
        const online = !!payload.connected;
        badge.classList.toggle("online", online);
        badgeLabel.textContent = online ? "Live" : "Offline";
        layer.textContent = payload.layer || "base";
        status.textContent = payload.status || "waiting for Kanata TCP";
        renderEvents(payload.events || []);
      }
    };
  </script>
</body>
</html>
]]
end

local function kanataHudPayload()
	return {
		connected = kanataHudState.connected,
		layer = kanataHudState.currentLayer,
		status = kanataHudState.status,
		events = kanataHudState.events,
	}
end

local function renderKanataHud()
	if not kanataHudState.view then
		return
	end

	local payload = hs.json.encode(kanataHudPayload())
	if not payload then
		return
	end

	kanataHudState.view:evaluateJavaScript(
		"window.KanataHUD && window.KanataHUD.update(" .. payload .. ");"
	)
end

local function ensureKanataHudView()
	if kanataHudState.view then
		return kanataHudState.view
	end

	kanataHudState.view = hs.webview
		.new(kanataHudFrame())
		:windowTitle("Kanata HUD")
		:windowStyle({ "borderless", "nonactivating" })
		:behaviorAsLabels({
			"canJoinAllSpaces",
			"stationary",
			"ignoresCycle",
			"fullScreenAuxiliary",
		})
		:level(hs.drawing.windowLevels.status)
		:shadow(false)
		:transparent(true)
		:closeOnEscape(false)
		:allowTextEntry(false)
		:html(kanataHudHtml())

	hs.timer.doAfter(0.05, renderKanataHud)
	return kanataHudState.view
end

local function positionKanataHud()
	if kanataHudState.view then
		kanataHudState.view:frame(kanataHudFrame())
	end
end

local function recordKanataHudRaw(message)
	kanataHudPushEvent(message)
	renderKanataHud()
end

local function handleKanataHudEvent(event)
	if event.LayerChange then
		local layer = event.LayerChange.new or "?"
		kanataHudState.currentLayer = layer
		kanataHudPushEvent("layer -> " .. layer)
	elseif event.MessagePush then
		local message = event.MessagePush.message or tostring(event.MessagePush)
		kanataHudPushEvent("message -> " .. message)
	elseif event.CurrentLayerInfo then
		local layer = event.CurrentLayerInfo.name or "?"
		kanataHudState.currentLayer = layer
		kanataHudPushEvent("current -> " .. layer)
	else
		local payload = hs.json.encode(event) or "{ event }"
		kanataHudPushEvent("event -> " .. payload)
	end

	renderKanataHud()
end

local function readKanataHudStream()
	if kanataHudState.socket then
		kanataHudState.socket:read("\n", KANATA_HUD_READ_TAG)
	end
end

local function resetKanataHudSocket()
	if kanataHudState.socket then
		kanataHudState.socket:disconnect()
	end

	kanataHudState.socket = nil
	kanataHudState.connected = false
end

local function connectKanataHud()
	if kanataHudState.socket and kanataHudState.socket:connected() then
		return
	end

	if kanataHudState.socket then
		resetKanataHudSocket()
	end

	kanataHudState.status = ("connecting to %s:%d"):format(KANATA_HUD_HOST, KANATA_HUD_PORT)
	kanataHudState.connected = false
	renderKanataHud()

	local client
	client = hs.socket.new(function(data, _tag)
		if type(data) ~= "string" then
			return
		end

		local line = data:gsub("%s+$", "")
		if line ~= "" then
			local ok, event = pcall(hs.json.decode, line)
			if ok and type(event) == "table" then
				kanataHudState.connected = true
				kanataHudState.status = ("live on %s:%d"):format(KANATA_HUD_HOST, KANATA_HUD_PORT)
				handleKanataHudEvent(event)
			else
				recordKanataHudRaw("raw -> " .. line)
			end
		end

		readKanataHudStream()
	end)

	local ok = pcall(function()
		client:connect(KANATA_HUD_HOST, KANATA_HUD_PORT)
	end)

	if not ok then
		kanataHudState.status = ("connection failed on %s:%d"):format(
			KANATA_HUD_HOST,
			KANATA_HUD_PORT
		)
		kanataHudPushEvent("start Kanata with `just start` or `just start-config ...`")
		renderKanataHud()
		return
	end

	kanataHudState.socket = client
	readKanataHudStream()

	hs.timer.doAfter(1.2, function()
		if kanataHudState.socket == client and not kanataHudState.connected then
			kanataHudState.status = ("waiting for %s:%d"):format(
				KANATA_HUD_HOST,
				KANATA_HUD_PORT
			)
			kanataHudPushEvent("start Kanata with `just start` or `just start-config ...`")
			renderKanataHud()
		end
	end)
end

local function toggleKanataHud()
	local view = ensureKanataHudView()

	if kanataHudState.visible then
		view:hide()
		kanataHudState.visible = false
		return
	end

	positionKanataHud()
	view:show()
	kanataHudState.visible = true
	connectKanataHud()
	renderKanataHud()
end

kanataHudToggle = toggleKanataHud
hs.hotkey.bind({ "cmd", "shift" }, "W", toggleKanataHud)

---
-- -- === Toggle du launcher wezterm (ALT+Space) ===============================
--
-- local WEZBIN = "/Applications/WezTerm.app/Contents/MacOS/wezterm-gui"
--
-- local TARGET_W, TARGET_H = 0.60, 0.38
-- local TOP_MARGIN = 0.15
--
-- local function placeTopCenter(win)
-- 	local scr = (hs.mouse.getCurrentScreen() or hs.screen.mainScreen()):frame()
-- 	local w, h = scr.w * TARGET_W, scr.h * TARGET_H
-- 	local x = scr.x + (scr.w - w) / 2
-- 	local y = scr.y + (scr.h * TOP_MARGIN)
-- 	win:setFrame({ x = x, y = y, w = w, h = h }, 0)
-- 	hs.timer.doAfter(0.03, function()
-- 		win:setFrame({ x = x, y = y, w = w, h = h }, 0)
-- 	end)
-- 	win:raise()
-- 	win:focus()
-- end
--
-- -- simple : on prend la dernière fenêtre WezTerm
-- local function getWezTermWindow()
-- 	local app = hs.application.get("WezTerm")
-- 	if not app then
-- 		return nil
-- 	end
-- 	return app:focusedWindow() or app:mainWindow() or app:allWindows()[1]
-- end
--
-- hs.hotkey.bind({ "alt" }, "space", function()
-- 	local win = getWezTermWindow()
-- 	if win then
-- 		if hs.window.focusedWindow() == win and not win:isMinimized() then
-- 			win:minimize()
-- 			return
-- 		end
-- 		if win:isMinimized() then
-- 			win:unminimize()
-- 		end
-- 		placeTopCenter(win)
-- 		return
-- 	end
--
-- 	-- sinon on lance une nouvelle fenêtre classique
-- 	hs.task.new(WEZBIN, nil, { "start" }):start()
-- end)


-- === Zen ultra-simple: focus si déjà lancé, sinon lance =====================
local ZEN_BIN = "/Applications/Zen.app/Contents/MacOS/zen"
local ZEN_PRO = "~/Library/Application Support/zen/Profiles/uta71ubg.Professionnal"
local ZEN_PER = "~/Library/Application Support/zen/Profiles/ekz8l6do.Personal"

local function focusOrLaunch(profilePath)
  -- trouve un PID de Zen qui contient ce chemin de profil dans sa ligne de commande
  local out = hs.execute('/usr/bin/pgrep -f "' .. profilePath .. '"')  -- renvoie "" si rien
  local pid = tonumber((out or ""):match("%d+"))

  if pid then
    local app = hs.application.get(pid)
    if app then app:activate(true) end   -- focus l'instance existante
  else
    hs.task.new(ZEN_BIN, nil, {"--no-remote","--profile", profilePath}):start()  -- lance
  end
end

-- Raccourcis (garde ceux qui marchent chez toi)
hs.hotkey.bind({"ctrl","cmd"}, "P", function() focusOrLaunch(ZEN_PRO) end) -- Pro
hs.hotkey.bind({"ctrl","cmd"}, "D", function() focusOrLaunch(ZEN_PER) end) -- Perso

-- === Broot -> Hammerspoon app picker =======================================
local brootPickerView = nil
local brootPickerTargetPath = nil
local brootPickerPreviousApp = nil
local brootAppsCache = nil
local brootAppsCacheAt = 0
local BROOT_APPS_CACHE_TTL = 30
local BROOT_PICKER_SELECT_EVENT = "broot_picker_select"
local BROOT_PICKER_CLOSE_EVENT = "broot_picker_close"
local BROOT_PICKER_FAVORITES = {
  "Preview",
  "Visual Studio Code",
  "Cursor",
  "Zed",
  "TextEdit",
}
local BROOT_PICKER_COMMAND_PREFIX = "cmd://"
local BROOT_PICKER_CUSTOM_CHOICES = {}
local BROOT_PICKER_FAVORITE_RANK = {}
for i, name in ipairs(BROOT_PICKER_FAVORITES) do
  BROOT_PICKER_FAVORITE_RANK[name:lower()] = i
end

local function shellQuote(s)
  return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function basename(path)
  return tostring(path or ""):match("([^/]+)$") or tostring(path or "")
end

local function escapeHtml(s)
  return tostring(s or "")
    :gsub("&", "&amp;")
    :gsub("<", "&lt;")
    :gsub(">", "&gt;")
    :gsub('"', "&quot;")
    :gsub("'", "&#39;")
end

local function scanApplications()
  local roots = {
    "/Applications",
    "/System/Applications",
    (os.getenv("HOME") or "") .. "/Applications",
  }
  local out = hs.execute("/usr/bin/find "
    .. shellQuote(roots[1]) .. " "
    .. shellQuote(roots[2]) .. " "
    .. shellQuote(roots[3])
    .. " -maxdepth 2 -type d -name '*.app' 2>/dev/null")
  local seen = {}
  local apps = {}
  for path in tostring(out or ""):gmatch("[^\n]+") do
    if not seen[path] then
      seen[path] = true
      local appName = path:match("([^/]+)%.app$") or path
      table.insert(apps, {
        text = appName,
        path = path,
      })
    end
  end
  for _, choice in ipairs(BROOT_PICKER_CUSTOM_CHOICES) do
    local commandPath = tostring(choice.command or "")
    if commandPath ~= "" and hs.fs.attributes(commandPath) then
      table.insert(apps, {
        text = tostring(choice.text or "Command"),
        path = tostring(choice.path or ""),
        kind = "command",
        command = commandPath,
        args = choice.args or {},
        detail = tostring(choice.detail or commandPath),
      })
    end
  end
  table.sort(apps, function(a, b)
    local ar = BROOT_PICKER_FAVORITE_RANK[a.text:lower()] or 9999
    local br = BROOT_PICKER_FAVORITE_RANK[b.text:lower()] or 9999
    if ar ~= br then
      return ar < br
    end
    return a.text:lower() < b.text:lower()
  end)
  return apps
end

local function getApplicationChoices()
  local now = hs.timer.secondsSinceEpoch()
  if brootAppsCache and (now - brootAppsCacheAt) < BROOT_APPS_CACHE_TTL then
    return brootAppsCache
  end
  brootAppsCache = scanApplications()
  brootAppsCacheAt = now
  return brootAppsCache
end

local function openFileWithApp(appPath, filePath)
  hs.task.new("/usr/bin/open", nil, { "-a", appPath, filePath }):start()
end

local function openFileWithCommand(command, args, filePath, launch)
  local argv = {}
  for _, arg in ipairs(args or {}) do
    table.insert(argv, tostring(arg))
  end
  table.insert(argv, filePath)
  if launch == "wezterm" then
    local wezArgs = { "-na", "WezTerm", "--args", "start", "--", command }
    for _, arg in ipairs(argv) do
      table.insert(wezArgs, arg)
    end
    hs.task.new("/usr/bin/open", nil, wezArgs):start()
    return
  end
  hs.task.new(command, nil, argv):start()
end

local function openFileWithChoice(choicePath, filePath)
  local marker = tostring(choicePath or "")
  if marker:sub(1, #BROOT_PICKER_COMMAND_PREFIX) == BROOT_PICKER_COMMAND_PREFIX then
    for _, choice in ipairs(BROOT_PICKER_CUSTOM_CHOICES) do
      if choice.path == marker then
        local commandPath = tostring(choice.command or "")
        if commandPath ~= "" and hs.fs.attributes(commandPath) then
          openFileWithCommand(commandPath, choice.args or {}, filePath, choice.launch)
          return
        end
      end
    end
    hs.alert.show("Command not available: " .. marker)
    return
  end
  openFileWithApp(choicePath, filePath)
end

local function hideBrootPicker()
  if brootPickerView then
    brootPickerView:hide()
  end
end

local function pickerPanelSize()
  local screen = hs.screen.mainScreen()
  local sf = screen:frame()
  local w = math.floor(math.min(860, sf.w * 0.56))
  local h = math.floor(math.min(640, sf.h * 0.64))
  return { w = w, h = h }
end

local function pickerFrame()
  local screen = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local sf = screen:fullFrame()
  return {
    x = sf.x,
    y = sf.y,
    w = sf.w,
    h = sf.h,
  }
end

local function buildBrootPickerHtml(filePath, apps)
  local payload = hs.json.encode(apps) or "[]"
  local fileName = basename(filePath)
  local panel = pickerPanelSize()
  return string.format([[
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <style>
    :root {
      --bg: rgba(14, 18, 27, 0.92);
      --panel: rgba(20, 25, 37, 0.9);
      --line: rgba(255, 255, 255, 0.08);
      --text: #ecf2ff;
      --muted: #98a9c8;
      --accent: #9fd3ff;
      --chip: rgba(159, 211, 255, 0.14);
    }
    * { box-sizing: border-box; }
    html, body {
      margin: 0;
      width: 100%%;
      height: 100%%;
      background: transparent;
      font-family: "Avenir Next", "SF Pro Text", sans-serif;
      color: var(--text);
    }
    .overlay {
      width: 100%%;
      height: 100%%;
      display: grid;
      place-items: center;
      background: rgba(7, 10, 17, 0.42);
      backdrop-filter: blur(4px) saturate(110%%);
      -webkit-backdrop-filter: blur(4px) saturate(110%%);
    }
    .shell {
      width: %dpx;
      height: %dpx;
      border-radius: 16px;
      border: 1px solid var(--line);
      background:
        radial-gradient(circle at 6%% 0%%, rgba(159, 211, 255, 0.18), transparent 42%%),
        linear-gradient(160deg, rgba(18, 23, 35, 0.96), var(--bg));
      backdrop-filter: blur(20px) saturate(130%%);
      -webkit-backdrop-filter: blur(20px) saturate(130%%);
      overflow: hidden;
      display: grid;
      grid-template-rows: auto auto 1fr;
    }
    .head {
      padding: 14px 16px 10px;
      border-bottom: 1px solid var(--line);
      display: flex;
      align-items: baseline;
      justify-content: space-between;
      gap: 12px;
    }
    .title {
      font-size: 13px;
      letter-spacing: 0.12em;
      text-transform: uppercase;
      color: var(--muted);
    }
    .target {
      font-size: 14px;
      max-width: 65%%;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
      color: var(--accent);
    }
    .searchWrap {
      padding: 10px 16px;
      border-bottom: 1px solid var(--line);
    }
    #q {
      width: 100%%;
      border: 1px solid var(--line);
      border-radius: 12px;
      background: var(--panel);
      color: var(--text);
      padding: 11px 12px;
      font-size: 15px;
      outline: none;
    }
    #q:focus {
      border-color: rgba(159, 211, 255, 0.55);
      box-shadow: 0 0 0 2px rgba(159, 211, 255, 0.2);
    }
    #list {
      overflow: auto;
      padding: 8px;
    }
    .row {
      display: grid;
      grid-template-columns: 1fr auto;
      gap: 10px;
      border: 1px solid transparent;
      border-radius: 10px;
      padding: 10px 12px;
      cursor: pointer;
    }
    .row:hover, .row.active {
      background: rgba(255, 255, 255, 0.05);
      border-color: rgba(255, 255, 255, 0.1);
    }
    .name {
      font-size: 15px;
      line-height: 1.2;
    }
    .path {
      margin-top: 2px;
      font-size: 12px;
      color: var(--muted);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
      max-width: 540px;
    }
    .chip {
      font-size: 10px;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      color: var(--accent);
      background: var(--chip);
      border: 1px solid rgba(159, 211, 255, 0.34);
      border-radius: 999px;
      height: fit-content;
      padding: 4px 7px;
    }
    .foot {
      position: absolute;
      right: 12px;
      bottom: 8px;
      font-size: 11px;
      color: rgba(160, 171, 194, 0.72);
    }
  </style>
</head>
<body>
  <div class="overlay" id="overlay">
    <div class="shell" id="panel">
      <div class="head">
        <div class="title">Open With</div>
        <div class="target">%s</div>
      </div>
      <div class="searchWrap">
        <input id="q" type="text" placeholder="Filter apps..." autocomplete="off" />
      </div>
      <div id="list"></div>
      <div class="foot">Enter open · Esc close</div>
    </div>
  </div>
  <script>
    const apps = %s;
    const favs = new Set(%s);
    const qEl = document.getElementById("q");
    const listEl = document.getElementById("list");
    const overlayEl = document.getElementById("overlay");
    const panelEl = document.getElementById("panel");
    let filtered = apps.slice();
    let activeIdx = 0;

    function openChoice(path) {
      window.location.href = "hammerspoon://%s?app=" + encodeURIComponent(path);
    }
    function closePicker() {
      window.location.href = "hammerspoon://%s";
    }
    function rankAndFilter(q) {
      const n = (q || "").trim().toLowerCase();
      const arr = [];
      for (const a of apps) {
        const hay = (a.text + " " + (a.detail || a.path)).toLowerCase();
        if (!n || hay.includes(n)) arr.push(a);
      }
      return arr;
    }
    function render() {
      filtered = rankAndFilter(qEl.value);
      if (activeIdx >= filtered.length) activeIdx = 0;
      const rows = filtered.slice(0, 120).map((a, i) => {
        const safeText = a.text.replaceAll("&", "&amp;").replaceAll("<", "&lt;");
        const safePath = (a.detail || a.path).replaceAll("&", "&amp;").replaceAll("<", "&lt;");
        const chip = favs.has(a.text) ? '<span class="chip">favorite</span>' : '';
        const cls = i === activeIdx ? "row active" : "row";
        return `<div class="${cls}" data-path="${a.path}">
          <div>
            <div class="name">${safeText}</div>
            <div class="path">${safePath}</div>
          </div>
          ${chip}
        </div>`;
      }).join("");
      listEl.innerHTML = rows || '<div class="row"><div class="name">No app found</div></div>';
      for (const row of listEl.querySelectorAll(".row[data-path]")) {
        row.addEventListener("click", () => openChoice(row.dataset.path));
      }
    }
    qEl.addEventListener("input", () => { activeIdx = 0; render(); });
    qEl.addEventListener("keydown", (e) => {
      if (e.key === "ArrowDown") { e.preventDefault(); activeIdx = Math.min(activeIdx + 1, Math.max(filtered.length - 1, 0)); render(); }
      if (e.key === "ArrowUp") { e.preventDefault(); activeIdx = Math.max(activeIdx - 1, 0); render(); }
      if (e.key === "Enter") { e.preventDefault(); if (filtered[activeIdx]) openChoice(filtered[activeIdx].path); }
      if (e.key === "Escape") { e.preventDefault(); closePicker(); }
    });
    window.addEventListener("keydown", (e) => {
      if (e.key === "Escape") { e.preventDefault(); closePicker(); }
    });
    overlayEl.addEventListener("click", closePicker);
    panelEl.addEventListener("click", (e) => e.stopPropagation());
    render();
    requestAnimationFrame(() => qEl.focus());
  </script>
</body>
</html>
]], panel.w, panel.h, escapeHtml(fileName), payload, hs.json.encode(BROOT_PICKER_FAVORITES) or "[]", BROOT_PICKER_SELECT_EVENT, BROOT_PICKER_CLOSE_EVENT)
end

local function ensureBrootPickerView()
  if brootPickerView then
    return brootPickerView
  end
  brootPickerView = hs.webview.new(pickerFrame())
    :windowTitle("Broot App Picker")
    :windowStyle({ "borderless" })
    :behaviorAsLabels({
      "canJoinAllSpaces",
      "stationary",
      "ignoresCycle",
      "fullScreenAuxiliary",
    })
    :level(hs.drawing.windowLevels.modalPanel)
    :allowTextEntry(true)
    :shadow(true)
    :transparent(true)
    :closeOnEscape(true)
  return brootPickerView
end

local function showBrootAppChooser(filePath)
  local targetPath = tostring(filePath or "")
  if targetPath == "" then
    hs.alert.show("broot: missing file path")
    return
  end
  local choices = getApplicationChoices()
  if #choices == 0 then
    hs.alert.show("No applications found")
    return
  end
  brootPickerPreviousApp = hs.application.frontmostApplication()
  brootPickerTargetPath = targetPath
  local hsApp = hs.application.get("Hammerspoon")
  if hsApp then
    hsApp:activate(true)
  end
  local view = ensureBrootPickerView()
  view:frame(pickerFrame())
  view:html(buildBrootPickerHtml(targetPath, choices))
  view:show()
  view:bringToFront(true)
  hs.timer.doAfter(0.03, function()
    local win = view:hswindow()
    if win then
      win:focus()
    end
  end)
end

hs.urlevent.bind(BROOT_PICKER_SELECT_EVENT, function(_, params)
  local appPath = params and params.app or nil
  if not appPath or appPath == "" or not brootPickerTargetPath then
    hideBrootPicker()
    return
  end
  openFileWithChoice(appPath, brootPickerTargetPath)
  hideBrootPicker()
  if brootPickerPreviousApp then
    brootPickerPreviousApp:activate(true)
  end
end)

hs.urlevent.bind(BROOT_PICKER_CLOSE_EVENT, function()
  hideBrootPicker()
  if brootPickerPreviousApp then
    brootPickerPreviousApp:activate(true)
  end
end)

function brootOpenPickerFromBase64(pathB64)
  local decoded = hs.base64.decode(tostring(pathB64 or ""))
  if not decoded or decoded == "" then
    hs.alert.show("broot: invalid file payload")
    return
  end
  showBrootAppChooser(decoded)
end

---

local GHOSTTY_HUD_ENABLED = false -- Disabled: Ghostty is managed by AeroSpace on workspace 4.

if GHOSTTY_HUD_ENABLED then
local GHOSTTY_APP_NAME = "Ghostty"
local GHOSTTY_BOOTSTRAP_SCRIPT = (os.getenv("HOME") or "") .. "/c/dotfiles/scripts/quick-overlay-session.sh"
local GHOSTTY_LAUNCH_CMD = GHOSTTY_BOOTSTRAP_SCRIPT .. " attach"
local GHOSTTY_HOTKEY_MODS = { "ctrl", "alt" }
local GHOSTTY_HOTKEY_KEY = "space"
local GHOSTTY_HOTKEY_ALT_MODS = { "cmd", "ctrl" }
local GHOSTTY_HOTKEY_ALT_KEY = "9"

local GHOSTTY_OVERLAY_WIDTH_RATIO = 0.94
local GHOSTTY_OVERLAY_HEIGHT_RATIO = 0.62
local GHOSTTY_ANIM_IN = 0
local GHOSTTY_ANIM_OUT = 0
local GHOSTTY_HIDE_LEAVE_DELAY = 0.24
local GHOSTTY_MIN_VISIBLE_TIME = 0.55
local GHOSTTY_EDGE_THRESHOLD = 2
local GHOSTTY_EDGE_CENTER_RATIO = 0.25 -- zone centrale : 25% autour du centre (37.5%-62.5%)
local GHOSTTY_EDGE_COOLDOWN = 0.80
local GHOSTTY_HITBOX_PADDING = 18
local GHOSTTY_HIDE_CONFIRM_TICKS = 4
local GHOSTTY_IDLE_HIDE_SECONDS = 10
local GHOSTTY_INPUT_CURSOR_X_RATIO = 0.08
local GHOSTTY_INPUT_CURSOR_Y_RATIO = 0.16

local ghosttyHudState = {
  launching = false,
  visible = false,
  hudWindowId = nil,
  launchKnownWindowIds = {},
  shownAt = 0,
  lastInputAt = 0,
  lastEdgeTriggerAt = 0,
  leaveStartedAt = nil,
  edgeTap = nil,
  keyTap = nil,
  hideWatcher = nil,
  outsideTicks = 0,
}

local function ghosttyHudNow()
  return hs.timer.secondsSinceEpoch()
end

local function ghosttyHudFrameForScreen(screen)
  local targetScreen = screen or hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local frame = targetScreen:frame()
  local width = math.floor(frame.w * GHOSTTY_OVERLAY_WIDTH_RATIO)
  local height = math.floor(frame.h * GHOSTTY_OVERLAY_HEIGHT_RATIO)
  local x = math.floor(frame.x + (frame.w - width) / 2)
  local y = math.floor(frame.y + (frame.h - height) / 2)
  return { x = x, y = y, w = width, h = height }
end

local function ghosttyHudFindWindow()
  local app = hs.appfinder.appFromName(GHOSTTY_APP_NAME)
  if not app then
    return nil, nil
  end

  if ghosttyHudState.hudWindowId then
    local byId = hs.window.get(ghosttyHudState.hudWindowId)
    if byId then
      local byIdApp = byId:application()
      local byIdAppName = byIdApp and byIdApp:name() or ""
      if byIdAppName == GHOSTTY_APP_NAME then
        return app, byId
      end
    end
  end

  return app, nil
end

local function ghosttyHudRememberKnownWindows()
  ghosttyHudState.launchKnownWindowIds = {}
  local app = hs.appfinder.appFromName(GHOSTTY_APP_NAME)
  if not app then
    return
  end
  local windows = app:allWindows() or {}
  for _, window in ipairs(windows) do
    if window then
      ghosttyHudState.launchKnownWindowIds[tostring(window:id() or "")] = true
    end
  end
end

local function ghosttyHudSelectLaunchedWindow()
  local app = hs.appfinder.appFromName(GHOSTTY_APP_NAME)
  if not app then
    return nil
  end
  local windows = app:allWindows() or {}
  local bestNewWindow = nil
  local bestAnyWindow = nil
  local bestAnyId = -1

  for _, window in ipairs(windows) do
    if window and window:isStandard() then
      local id = tonumber(window:id() or 0) or 0
      local key = tostring(id)
      if id > bestAnyId then
        bestAnyId = id
        bestAnyWindow = window
      end
      if not ghosttyHudState.launchKnownWindowIds[key] then
        if (not bestNewWindow) or id > (tonumber(bestNewWindow:id() or 0) or 0) then
          bestNewWindow = window
        end
      end
    end
  end

  return bestNewWindow or bestAnyWindow
end

local function ghosttyHudFocusWindow(window)
  if not window then
    return
  end
  if window:isMinimized() then
    window:unminimize()
  end
  window:raise()
  window:focus()
  local app = window:application()
  if app then
    app:activate(true)
  end
end

local function ghosttyHudResetSessionState()
  hs.task.new("/bin/zsh", nil, { "-lc", GHOSTTY_BOOTSTRAP_SCRIPT .. " --reset" }):start()
end

local function ghosttyHudTrim(s)
  return (tostring(s or "")):gsub("^%s+", ""):gsub("%s+$", "")
end

local function ghosttyHudCurrentWorkspace()
  local out = hs.execute("/opt/homebrew/bin/aerospace list-workspaces --focused")
  local ws = ghosttyHudTrim(out)
  if ws == "" then
    return nil
  end
  return ws
end

local function ghosttyHudMoveWindowToCurrentWorkspace(window)
  if not window then
    return
  end
  local workspace = ghosttyHudCurrentWorkspace()
  if not workspace then
    return
  end
  local windowId = tostring(window:id() or "")
  if windowId == "" then
    return
  end
  hs.task
    .new("/opt/homebrew/bin/aerospace", nil, { "move-node-to-workspace", "--window-id", windowId, workspace })
    :start()
end

local function ghosttyHudMoveCursorToInput(window)
  if not window then
    return
  end
  local frame = window:frame()
  hs.mouse.absolutePosition({
    x = math.floor(frame.x + (frame.w * GHOSTTY_INPUT_CURSOR_X_RATIO)),
    y = math.floor(frame.y + (frame.h * GHOSTTY_INPUT_CURSOR_Y_RATIO)),
  })
end

local function ghosttyHudAnimateIn(window)
  if not window then
    return
  end
  local target = ghosttyHudFrameForScreen(hs.mouse.getCurrentScreen())
  window:setFrame(target, 0)
  ghosttyHudFocusWindow(window)
  hs.timer.doAfter(0.02, function()
    local _, focused = ghosttyHudFindWindow()
    ghosttyHudMoveCursorToInput(focused or window)
  end)
  hs.timer.doAfter(0.10, function()
    local _, refreshed = ghosttyHudFindWindow()
    if refreshed then
      refreshed:setFrame(target, 0)
      ghosttyHudFocusWindow(refreshed)
      ghosttyHudMoveCursorToInput(refreshed)
    end
  end)
  ghosttyHudState.visible = true
  ghosttyHudState.shownAt = ghosttyHudNow()
  ghosttyHudState.lastInputAt = ghosttyHudState.shownAt
  ghosttyHudState.leaveStartedAt = nil
  ghosttyHudState.outsideTicks = 0
end

local function ghosttyHudHide()
  local app, window = ghosttyHudFindWindow()
  if not app then
    ghosttyHudState.visible = false
    ghosttyHudState.hudWindowId = nil
    ghosttyHudState.lastInputAt = 0
    ghosttyHudState.leaveStartedAt = nil
    ghosttyHudState.outsideTicks = 0
    return
  end

  -- Native app hide is more reliable than off-screen positioning with AeroSpace.
  app:hide()
  ghosttyHudState.visible = false
  ghosttyHudState.lastInputAt = 0
  ghosttyHudState.leaveStartedAt = nil
  ghosttyHudState.outsideTicks = 0
end

local function ghosttyHudLaunchThenShow()
  if ghosttyHudState.launching then
    return
  end
  ghosttyHudState.launching = true
  ghosttyHudRememberKnownWindows()
  hs.task.new("/usr/bin/open", nil, {
    "-na",
    "Ghostty.app",
    "--args",
    "--initial-window=true",
    "-e",
    "zsh",
    "-lc",
    GHOSTTY_LAUNCH_CMD,
  }):start()

  local attempts = 0
  local maxAttempts = 28
  local poll
  poll = hs.timer.doEvery(0.10, function()
    attempts = attempts + 1
    local window = ghosttyHudSelectLaunchedWindow()
    if window then
      poll:stop()
      ghosttyHudState.launching = false
      ghosttyHudState.hudWindowId = window:id()
      ghosttyHudAnimateIn(window)
      return
    end
    if attempts >= maxAttempts then
      poll:stop()
      ghosttyHudState.launching = false
      hs.alert.show("Ghostty launch timeout")
    end
  end)
end

local function ghosttyHudShowOrFocus()
  local app, window = ghosttyHudFindWindow()
  if app and not window then
    local fallbackWindow = ghosttyHudSelectLaunchedWindow()
    if fallbackWindow then
      ghosttyHudState.hudWindowId = fallbackWindow:id()
      window = fallbackWindow
    end
  end

  if not app or not window then
    ghosttyHudLaunchThenShow()
    return
  end

  ghosttyHudResetSessionState()
  ghosttyHudMoveWindowToCurrentWorkspace(window)
  ghosttyHudFocusWindow(window)
  hs.timer.doAfter(0.03, function()
    local _, refreshedWindow = ghosttyHudFindWindow()
    ghosttyHudMoveWindowToCurrentWorkspace(refreshedWindow or window)
    ghosttyHudAnimateIn(refreshedWindow or window)
  end)
end

local function ghosttyHudToggle()
  local app, window = ghosttyHudFindWindow()
  local front = hs.application.frontmostApplication()
  local frontName = front and front:name() or ""

  if app and window and frontName == GHOSTTY_APP_NAME then
    ghosttyHudHide()
    return
  end

  ghosttyHudShowOrFocus()
end

hs.hotkey.bind(GHOSTTY_HOTKEY_MODS, GHOSTTY_HOTKEY_KEY, ghosttyHudToggle)
hs.hotkey.bind(GHOSTTY_HOTKEY_ALT_MODS, GHOSTTY_HOTKEY_ALT_KEY, ghosttyHudToggle)

-- Auto-open overlay when mouse touches the top edge of the current screen.
ghosttyHudState.edgeTap = hs.eventtap.new({ hs.eventtap.event.types.mouseMoved }, function(event)
  local now = ghosttyHudNow()
  local location = event:location()
  local screen = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local frame = screen:frame()

  local edgeCenterStart = frame.x + frame.w * (0.5 - GHOSTTY_EDGE_CENTER_RATIO / 2)
  local edgeCenterEnd   = frame.x + frame.w * (0.5 + GHOSTTY_EDGE_CENTER_RATIO / 2)
  if location.y <= frame.y + GHOSTTY_EDGE_THRESHOLD
     and location.x >= edgeCenterStart and location.x <= edgeCenterEnd then
    if (now - ghosttyHudState.lastEdgeTriggerAt) >= GHOSTTY_EDGE_COOLDOWN and not ghosttyHudState.visible and not ghosttyHudState.launching then
      ghosttyHudState.lastEdgeTriggerAt = now
      ghosttyHudShowOrFocus()
    end
  end
  return false
end)
-- ghosttyHudState.edgeTap:start() -- DISABLED: edge trigger (mouse top-center)

ghosttyHudState.keyTap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function()
  if not ghosttyHudState.visible then
    return false
  end
  local front = hs.application.frontmostApplication()
  local frontName = front and front:name() or ""
  if frontName ~= GHOSTTY_APP_NAME then
    return false
  end
  ghosttyHudState.lastInputAt = ghosttyHudNow()
  return false
end)
ghosttyHudState.keyTap:start()

-- Auto-hide once cursor leaves the overlay area.
ghosttyHudState.hideWatcher = hs.timer.doEvery(0.08, function()
  if not ghosttyHudState.visible then
    return
  end

  local _, window = ghosttyHudFindWindow()
  if not window then
    ghosttyHudState.visible = false
    ghosttyHudState.leaveStartedAt = nil
    ghosttyHudState.outsideTicks = 0
    return
  end

  local now = ghosttyHudNow()
  if (now - ghosttyHudState.shownAt) < GHOSTTY_MIN_VISIBLE_TIME then
    return
  end
  if ghosttyHudState.lastInputAt > 0 and (now - ghosttyHudState.lastInputAt) >= GHOSTTY_IDLE_HIDE_SECONDS then
    ghosttyHudHide()
    return
  end

  local frame = window:frame()
  local pos = hs.mouse.absolutePosition()
  local pad = GHOSTTY_HITBOX_PADDING
  local minX = frame.x - pad
  local maxX = frame.x + frame.w + pad
  local minY = frame.y - pad
  local maxY = frame.y + frame.h + pad
  local inside = pos.x >= minX and pos.x <= maxX and pos.y >= minY and pos.y <= maxY

  if inside then
    ghosttyHudState.leaveStartedAt = nil
    ghosttyHudState.outsideTicks = 0
    return
  end

  if not ghosttyHudState.leaveStartedAt then
    ghosttyHudState.leaveStartedAt = now
    ghosttyHudState.outsideTicks = 1
    return
  end

  ghosttyHudState.outsideTicks = ghosttyHudState.outsideTicks + 1
  if ghosttyHudState.outsideTicks >= GHOSTTY_HIDE_CONFIRM_TICKS and (now - ghosttyHudState.leaveStartedAt) >= GHOSTTY_HIDE_LEAVE_DELAY then
    ghosttyHudHide()
  end
end)
end

-- ==========================================================================
-- QUICK CAPTURE  (Cmd+Shift+E)  — désactivé
-- ==========================================================================
-- local captureRepo = os.getenv("HOME") .. "/c/capture-app/macos/hammerspoon"
-- package.path = package.path .. ";" .. captureRepo .. "/?.spoon/init.lua"
-- hs.loadSpoon("Capture")
-- spoon.Capture:bindHotkeys({ open = { { "cmd", "shift" }, "E" } })
-- spoon.Capture:start()
