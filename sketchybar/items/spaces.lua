local colors = require("colors")
local icons = require("icons")
local settings = require("settings")
local app_icons = require("helpers.app_icons")

local spaces = {}

local function provider_fn(name)
    local fn = _G[name]
    if type(fn) == "function" then
        return fn
    end
    return nil
end

local function safe_workspaces()
    local fn = provider_fn("get_workspaces")
    if fn == nil then
        return {}
    end
    return fn() or {}
end

local function safe_current_workspace()
    local fn = provider_fn("get_current_workspace")
    if fn == nil then
        return nil
    end
    return fn()
end

local function provider_list_workspace_windows(workspace, callback)
    local fn = provider_fn("list_workspace_windows")
    if fn ~= nil then
        fn(workspace, callback)
        return
    end
    callback({})
end

local function provider_focus_workspace(workspace)
    local fn = provider_fn("focus_workspace")
    if fn ~= nil then
        fn(workspace)
    end
end

local function safe_columns()
    local fn = provider_fn("get_columns")
    if fn == nil then
        return {}
    end
    return fn() or {}
end

local function safe_current_column()
    local fn = provider_fn("get_current_column")
    if fn == nil then
        return nil
    end
    return fn()
end

local function provider_list_column_windows(column, callback)
    local fn = provider_fn("list_column_windows")
    if fn ~= nil then
        fn(column, callback)
        return
    end
    callback({})
end

local function provider_focus_column(column)
    local fn = provider_fn("focus_column")
    if fn ~= nil then
        fn(column)
    end
end

local function build_icon_line(apps)
	local layout = nil
	local dominant_ratio = 0
	local dominant_icon = nil
	local icon_line = ""
	local icons_list = {}
	local no_app = true
	for _, app in ipairs(apps or {}) do
		no_app = false
		local app_name = app["app-name"]
		layout = layout or app.layout
		dominant_ratio = tonumber(app.dominant_ratio or dominant_ratio or 0)
		local lookup = app_icons[app_name]
		local icon = ((lookup == nil) and app_icons["default"] or lookup)
		table.insert(icons_list, icon)
		if app.dominant then
			dominant_icon = icon
		end
	end
	if no_app then
		icon_line = " —"
	elseif dominant_icon ~= nil and dominant_ratio >= 0.9 then
		icon_line = dominant_icon
	else
		local app_count = #(apps or {})
		local separator = " "
		if app_count > 1 then
			if layout == "vertical" then
				separator = " | "
			elseif layout == "horizontal" then
				separator = " -- "
			end
		end
		icon_line = table.concat(icons_list, separator)
	end
	return icon_line
end

local max_workspaces = 9
local render_mode = "workspaces"
local units = safe_workspaces()
local current_unit = safe_current_workspace()
local unit_metadata = {} -- stores per-unit metadata (window_id, screen, etc.)

-- ── Flat-window mode: each item = one window ──
local fn_ordered = provider_fn("get_ordered_windows")
local fn_focused_id = provider_fn("get_focused_window_id")
if fn_ordered and fn_focused_id then
    local wins = fn_ordered()
    if type(wins) == "table" and #wins > 0 then
        render_mode = "windows"
        units = {}
        unit_metadata = {}
        current_unit = nil
        local focused_id = fn_focused_id()
        for _, w in ipairs(wins) do
            local key = tostring(w.id)
            table.insert(units, key)
            unit_metadata[key] = {
                id = w.id,
                ["app-name"] = w["app-name"],
                column = w.column,
                screen = w.screen or "",
                focused = w.focused,
            }
            if w.focused or w.id == focused_id then
                current_unit = key
            end
        end
    end
end

if render_mode == "workspaces" then
    local columns = safe_columns()
    if #columns > 0 then
        render_mode = "columns"
        units = {}
        for _, c in ipairs(columns) do
            table.insert(units, tostring(c))
        end
        current_unit = tostring(safe_current_column() or "")
    end
end

-- AeroSpace can be unavailable for a short window during login.
-- If we render with an empty unit list, no space items are created and
-- the bar can stay visually broken until a manual reload.
-- Fallback to static units so the bar remains usable, then runtime events
-- (aerospace_workspace_change / aerospace_focus_change) will keep it in sync.
if render_mode == "workspaces" and #units == 0 then
    units = { "1", "2", "3", "4", "5", "6" }
    if current_unit == nil or current_unit == "" then
        current_unit = "1"
    end
end

if #units > max_workspaces then
    for i = max_workspaces + 1, #units do
        units[i] = nil
    end
end
local unit_index = {}
for i, unit in ipairs(units) do
    unit_index[unit] = i
