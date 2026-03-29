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
  local w, h = 420, 260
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
    @import url('https://fonts.googleapis.com/css2?family=Nunito:wght@400;600;700&display=swap');

    :root {
      --pink:    #ffb8d0;
      --lavender:#d4b8ff;
      --mint:    #b8f0e0;
      --bg:      rgba(255, 240, 248, 0.97);
      --card:    #fff5fb;
      --border:  rgba(255, 160, 200, 0.35);
      --text:    #5a3a4a;
      --muted:   #c49ab0;
      --shadow:  rgba(220, 120, 170, 0.18);
    }

    * { box-sizing: border-box; margin: 0; padding: 0; }

    html, body {
      width: 100%%; height: 100%%;
      background: transparent;
      font-family: "Nunito", "SF Pro Rounded", "Avenir Next", sans-serif;
      display: grid;
      place-items: center;
    }

    .card {
      width: 400px;
      border-radius: 28px;
      background: var(--bg);
      border: 1.5px solid var(--border);
      box-shadow:
        0 8px 32px var(--shadow),
        0 2px 8px rgba(255,160,200,0.10),
        inset 0 1px 0 rgba(255,255,255,0.9);
      padding: 20px 22px 18px;
      animation: popIn 0.18s cubic-bezier(0.34,1.56,0.64,1) both;
    }

    @keyframes popIn {
      from { opacity: 0; }
      to   { opacity: 1; }
    }

    /* ── Header ── */
    .header {
      display: flex;
      align-items: center;
      gap: 10px;
      margin-bottom: 14px;
    }

    .cats {
      font-size: 22px;
      line-height: 1;
      animation: wiggle 2.4s ease-in-out infinite;
    }

    @keyframes wiggle {
      0%%,100%% { transform: rotate(0deg);   }
      20%%       { transform: rotate(-8deg);  }
      40%%       { transform: rotate( 6deg);  }
      60%%       { transform: rotate(-4deg);  }
      80%%       { transform: rotate( 3deg);  }
    }

    .title {
      font-size: 13px;
      font-weight: 700;
      color: var(--text);
      letter-spacing: 0.02em;
    }

    .dot {
      width: 7px; height: 7px;
      border-radius: 50%%;
      background: linear-gradient(135deg, var(--pink), var(--lavender));
      margin-left: auto;
      box-shadow: 0 0 8px rgba(255,184,208,0.7);
      animation: pulse 1.8s ease-in-out infinite;
    }

    @keyframes pulse {
      0%%,100%% { transform: scale(1);    opacity: 1;   }
      50%%       { transform: scale(1.35); opacity: 0.6; }
    }

    /* ── Textarea ── */
    textarea {
      width: 100%%;
      min-height: 100px;
      resize: none;
      border: 1.5px solid rgba(255,160,200,0.3);
      border-radius: 16px;
      background: white;
      color: var(--text);
      font-family: inherit;
      font-size: 14.5px;
      font-weight: 600;
      line-height: 1.6;
      padding: 11px 14px;
      outline: none;
      transition: border-color 0.15s, box-shadow 0.15s;
      box-shadow: inset 0 2px 6px rgba(220,120,170,0.06);
    }

    textarea::placeholder { color: #e0b0c8; font-weight: 400; }

    textarea:focus {
      border-color: var(--pink);
      box-shadow:
        inset 0 2px 6px rgba(220,120,170,0.06),
        0 0 0 3px rgba(255,184,208,0.25);
    }

    /* ── Footer ── */
    .footer {
      display: flex;
      align-items: center;
      justify-content: space-between;
      margin-top: 12px;
    }

    .paws { font-size: 15px; letter-spacing: 2px; opacity: 0.5; }

    .hint {
      font-size: 11px;
      font-weight: 600;
      color: var(--muted);
      letter-spacing: 0.04em;
    }

    kbd {
      display: inline-block;
      background: rgba(255,160,200,0.15);
      border: 1px solid rgba(255,160,200,0.35);
      border-radius: 5px;
      padding: 1px 5px;
      font-family: inherit;
      font-size: 10px;
      font-weight: 700;
      color: #c47090;
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="header">
      <span class="cats">🐱</span>
      <span class="title">Quick Capture</span>
      <span class="dot"></span>
    </div>

    <textarea id="txt"
      placeholder="Une idée, un lien, une pensée… ✨"
      autofocus></textarea>

    <div class="footer">
      <span class="paws">🐾 🐾 🐾</span>
      <span class="hint">
        <kbd>↵</kbd> sauver &nbsp;
        <kbd>esc</kbd> annuler
      </span>
    </div>
  </div>

  <script>
    const txt = document.getElementById("txt");
    requestAnimationFrame(() => txt.focus());

    // Shift+Enter = saut de ligne, Enter seul = sauvegarder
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

function obj:_ensureHud()
  if self._view then return end
  self._view = hs.webview.new(hudFrame())
    :windowTitle("Quick Capture")
    :windowStyle({ "borderless" })
    :behaviorAsLabels({ "canJoinAllSpaces", "stationary", "ignoresCycle", "fullScreenAuxiliary" })
    :level(hs.drawing.windowLevels.modalPanel)
    :allowTextEntry(true)
    :shadow(false)
    :transparent(true)
    :closeOnEscape(false)
    :html(hudHtml(SAVE_EVENT, CLOSE_EVENT))
end

function obj:_openHud()
  self:_ensureHud()
  -- Reset textarea sans recharger le HTML
  self._view:evaluateJavaScript(
    "document.getElementById('txt').value = ''; document.getElementById('txt').focus();"
  )
  self._view:frame(hudFrame())
  self._view:show()

  local hsApp = hs.application.get("Hammerspoon")
  if hsApp then hsApp:activate(true) end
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
