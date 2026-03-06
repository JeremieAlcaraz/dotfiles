-- Hammerspoon config (XDG-aware)
hs.loadSpoon("SpoonInstall")
require("hs.ipc")
local Install = spoon.SpoonInstall

-- 1) déclare le repo local
Install.repos["local"] = {
	desc = "Mes Spoons perso",
	url = hs.configdir .. "/Spoons",
}

-- 2) ReloadConfiguration
Install:andUse("ReloadConfiguration", { start = true })

-- 3) FinderPath (⌃⇧F → copie le chemin du Finder)
Install:andUse("FinderPath", {
	repo = "local", -- <— important !
	hotkeys = { copyPath = { { "ctrl", "shift" }, "F" } },
	start = true,
})

-- TextConverter  (⌃⇧L)
Install:andUse("TextConverter", {
	repo = "local", -- <— important !
	hotkeys = { convert = { { "ctrl", "shift", "alt", "cmd" }, "K" } },
	start = true,
})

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

hs.hotkey.bind({ "alt" }, "space", toggleWezTermInCurrentSpace)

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
    if app then app:activate(true) end   -- focus l’instance existante
  else
    hs.task.new(ZEN_BIN, nil, {"--no-remote","--profile", profilePath}):start()  -- lance
  end
end

-- Raccourcis (garde ceux qui marchent chez toi)
hs.hotkey.bind({"ctrl","cmd"}, "P", function() focusOrLaunch(ZEN_PRO) end) -- Pro
hs.hotkey.bind({"ctrl","cmd"}, "D", function() focusOrLaunch(ZEN_PER) end) -- Perso

-- === Broot -> Hammerspoon app picker =======================================
local brootChooser = nil
local brootAppsCache = nil
local brootAppsCacheAt = 0
local BROOT_APPS_CACHE_TTL = 30
local BROOT_PICKER_RECENT_KEY = "brootPickerRecentApps"
local BROOT_PICKER_EXT_KEY = "brootPickerExtToApp"
local BROOT_PICKER_RECENT_MAX = 25
local BROOT_FAVORITE_APPS = {
  "Preview",
  "Visual Studio Code",
  "Cursor",
  "Zed",
  "TextEdit",
}
local BROOT_FAVORITES_RANK = {}
for i, name in ipairs(BROOT_FAVORITE_APPS) do
  BROOT_FAVORITES_RANK[name:lower()] = i
end

local function shellQuote(s)
  return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function basename(path)
  return tostring(path or ""):match("([^/]+)$") or tostring(path or "")
end

local function fileExtension(path)
  local ext = tostring(path or ""):match("%.([^.\\/]+)$")
  if not ext or ext == "" then
    return nil
  end
  return ext:lower()
end

local function getRecentApps()
  local v = hs.settings.get(BROOT_PICKER_RECENT_KEY)
  if type(v) ~= "table" then
    return {}
  end
  return v
end

local function saveRecentApps(recentApps)
  hs.settings.set(BROOT_PICKER_RECENT_KEY, recentApps)
end

local function getExtensionMap()
  local v = hs.settings.get(BROOT_PICKER_EXT_KEY)
  if type(v) ~= "table" then
    return {}
  end
  return v
end

local function saveExtensionMap(extMap)
  hs.settings.set(BROOT_PICKER_EXT_KEY, extMap)
end

local function touchRecentApp(appPath)
  local recent = getRecentApps()
  local nextRecent = { appPath }
  for _, p in ipairs(recent) do
    if p ~= appPath then
      table.insert(nextRecent, p)
    end
    if #nextRecent >= BROOT_PICKER_RECENT_MAX then
      break
    end
  end
  saveRecentApps(nextRecent)
end

local function rememberExtensionChoice(filePath, appPath)
  local ext = fileExtension(filePath)
  if not ext then
    return
  end
  local extMap = getExtensionMap()
  extMap[ext] = appPath
  saveExtensionMap(extMap)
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
  local choices = {}
  for path in tostring(out or ""):gmatch("[^\n]+") do
    if not seen[path] then
      seen[path] = true
      local info = hs.application.infoForBundlePath(path) or {}
      local appName = info.CFBundleDisplayName or info.CFBundleName or (path:match("([^/]+)%.app$") or path)
      table.insert(choices, {
        text = appName,
        path = path,
        bundleID = info.CFBundleIdentifier or "",
        image = hs.image.imageFromAppBundle(path),
      })
    end
  end
  table.sort(choices, function(a, b)
    return a.text:lower() < b.text:lower()
  end)
  return choices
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

local function rankedChoicesForFile(filePath)
  local ext = fileExtension(filePath)
  local extMap = getExtensionMap()
  local extPreferredPath = ext and extMap[ext] or nil
  local recent = getRecentApps()
  local recentRank = {}
  for i, p in ipairs(recent) do
    recentRank[p] = i
  end

  local ranked = {}
  for _, base in ipairs(getApplicationChoices()) do
    local c = {
      text = base.text,
      path = base.path,
      bundleID = base.bundleID,
      image = base.image,
    }
    c._favoriteRank = BROOT_FAVORITES_RANK[c.text:lower()]
    c._recentRank = recentRank[c.path]
    c._isExtPreferred = (extPreferredPath ~= nil and c.path == extPreferredPath) or false

    local tags = {}
    if c._favoriteRank then
      table.insert(tags, "favorite")
    end
    if c._isExtPreferred and ext then
      table.insert(tags, "for ." .. ext)
    end
    if c._recentRank then
      table.insert(tags, "recent")
    end

    local prefix = #tags > 0 and ("[" .. table.concat(tags, " · ") .. "] ") or ""
    c.subText = prefix .. c.path
    table.insert(ranked, c)
  end

  local INF = 10 ^ 9
  table.sort(ranked, function(a, b)
    local aFav = a._favoriteRank or INF
    local bFav = b._favoriteRank or INF
    if aFav ~= bFav then
      return aFav < bFav
    end
    if a._isExtPreferred ~= b._isExtPreferred then
      return a._isExtPreferred
    end
    local aRecent = a._recentRank or INF
    local bRecent = b._recentRank or INF
    if aRecent ~= bRecent then
      return aRecent < bRecent
    end
    return a.text:lower() < b.text:lower()
  end)

  return ranked
end

local function showBrootAppChooser(filePath)
  local targetPath = tostring(filePath or "")
  if targetPath == "" then
    hs.alert.show("broot: missing file path")
    return
  end

  local choices = rankedChoicesForFile(targetPath)
  if #choices == 0 then
    hs.alert.show("No applications found")
    return
  end

  if brootChooser then
    brootChooser:delete()
    brootChooser = nil
  end

  brootChooser = hs.chooser.new(function(choice)
    if not choice then
      return
    end
    touchRecentApp(choice.path)
    rememberExtensionChoice(targetPath, choice.path)
    openFileWithApp(choice.path, targetPath)
  end)
  brootChooser:choices(choices)
  brootChooser:placeholderText("Open " .. basename(targetPath) .. " with app…")
  brootChooser:searchSubText(true)
  brootChooser:show()
end

function brootOpenPickerFromBase64(pathB64)
  local decoded = hs.base64.decode(tostring(pathB64 or ""))
  if not decoded or decoded == "" then
    hs.alert.show("broot: invalid file payload")
    return
  end
  showBrootAppChooser(decoded)
end
