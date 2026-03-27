-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/status_bar.lua
-- Status: modal à gauche, dossier (cwd) à droite, alerte onglets à droite
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")
local M = {}

local PALETTE = {
	bar_bg = "#303446",
	folder_icon_bg = "#f4b8e4",
	folder_icon_fg = "#232634",
	folder_text_bg = "#626880",
	folder_text_fg = "#c6d0f5",
	limit_bg = "#e78284",
	limit_fg = "#232634",
}

local LEFT_SEP = ""
local RIGHT_SEP = " "
local MID_SEP = " █"
local FOLDER_ICON = ""

local function basename(path)
	if not path or path == "" then
		return "~"
	end
	local clean = path:gsub("/+$", "")
	local name = clean:match("([^/]+)$")
	return name or clean
end

local function normalize_cwd(path)
	if not path or path == "" then
		return "~"
	end
	local home = wezterm.home_dir or ""
	if home ~= "" and path:sub(1, #home) == home then
		path = "~" .. path:sub(#home + 1)
	end
	return path
end

local function cwd_name_from_pane(pane)
	local cwd_uri = pane:get_current_working_dir()
	if not cwd_uri then
		return "~"
	end

	local path = cwd_uri.file_path
	if (not path or path == "") and type(cwd_uri) == "string" then
		path = cwd_uri:gsub("^file://[^/]*", "")
	end

	return basename(normalize_cwd(path))
end

local function smart_name_from_pane(pane)
	if not pane then
		return "~"
	end

	local user_vars = pane:get_user_vars() or {}
	local smart = user_vars.WEZTERM_TAB_TITLE
	if smart and smart ~= "" then
		return smart
	end

	return cwd_name_from_pane(pane)
end

local function render_folder_badge(name)
	return wezterm.format({
		{ Background = { Color = PALETTE.bar_bg } },
		{ Foreground = { Color = PALETTE.folder_icon_bg } },
		{ Text = LEFT_SEP },
		{ Background = { Color = PALETTE.folder_icon_bg } },
		{ Foreground = { Color = PALETTE.folder_icon_fg } },
		{ Text = " " .. FOLDER_ICON .. " " },
		{ Background = { Color = PALETTE.folder_icon_bg } },
		{ Foreground = { Color = PALETTE.folder_text_bg } },
		{ Text = MID_SEP },
		{ Background = { Color = PALETTE.folder_text_bg } },
		{ Foreground = { Color = PALETTE.folder_text_fg } },
		{ Text = " " .. name .. " " },
		{ Background = { Color = PALETTE.bar_bg } },
		{ Foreground = { Color = PALETTE.folder_text_bg } },
		{ Text = RIGHT_SEP },
	})
end

local function render_limit_badge(text)
	return wezterm.format({
		{ Background = { Color = PALETTE.bar_bg } },
		{ Foreground = { Color = PALETTE.limit_bg } },
		{ Text = LEFT_SEP },
		{ Background = { Color = PALETTE.limit_bg } },
		{ Foreground = { Color = PALETTE.limit_fg } },
		{ Attribute = { Intensity = "Bold" } },
		{ Text = " " .. text .. " " },
		{ Background = { Color = PALETTE.bar_bg } },
		{ Foreground = { Color = PALETTE.limit_bg } },
		{ Text = RIGHT_SEP },
	})
end

function M.apply(_config)
	local modal = require("config.modal")
	local tab_limit = require("config.tab_limit")
	local notifications = require("config.notifications")

	wezterm.on("update-status", function(window, pane)
		notifications.on_update_status(window, pane)
		local mode_badge = modal.current_badge(window) or ""
		window:set_left_status(mode_badge)

		local folder_name = smart_name_from_pane(pane)
		local folder_badge = render_folder_badge(folder_name)
		local limit_text = tab_limit.get_banner_text()
		if limit_text then
			window:set_right_status(folder_badge .. render_limit_badge(limit_text))
			return
		end
		window:set_right_status(folder_badge)
	end)
end

return M
