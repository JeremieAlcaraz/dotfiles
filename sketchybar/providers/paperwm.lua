-- PaperWM provider stub.
-- It intentionally exposes the same globals used by items/spaces.lua
-- but returns safe empty/default values until a real backend is implemented.

local warned = false
local function warn_once()
    if warned then
        return
    end
    warned = true
    print("[sketchybar][provider] paperwm stub active: workspace integration not implemented yet")
end

function get_workspaces()
    warn_once()
    return {}
end

function get_current_workspace()
    return nil
end

function get_monitors()
    return {}
end

function get_workspaces_on_monitor(_monitor)
    return {}
end

function get_visible_workspace_on_monitor(_monitor)
    return nil
end

function is_workspace_selected(_workspace)
    return false
end

function list_workspace_windows(_workspace, callback)
    warn_once()
    if type(callback) == "function" then
        callback({})
    end
end

function focus_workspace(_workspace)
    warn_once()
end
