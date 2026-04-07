-- Keymap et commande pour le toggle de thème
-- La config catppuccin est dans lua/plugins/themes/nyanvim.lua
-- Les 3 thèmes sont définis dans lua/utils/theme.lua
return {
  {
    "folke/which-key.nvim",
    optional = true,
    opts = {
      spec = {
        {
          "<leader>ut",
          function()
            require("utils.theme").toggle()
          end,
          desc = "Toggle Theme",
          icon = { icon = "🎨", color = "yellow" },
        },
      },
    },
  },
  {
    "LazyVim/LazyVim",
    opts = function()
      require("utils.theme").register_command()
    end,
  },
}
