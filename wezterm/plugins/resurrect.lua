-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/plugins/resurrect.lua
-- Plugin: resurrect.wezterm — save/restore workspace state
-- https://github.com/MLFlexer/resurrect.wezterm
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require("wezterm")

local M = {}

M.resurrect = wezterm.plugin.require("https://github.com/MLFlexer/resurrect.wezterm")

function M.apply(config)
  -- Plugin loaded — keybindings are in keys/resurrect.lua
  -- Periodic save and events are configured here

  M.resurrect.state_manager.periodic_save({
    interval_seconds = 900, -- every 15 minutes
    save_workspaces = true,
    save_windows = true,
    save_tabs = true,
  })
end

return M
