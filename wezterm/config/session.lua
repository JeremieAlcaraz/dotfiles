-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/session.lua
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require('wezterm')
local M = {}

function M.apply(config)
  -- Auto-start tmux désactivé.
  -- Pour réactiver:
  -- config.default_prog = {
  --   '/usr/bin/env',
  --   'tmux',
  --   'new-session',
  --   '-A',
  --   '-s',
  --   'wezterm',
  -- }
end

return M
