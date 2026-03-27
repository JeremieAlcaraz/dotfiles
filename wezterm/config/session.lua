-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/config/session.lua
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require('wezterm')
local M = {}

function M.apply(config)
  -- Lancer tmux par défaut à l’ouverture de toute fenêtre/onglet WezTerm
  config.default_prog = {
    '/usr/bin/env',
    'tmux',
    'new-session',
    '-A',
    '-s',
    'wezterm',
  }
end

return M