end
local display_units = {}
if render_mode == "windows" then
    -- PaperWM: garder l'ordre gauche-droite (col 1, 2, 3...)
    for i, unit in ipairs(units) do
        display_units[#display_units + 1] = unit
    end
else
    -- AeroSpace: inverser pour le rendu barre (right-to-left)
    for i = #units, 1, -1 do
        display_units[#display_units + 1] = units[i]
    end
end
local unit_by_item = {}
local function split(str, sep)
    local result = {}
    local regex = ("([^%s]+)"):format(sep)
    for each in str:gmatch(regex) do
        table.insert(result, each)
    end
    return result
end

for i, unit in ipairs(display_units) do
    local selected = tostring(unit) == tostring(current_unit)
    local order = unit_index[unit] or i
    unit_by_item[i] = unit
    local icon_string = unit
    local icon_padding_left = settings.items.padding.left
    local icon_padding_right = settings.items.padding.left / 2
    local icon_drawing = "on"
    local label_padding_left = 0
    local label_padding_right = settings.items.padding.right
    local item_padding_left = 1
    local item_padding_right = 1
    if render_mode == "windows" then
        icon_string = ""
        icon_padding_left = 0
        icon_padding_right = 0
        icon_drawing = "off"
        label_padding_left = 6
        label_padding_right = 6
        item_padding_left = 0
        item_padding_right = 0
    elseif render_mode == "columns" then
        icon_string = ""
        icon_padding_left = 0
        icon_padding_right = 0
        icon_drawing = "off"
        label_padding_left = 4
        label_padding_right = 4
        item_padding_left = 1
        item_padding_right = 1
    end
    local space_opts = {
        position = "q",
        icon = {
            font = {
                family = settings.font.numbers
            },
            string = icon_string,
            drawing = icon_drawing,
            padding_left = icon_padding_left,
            padding_right = icon_padding_right,
            color = settings.items.default_color(order),
            highlight_color = settings.items.highlight_color(order),
            highlight = selected
        },
        label = {
            padding_left = label_padding_left,
            padding_right = label_padding_right,
            color = settings.items.default_color(order),
            highlight_color = settings.items.highlight_color(order),
            font = settings.icons,
            y_offset = render_mode == "windows" and 0 or -1,
            highlight = selected
        },
        padding_right = item_padding_right,
        padding_left = item_padding_left,
        background = {
            color = settings.items.colors.background,
            border_width = 1,
            height = settings.items.height,
            corner_radius = settings.items.corner_radius,
            border_color = selected and settings.items.highlight_color(order) or settings.items.default_color(order)
        },
        popup = {
            background = {
                border_width = 5,
                border_color = colors.black
            }
        }
    }
    if render_mode == "windows" then
        space_opts.width = 30
    end
    local space = sbar.add("item", "item." .. i, space_opts)

    spaces[i] = space

    -- Define the icons for open apps on each space initially
    if render_mode == "windows" then
        -- Each unit is a single window; show its app icon directly
        local meta = unit_metadata[unit]
        local app_name = meta and meta["app-name"] or ""
        local lookup = app_icons[app_name]
        local icon_line = ((lookup == nil) and app_icons["default"] or lookup)
        sbar.animate("tanh", 10, function()
            space:set({
                label = icon_line
            })
        end)
    else
        local list_windows = provider_list_workspace_windows
        if render_mode == "columns" then
            list_windows = provider_list_column_windows
        end
        list_windows(unit, function(apps)
            local icon_line = build_icon_line(apps)
            sbar.animate("tanh", 10, function()
                space:set({
                    label = icon_line
                })
            end)
        end)
    end

    -- Padding space between each item
    sbar.add("item", "item." .. i .. "padding", {
        position = "q",
        script = "",
        width = settings.items.gap
    })

    -- Item popup
    local space_popup = sbar.add("item", {
        position = "popup." .. space.name,
        padding_left = 5,
        padding_right = 0,
        background = {
            drawing = true,
            image = {
                corner_radius = 9,
                scale = 0.2
            }
        }
    })

    space:subscribe("aerospace_workspace_change", function(env)
        local selected = env.FOCUSED_WORKSPACE == unit
        space:set({
            icon = {
                highlight = selected
            },
            label = {
                highlight = selected
            },
            background = {
                border_color = selected and settings.items.highlight_color(order) or settings.items.default_color(order)
            }
        })

    end)

    space:subscribe("mouse.clicked", function(env)
        local SID = split(env.NAME, ".")[2]
        local unit_name = unit_by_item[tonumber(SID)]
        if env.BUTTON == "other" then
            space_popup:set({
                background = {
                    image = "item." .. SID
                }
            })
            space:set({
                popup = {
                    drawing = "toggle"
                }
            })
        else
            if render_mode == "windows" then
                provider_fn("focus_window_by_id")(unit_name)
            elseif render_mode == "columns" then
                provider_focus_column(unit_name)
            else
                provider_focus_workspace(unit_name)
            end
        end
    end)

    space:subscribe("mouse.exited", function(_)
        space:set({
            popup = {
                drawing = false
            }
        })
    end)
end

local space_window_observer = sbar.add("item", {
    position = "q",
    drawing = false,
    updates = true
})

-- Handles the small icon indicator for spaces / menus changes
local spaces_indicator = sbar.add("item", {
    position = "q",
    padding_left = -3,
    padding_right = 0,
    icon = {
        padding_left = 8,
        padding_right = 9,
        color = colors.grey,
        string = icons.switch.on
    },
    label = {
        width = 0,
        padding_left = 0,
        padding_right = 8,
        string = "Spaces",
        color = colors.bg1
    },
    background = {
        color = colors.with_alpha(colors.grey, 0.0),
        border_color = colors.with_alpha(colors.bg1, 0.0)
    }
})

-- Event handles

-- In windows mode, update highlights in-place instead of full reload.
local function update_windows_focus()
    local fn_focused_id = provider_fn("get_focused_window_id")
    if not fn_focused_id then return end
    local focused_id = fn_focused_id()
    local focused_key = focused_id and tostring(focused_id) or nil
    for i, unit in ipairs(display_units) do
        local selected = (unit == focused_key)
        local order = unit_index[unit] or i
        local meta = unit_metadata[unit]
        local app_name = meta and meta["app-name"] or ""
        local lookup = app_icons[app_name]
        local icon_line = ((lookup == nil) and app_icons["default"] or lookup)
        spaces[i]:set({
            label = {
                highlight = selected,
                string = icon_line,
            },
            background = {
                border_color = selected and settings.items.highlight_color(order) or settings.items.default_color(order),
            },
        })
    end
end

-- Debounced reload for window list changes (windows added/removed)
local windows_reload_timer = nil
local function debounced_windows_reload()
    if windows_reload_timer then
        windows_reload_timer:stop()
        windows_reload_timer = nil
    end
    -- Use sbar.add to create a one-shot timer
    sbar.exec("sleep 0.3 && /opt/homebrew/bin/sketchybar --reload")
end

space_window_observer:subscribe("space_windows_change", function(env)
    if render_mode == "windows" then
        debounced_windows_reload()
        return
    end
    for i, unit in ipairs(display_units) do
        local list_windows = provider_list_workspace_windows
        if render_mode == "columns" then
            list_windows = provider_list_column_windows
        end
        list_windows(unit, function(apps)
            local icon_line = build_icon_line(apps)
            sbar.animate("tanh", 10, function()
                spaces[i]:set({
                    label = icon_line
                })
            end)
        end)
    end
end)

space_window_observer:subscribe("aerospace_focus_change", function(env)
    if render_mode == "windows" then
        update_windows_focus()
        return
    end
    for i, unit in ipairs(display_units) do
        local list_windows = provider_list_workspace_windows
        if render_mode == "columns" then
            list_windows = provider_list_column_windows
        end
        list_windows(unit, function(apps)
            local icon_line = build_icon_line(apps)
            sbar.animate("tanh", 10, function()
                spaces[i]:set({
                    label = icon_line
                })
            end)
        end)
    end
end)

spaces_indicator:subscribe("swap_menus_and_spaces", function(env)
    local currently_on = spaces_indicator:query().icon.value == icons.switch.on
    spaces_indicator:set({
        icon = currently_on and icons.switch.off or icons.switch.on
    })
end)

spaces_indicator:subscribe("mouse.entered", function(env)
    sbar.animate("tanh", 30, function()
        spaces_indicator:set({
            background = {
                color = {
                    alpha = 1.0
                },
                border_color = {
                    alpha = 1.0
                }
            },
            icon = {
                color = colors.bg1
            },
            label = {
                width = "dynamic"
            }
        })
    end)
end)

spaces_indicator:subscribe("mouse.exited", function(env)
    sbar.animate("tanh", 30, function()
        spaces_indicator:set({
            background = {
                color = {
                    alpha = 0.0
                },
                border_color = {
                    alpha = 0.0
                }
            },
            icon = {
                color = colors.grey
            },
            label = {
                width = 0
            }
        })
    end)
end)

spaces_indicator:subscribe("mouse.clicked", function(env)
    sbar.trigger("swap_menus_and_spaces")
end)
