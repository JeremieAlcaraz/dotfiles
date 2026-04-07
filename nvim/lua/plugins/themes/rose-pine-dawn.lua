-- Theme 3/3 : Rosé Pine Dawn (clair)
-- Activé via <leader>ut ou :ThemeToggle
-- Inspiré de la config NyanVim (_inspiration/_nvim-nyanvim/lua/plugins/themes/rosepine.lua)
return {
  {
    "rose-pine/neovim",
    name = "rose-pine",
    lazy = false, -- Charger immédiatement pour éviter "Plugin not found"
    opts = {
      variant = "dawn",
      dark_variant = "main",
      dim_inactive_windows = false,
      extend_background_behind_borders = true,
      highlight_groups = {
        -- Syntax styles
        ["@type"] = { bold = true },
        ["@variable"] = { italic = false },
        ["@keyword"] = { italic = true },
        ["@keyword.conditional"] = { italic = true },
        ["@keyword.repeat"] = { italic = true },
        ["@function"] = { italic = true },
        ["@function.method.call"] = { italic = true },
        ["@markup.raw"] = { fg = "gold", bg = "surface" },
        -- Floats & popups
        NormalFloat = { bg = "base" },
        Float = { bg = "base" },
        Pmenu = { bg = "base" },
        FloatBorder = { fg = "highlight_high", bg = "base" },
        -- Buffer end
        EndOfBuffer = { fg = "base", bg = "base" },
        -- Notifications
        NotifyERRORBorder = { bg = "base" },
        NotifyWARNBorder = { bg = "base" },
        NotifyINFOBorder = { bg = "base" },
        NotifyDEBUGBorder = { bg = "base" },
        NotifyTRACEBorder = { bg = "base" },
        -- Telescope
        TelescopeBorder = { fg = "overlay", bg = "overlay" },
        TelescopeNormal = { fg = "subtle", bg = "overlay" },
        TelescopeSelection = { fg = "text", bg = "highlight_med" },
        TelescopeSelectionCaret = { fg = "love", bg = "highlight_med" },
        TelescopeMultiSelection = { fg = "text", bg = "highlight_high" },
        TelescopeTitle = { fg = "base", bg = "love" },
        TelescopePromptTitle = { fg = "base", bg = "pine" },
        TelescopePreviewTitle = { fg = "base", bg = "iris" },
        TelescopePromptNormal = { fg = "text", bg = "surface" },
        TelescopePromptBorder = { fg = "surface", bg = "surface" },
        -- Context & misc
        TreeSitterContext = { bg = "highlight_low" },
        LeapBackdrop = { link = "Comment" },
        MiniIndentscopeSymbol = { fg = "foam" },
        MiniIndentscopeSymbolOff = { fg = "foam" },
      },
    },
  },
}
