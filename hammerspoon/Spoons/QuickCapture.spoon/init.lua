--- QuickCapture.spoon
--- HUD de capture rapide : ouvre un champ texte flottant, appende la note
--- dans ~/Documents/captures/YYYY-MM-DD.md (1 fichier par jour).
---
--- Chaque note est une section ## HH:MM, le fichier est créé automatiquement
--- au démarrage et à minuit.
---
--- Usage dans init.lua :
---   hs.loadSpoon("QuickCapture")
---   spoon.QuickCapture:bindHotkeys({ open = { {"cmd","shift"}, "C" } })
---   spoon.QuickCapture:start()

local obj       = {}
obj.__index     = obj
obj.name        = "QuickCapture"
obj.version     = "1.0"
obj.author      = "Jeremie Alcaraz"
obj.homepage    = ""
obj.license     = "MIT"

-- ── Configuration publique ────────────────────────────────────────────────
obj.captureDir  = (os.getenv("HOME") or "") .. "/Documents/captures"

-- ── État interne ──────────────────────────────────────────────────────────
obj._view            = nil
obj._midnightTimer   = nil
obj._hotkeys         = {}

local SAVE_EVENT  = "quick_capture_save"
local CLOSE_EVENT = "quick_capture_close"

-- ══════════════════════════════════════════════════════════════════════════
-- Daily file helpers
-- ══════════════════════════════════════════════════════════════════════════

--- Retourne le chemin du fichier du jour : captureDir/YYYY-MM-DD.md
function obj:todayPath()
  return self.captureDir .. "/" .. os.date("%Y-%m-%d") .. ".md"
end

--- Crée le dossier et le fichier du jour s'ils n'existent pas encore.
function obj:ensureTodayFile()
  os.execute('mkdir -p "' .. self.captureDir .. '"')
  local path = self:todayPath()
  -- io.open en lecture pour tester l'existence
  local f = io.open(path, "r")
  if f then
    f:close()
    return  -- fichier déjà là, on ne touche à rien
  end
  -- Création avec le header du jour
  local header = "# " .. os.date("%Y-%m-%d") .. "\n\n"
  local w = io.open(path, "w")
  if w then
    w:write(header)
    w:close()
  end
end

--- Calcule les secondes restantes avant minuit et programme ensureTodayFile.
function obj:scheduleMidnight()
  local now      = os.time()
  local tomorrow = os.time({
    year  = tonumber(os.date("%Y")),
    month = tonumber(os.date("%m")),
    day   = tonumber(os.date("%d")) + 1,
    hour  = 0, min = 0, sec = 0,
  })
  local delay = tomorrow - now

  self._midnightTimer = hs.timer.doAfter(delay, function()
    self:ensureTodayFile()
    self:scheduleMidnight()   -- reprogramme pour le lendemain
  end)
end

-- ══════════════════════════════════════════════════════════════════════════
-- HUD webview
-- ══════════════════════════════════════════════════════════════════════════

local function hudFrame()
  local sf = hs.screen.mainScreen():frame()
  local w, h = 460, 210
  return {
    x = math.floor(sf.x + (sf.w - w) / 2),
    y = math.floor(sf.y + sf.h * 0.22),
    w = w,
    h = h,
  }
end

