local obj = {}
obj.__index = obj

obj.name = "FinderWeztermNvim"
obj.version = "2.0"
obj.author = "Jeremie + Pi"
obj.license = "MIT"

obj.socketPath = os.getenv("NVIM_GLOBAL_SOCKET") or ((os.getenv("HOME") or "") .. "/.local/share/nvim-sockets/global.sock")
obj.startupCwd = os.getenv("HOME") or "/"
obj._nvimBin = nil
obj._nvrBin = nil
obj._weztermBin = nil
obj.preferRemote = (os.getenv("FINDER_WEZTERM_NVIM_REMOTE") == "1")

local function shellQuote(s)
  return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function splitLines(s)
  local out = {}
  for line in tostring(s or ""):gmatch("[^\r\n]+") do
    if line ~= "" then
      table.insert(out, line)
    end
  end
  return out
end

local function resolveBin(cmd, fallbacks)
  local out = hs.execute("/usr/bin/which " .. cmd .. " 2>/dev/null") or ""
  out = tostring(out):gsub("%s+$", "")
  if out ~= "" then
    return out
  end
  for _, p in ipairs(fallbacks or {}) do
    if hs.fs.attributes(p) then
      return p
    end
  end
  return nil
end

local function finderSelectionPaths()
  local ok, result = hs.osascript.applescript([[
    tell application "Finder"
      set outList to {}
      set sel to selection
      if (count of sel) > 0 then
        repeat with anItem in sel
          set end of outList to POSIX path of (anItem as alias)
        end repeat
      else if exists front window then
        set end of outList to POSIX path of (target of front window as alias)
      end if
      set AppleScript's text item delimiters to linefeed
      return outList as text
    end tell
  ]])
  if not ok then
    return {}
  end
  return splitLines(result)
end

local function canUseRemote(_nvrBin, _socketPath)
  return _nvrBin ~= nil and _socketPath ~= nil and _socketPath ~= ""
end

local function getExistingWeztermWindowId(weztermBin)
  local json, ok = hs.execute(shellQuote(weztermBin) .. " cli list --format json 2>/dev/null", true)
  if not ok or not json or json == "" then
    return nil
  end
  local parsed = hs.json.decode(json)
  if type(parsed) ~= "table" then
    return nil
  end
  for _, item in ipairs(parsed) do
    if item and item.window_id ~= nil then
      return tostring(item.window_id)
    end
  end
  return nil
end

local function focusWezterm()
  local wez = hs.application.get("WezTerm") or hs.appfinder.appFromName("WezTerm")
  if wez then
    wez:activate(true)
  else
    hs.application.launchOrFocus("WezTerm")
  end
end

local function openViaRemote(nvrBin, socketPath, paths)
  if #paths == 0 then
    return true, nil
  end

  local args = {}
  for _, p in ipairs(paths) do
    table.insert(args, shellQuote(p))
  end

  local cmd = shellQuote(nvrBin)
    .. " --nostart --servername " .. shellQuote(socketPath)
    .. " --remote-silent -- " .. table.concat(args, " ") .. " 2>&1"

  local out, ok = hs.execute(cmd, true)
  if not ok then
    return false, out
  end
  return true, nil
end

local function openViaWeztermDirect(weztermBin, nvimBin, cwd, paths)
  local fileArgs = {}
  for _, p in ipairs(paths) do
    table.insert(fileArgs, '"' .. tostring(p):gsub('"', '\\"') .. '"')
  end
  local nvimCmd = "exec \"" .. nvimBin .. "\" -n " .. table.concat(fileArgs, " ")

  local windowId = getExistingWeztermWindowId(weztermBin)
  local cmd
  if windowId then
    cmd = shellQuote(weztermBin)
      .. " cli spawn --window-id " .. shellQuote(windowId)
      .. " --cwd " .. shellQuote(cwd)
      .. " -- /bin/zsh -lc " .. shellQuote(nvimCmd)
  else
    cmd = shellQuote(weztermBin)
      .. " start --cwd " .. shellQuote(cwd)
      .. " -- /bin/zsh -lc " .. shellQuote(nvimCmd)
  end

  local out, ok = hs.execute(cmd .. " 2>&1", true)
  return ok, out
end

function obj:openPaths(paths)
  if not paths or #paths == 0 then
    hs.alert.show("Finder: sélection vide")
    return
  end

  self._nvimBin = self._nvimBin or resolveBin("nvim", { "/opt/homebrew/bin/nvim", "/usr/local/bin/nvim" })
  if self.preferRemote then
    self._nvrBin = self._nvrBin or resolveBin("nvr", { (os.getenv("HOME") or "") .. "/.local/bin/nvr", "/opt/homebrew/bin/nvr", "/usr/local/bin/nvr" })
  end
  self._weztermBin = self._weztermBin or resolveBin("wezterm", { "/Applications/WezTerm.app/Contents/MacOS/wezterm", "/opt/homebrew/bin/wezterm", "/usr/local/bin/wezterm" })

  local nvimBin = self._nvimBin
  local nvrBin = self._nvrBin
  local weztermBin = self._weztermBin

  if not nvimBin or not weztermBin then
    hs.alert.show("Missing nvim/wezterm")
    return
  end

  if self.preferRemote and canUseRemote(nvrBin, self.socketPath) then
    local okRemote, remoteErr = openViaRemote(nvrBin, self.socketPath, paths)
    if okRemote then
      focusWezterm()
      return
    end
    if remoteErr and remoteErr ~= "" then
      hs.printf("FinderWeztermNvim remote failed: %s", tostring(remoteErr))
    end
  end

  local okDirect, directErr = openViaWeztermDirect(weztermBin, nvimBin, self.startupCwd, paths)
  if not okDirect then
    hs.printf("FinderWeztermNvim direct failed: %s", tostring(directErr or ""))
    hs.alert.show("Open failed (direct)")
    return
  end

  focusWezterm()
end

function obj:openFinderSelection()
  local paths = finderSelectionPaths()
  self:openPaths(paths)
end

function obj:start()
  hs.urlevent.bind("finder_wezterm_nvim_open", function(_, params)
    local raw = params and params.path or ""
    local b64 = params and params.path_b64 or ""

    if raw == "" and b64 ~= "" then
      local decoded = hs.base64.decode(b64)
      if not decoded then
        local normalized = tostring(b64):gsub("-", "+"):gsub("_", "/")
        local rem = #normalized % 4
        if rem > 0 then
          normalized = normalized .. string.rep("=", 4 - rem)
        end
        decoded = hs.base64.decode(normalized)
      end
      raw = decoded or ""
    end

    if raw == "" then
      hs.alert.show("finder_wezterm_nvim_open: missing path")
      return
    end
    self:openPaths({ raw })
  end)
end

function obj:bindHotkeys(mapping)
  local spec = {
    openSelection = hs.fnutils.partial(self.openFinderSelection, self),
  }
  hs.spoons.bindHotkeysToSpec(spec, mapping)
end

function obj:stop() end

return obj
