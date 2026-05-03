-- ~/.config/nvim/lua/plugins/which-key-custom.lua
-- Créez ce nouveau fichier pour configurer l'icône
return {
  "folke/which-key.nvim",
  opts = {
    spec = {
      mode = { "n", "v" },
      { "<leader>a", group = "ai", icon = { icon = "󱚡", color = "yellow" } },
      { "<leader>ac", group = "avante", icon = { icon = "󰭻", color = "cyan" } },
      { "<leader>ap", group = "pi", icon = { icon = "󰭻", color = "orange" } },
      { "<leader>av", group = "companion", icon = { icon = "󰚩", color = "purple" } },
      { "<leader>t", group = "telescope", icon = { icon = "󰭎", color = "purple" } },
      { "<leader>tW", group = "web", icon = { icon = "󰖟", color = "blue" } },
    },
  },
}