local function hudHtml(saveEvent, closeEvent)
  return string.format([[
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8"/>
  <style>
    :root { color-scheme: dark; }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    html, body {
      width: 100%%; height: 100%%;
      background: transparent;
      font-family: "SF Pro Text", "Avenir Next", sans-serif;
      display: grid; place-items: center;
    }
    .card {
      width: 436px;
      border-radius: 18px;
      background: rgba(14, 18, 27, 0.96);
      border: 1px solid rgba(255,255,255,0.08);
      box-shadow: 0 24px 64px rgba(0,0,0,0.72);
      backdrop-filter: blur(28px);
      -webkit-backdrop-filter: blur(28px);
      padding: 22px 24px 18px;
    }
    .label {
      font-size: 11px;
      font-weight: 700;
      letter-spacing: 0.16em;
      text-transform: uppercase;
      color: #88a2b6;
      margin-bottom: 12px;
    }
    textarea {
      width: 100%%;
      min-height: 90px;
      resize: none;
      border: 1px solid rgba(255,255,255,0.12);
      border-radius: 10px;
      background: rgba(255,255,255,0.06);
      color: #ecf2ff;
      font-family: inherit;
      font-size: 15px;
      line-height: 1.5;
      padding: 10px 12px;
      outline: none;
    }
    textarea:focus { border-color: rgba(159,211,255,0.55); box-shadow: 0 0 0 2px rgba(159,211,255,0.15); }
    .hint {
      margin-top: 10px;
      font-size: 11px;
      color: rgba(136,162,182,0.65);
      text-align: right;
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="label">✦ Quick Capture</div>
    <textarea id="txt" placeholder="Ta note ici… (Shift+Enter pour aller à la ligne)" autofocus></textarea>
    <div class="hint">Enter — sauvegarder &nbsp;·&nbsp; Esc — annuler</div>
  </div>
  <script>
    const txt = document.getElementById("txt");
    requestAnimationFrame(() => txt.focus());
    txt.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        e.preventDefault();
        window.location.href = "hammerspoon://%s";
      }
      if (e.key === "Enter" && !e.shiftKey) {
        e.preventDefault();
        const note = txt.value.trim();
        if (note) {
          window.location.href = "hammerspoon://%s?note=" + encodeURIComponent(note);
        } else {
          window.location.href = "hammerspoon://%s";
        }
      }
    });
  </script>
</body>
</html>
]], closeEvent, saveEvent, closeEvent)
end

function obj:_closeHud()
  if self._view then self._view:hide() end
end

function obj:_openHud()
  if not self._view then
    self._view = hs.webview.new(hudFrame())
      :windowTitle("Quick Capture")
      :windowStyle({ "borderless" })
      :behaviorAsLabels({ "canJoinAllSpaces", "stationary", "ignoresCycle", "fullScreenAuxiliary" })
      :level(hs.drawing.windowLevels.modalPanel)
      :allowTextEntry(true)
      :shadow(true)
      :transparent(true)
      :closeOnEscape(false)
  end
  self._view:frame(hudFrame())
  self._view:html(hudHtml(SAVE_EVENT, CLOSE_EVENT))
  self._view:show()

  local hsApp = hs.application.get("Hammerspoon")
  if hsApp then hsApp:activate(true) end

  hs.timer.doAfter(0.04, function()
    local win = self._view:hswindow()
    if win then win:focus() end
  end)
end

--- Sauvegarde la note dans le fichier du jour sous la forme :
---   ## HH:MM
---
---   <note>
---
function obj:_appendNote(note)
  self:ensureTodayFile()
  local path    = self:todayPath()
  local section = "\n## " .. os.date("%H:%M") .. "\n\n" .. note .. "\n"
  local f = io.open(path, "a")
  if f then
    f:write(section)
    f:close()
    hs.alert.show("📝 " .. os.date("%H:%M") .. " → " .. path)
  else
    hs.alert.show("❌ Impossible d'écrire dans " .. path)
  end
end

-- ══════════════════════════════════════════════════════════════════════════
-- API publique Spoon
-- ══════════════════════════════════════════════════════════════════════════

--- Lance le Spoon : crée le fichier du jour, programme le timer minuit,
--- enregistre les handlers d'URL.
function obj:start()
  self:ensureTodayFile()
  self:scheduleMidnight()

  hs.urlevent.bind(SAVE_EVENT, function(_, params)
    local note = params and params.note or ""
    if note ~= "" then self:_appendNote(note) end
    self:_closeHud()
  end)

  hs.urlevent.bind(CLOSE_EVENT, function()
    self:_closeHud()
  end)

  return self
end

--- Stoppe le Spoon (timer + hotkeys).
function obj:stop()
  if self._midnightTimer then
    self._midnightTimer:stop()
    self._midnightTimer = nil
  end
  for _, hk in ipairs(self._hotkeys) do hk:delete() end
  self._hotkeys = {}
  return self
end

--- Bind les raccourcis clavier.
--- @param mapping table  ex: { open = { {"cmd","shift"}, "C" } }
function obj:bindHotkeys(mapping)
  local spec = { open = hs.fnutils.partial(self._openHud, self) }
  hs.spoons.bindHotkeysToSpec(spec, mapping)
  return self
end

return obj
