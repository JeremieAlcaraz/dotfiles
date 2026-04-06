local warned = {}
local JQ_BIN = nil

local function warn_once(key, message)
    if warned[key] then
        return
    end
    warned[key] = true
    print(message)
end

local function trim(s)
    local out = (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
    return out
end

local function shell_quote(s)
    local str = tostring(s or "")
    str = str:gsub("'", "'\\''")
    return "'" .. str .. "'"
end

local function state_dir()
    local xdg = os.getenv("XDG_STATE_HOME")
    if xdg ~= nil and xdg ~= "" then
        return xdg .. "/wm-switcher"
    end
    local home = os.getenv("HOME")
    if home == nil or home == "" then
        return nil
    end
    return home .. "/.local/state/wm-switcher"
end

local function snapshot_path()
    local dir = state_dir()
    if dir == nil then
        return nil
    end
    return dir .. "/paperwm-snapshot.json"
end

local function file_exists(path)
    if path == nil then
        return false
    end
    local f = io.open(path, "r")
    if f == nil then
        return false
    end
    f:close()
    return true
end

local function have_jq()
    if JQ_BIN ~= nil then
        return true
    end
    local f = io.popen("command -v jq 2>/dev/null")
    if f then
        local out = trim(f:read("*a"))
        f:close()
        if out ~= "" then
            JQ_BIN = out
            return true
        end
    end
    local fallback = "/opt/homebrew/bin/jq"
    if file_exists(fallback) then
        JQ_BIN = fallback
        return true
    end
    return false
end

local function read_lines(cmd)
    local f = io.popen(cmd)
    if not f then
        return {}
    end
    local out = f:read("*a") or ""
    f:close()
    local result = {}
    for line in out:gmatch("([^\n]+)") do
        local v = trim(line)
        if v ~= "" then
            table.insert(result, v)
        end
    end
    return result
end

local function read_string(cmd)
    local lines = read_lines(cmd)
    return lines[1]
end

local function snapshot_ok(path)
    if not file_exists(path) then
        warn_once("snapshot_missing", "[sketchybar][provider] paperwm snapshot missing; using empty provider output")
        return false
    end
    return true
end

local function snapshot_fresh(path)
    if not have_jq() then
        return true
    end
    local ts = read_string(shell_quote(JQ_BIN) .. " -r '.timestamp // 0' " .. shell_quote(path))
    local now = os.time()
    local n = tonumber(ts or "0") or 0
    if n <= 0 then
        return true
    end
    if (now - n) > 5 then
        warn_once("snapshot_stale", "[sketchybar][provider] paperwm snapshot stale (>5s)")
    end
    return true
end

local function run_json_query(expr)
    local path = snapshot_path()
    if path == nil then
        warn_once("state_dir_missing", "[sketchybar][provider] paperwm state dir unavailable")
        return nil
    end
    if not snapshot_ok(path) then
        return nil
    end
    snapshot_fresh(path)
    if not have_jq() then
        warn_once("jq_missing", "[sketchybar][provider] jq missing; paperwm provider disabled")
        return nil
    end
    local cmd = shell_quote(JQ_BIN) .. " -c " .. shell_quote(expr) .. " " .. shell_quote(path)
    return read_string(cmd)
end

function get_columns()
    local path = snapshot_path()
    if path == nil or not snapshot_ok(path) or not have_jq() then
        return {}
    end
    snapshot_fresh(path)
    local cmd = shell_quote(JQ_BIN) .. " -r 'if ((.ordered_columns // []) | length) > 0 then .ordered_columns[] else ((.windows_by_column // {}) | keys_unsorted | map(tonumber) | sort[]) end' " .. shell_quote(path)
    local rows = read_lines(cmd)
    local out = {}
    for _, row in ipairs(rows) do
        local id = tonumber(row)
        if id ~= nil then
            table.insert(out, id)
        end
    end
    if #out == 0 then
        local hasLegacy = read_string(shell_quote(JQ_BIN) .. " -r 'if (.active_space and (.windows_by_space[.active_space] | length) > 0) then \"1\" else \"\" end' " .. shell_quote(path))
        if trim(hasLegacy or "") == "1" then
            table.insert(out, 1)
        end
    end
    return out
end

function get_current_column()
    local json = run_json_query(".active_column // (if (.active_space and (.windows_by_space[.active_space] | length) > 0) then 1 else empty end)")
    if not json or json == "" then
        return nil
    end
    local current = tonumber(trim(json))
    if current == nil then
        return nil
    end
    local cols = get_columns()
    if #cols == 0 then
        return current
    end
    for _, id in ipairs(cols) do
        if tonumber(id) == current then
            return current
        end
    end
    return tonumber(cols[1])
end

function list_column_windows(column_id, callback)
    local id = tostring(column_id or "")
    local path = snapshot_path()
    if path == nil or not snapshot_ok(path) or not have_jq() then
        callback({})
        return
    end
    snapshot_fresh(path)
    local query = ". as $r | ((($r.windows_by_column[$col] // (if ($col == \"1\" and ($r.active_space != null)) then ($r.windows_by_space[$r.active_space] // []) else [] end)) | to_entries) | map({\"app-name\": .value, layout: (try ($r.column_layout_by_id[$col]) catch null), focused: ((.key + 1) == ((try ($r.focused_window_index_by_column[$col]) catch 0) | tonumber)), dominant: ((.key + 1) == ((try ($r.dominant_index_by_column[$col]) catch 0) | tonumber)), dominant_ratio: ((try ($r.dominant_ratio_by_column[$col]) catch 0) | tonumber)}))"
    local cmd = shell_quote(JQ_BIN) .. " -c --arg col " .. shell_quote(id) .. " " .. shell_quote(query) .. " " .. shell_quote(path)
    local json = read_string(cmd)
    if not json or json == "" then
        callback({})
        return
    end
    sbar.exec("echo " .. shell_quote(json), function(apps)
        if type(apps) ~= "table" then
            callback({})
            return
        end
        callback(apps)
    end)
end

function focus_column(column_id)
    local n = tonumber(column_id)
    if n == nil or n < 1 or n > 9 then
        return
    end
    local script = "local a=spoon and spoon.PaperWM and spoon.PaperWM.actions and spoon.PaperWM.actions:actions(); local f=a and a['focus_window_" .. tostring(n) .. "']; if type(f)=='function' then f() end"
    sbar.exec("hs -c " .. shell_quote(script))
end

-- Backward-compatible workspace API for existing shared UI paths.
function get_workspaces()
    local result = {}
    for _, id in ipairs(get_columns()) do
        table.insert(result, tostring(id))
    end
    return result
end

function get_current_workspace()
    local col = get_current_column()
    if col == nil then
        return nil
    end
    return tostring(col)
end

function get_monitors()
    return { "paperwm-main" }
end

function get_workspaces_on_monitor(_monitor)
    return get_workspaces()
end

function get_visible_workspace_on_monitor(_monitor)
    return get_current_workspace()
end

function is_workspace_selected(workspace)
    return tostring(workspace) == tostring(get_current_workspace())
end

function list_workspace_windows(workspace, callback)
    list_column_windows(workspace, callback)
end

function focus_workspace(workspace)
    focus_column(workspace)
end

-- ── Flat-window mode for sketchybar items ──────────────────────────
-- Each "unit" = one window (not one column).
-- Focus handles cross-screen teleport via Hammerspoon.

function get_ordered_windows()
    local json = run_json_query(".ordered_windows // []")
    if not json or json == "" then
        return {}
    end
    -- json is a jq array like [{"id":123,"app-name":"WezTerm","column":1,"screen":"...","focused":true},...]
    local decoded = sbar.exec -- can't use sbar.exec synchronously, parse manually
    if not have_jq() then
        return {}
    end
    local path = snapshot_path()
    if path == nil then return {} end
    local cmd = shell_quote(JQ_BIN) .. " -r '.ordered_windows[] | [(.id),(.\"app-name\"),(.column),(.screen),(.focused)] | @tsv' " .. shell_quote(path)
    local f = io.popen(cmd)
    if not f then return {} end
    local raw = f:read("*a") or ""
    f:close()
    local lines = {}
    for line in raw:gmatch("([^\n]+)") do
        local v = trim(line)
        if v ~= "" then table.insert(lines, v) end
    end
    local result = {}
    for _, line in ipairs(lines) do
        -- TSV: id\tapp-name\tcolumn\tscreen\tfocused
        local fields = {}
        for field in line:gmatch("([^\t]+)") do
            table.insert(fields, field)
        end
        if #fields >= 5 then
            local wid = tonumber(fields[1])
            if wid then
                table.insert(result, {
                    id = wid,
                    ["app-name"] = fields[2],
                    column = tonumber(fields[3]),
                    screen = fields[4],
                    focused = fields[5] == "true",
                })
            end
        end
    end
    return result
end

function get_focused_window_id()
    -- Use Hammerspoon directly to get the real focused window ID
    -- (the snapshot's focused field can lag or be wrong for PaperWM)
    local cmd = "hs -c 'local w=hs.window.focusedWindow(); print(w and tostring(w:id()) or \"\")' 2>/dev/null"
    local f = io.popen(cmd)
    if not f then return nil end
    local out = trim(f:read("*a") or "")
    f:close()
    if out == "" or out == "nil" then return nil end
    return tonumber(out)
end

function focus_window_by_id(window_id)
    local wid = tostring(window_id or "")
    if wid == "" then return end
    -- Ask Hammerspoon to focus this window by ID.
    -- hs.window.get(id) returns the window; :screen() gives its screen;
    -- if different from focused screen, move mouse there first.
    local script = [[
        local wid = tonumber("]] .. wid .. [[")
        if not wid then return end
        local w = hs.window.get(wid)
        if not w then return end
        local focused = hs.window.focusedWindow()
        local targetScreen = w:screen()
        local focusedScreen = focused and focused:screen() or nil
        if targetScreen and focusedScreen and targetScreen:id() ~= focusedScreen:id() then
            local pt = hs.geometry.point(targetScreen:frame().x + targetScreen:frame().w/2, targetScreen:frame().y + targetScreen:frame().h/2)
            hs.mouse.absolutePosition(pt)
        end
        w:focus()
    ]]
    sbar.exec("hs -c " .. shell_quote(script))
end

