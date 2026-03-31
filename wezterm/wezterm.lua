-- ══════════════════════════════════════════════════════════════════════
-- ~/.config/wezterm/wezterm.lua - Point d'entrée principal
-- ══════════════════════════════════════════════════════════════════════

local wezterm = require('wezterm')
local config = wezterm.config_builder()

config.key_map_preference = "Physical"
config.enable_kitty_keyboard = true

-- Import des modules de configuration
require('config.environment').apply(config)
require('config.session').apply(config)
require('config.appearance').apply(config)
require('config.tab_bar').apply(config)
require('config.domains').apply(config)
require('config.modal').apply(config)
require('config.status_bar').apply(config)
require('config.notifications').apply(config)
require('config.hyperlinks').apply(config)
require('config.mouse').apply(config)
require('keys').apply(config)
require('config.startup').apply()
require('plugins.resurrect').apply(config)

return config
