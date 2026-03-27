-- ~/.config/nvim/lua/plugins/codecompanion.lua
return {
  "olimorris/codecompanion.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim",
    "nvim-treesitter/nvim-treesitter",
  },
  keys = {
    { "<leader>av", "<cmd>CodeCompanionChat Toggle<CR>", desc = "Companion Chat" },
    { "<leader>ay", "<cmd>CodeCompanion<CR>", desc = "Companion Inline", mode = "v" },
    { "<leader>at", "<cmd>CodeCompanionActions<CR>", desc = "Companion Actions" },
  },

  config = function()
    -- Récupération des clés API via macOS Keychain (pas de Touch ID)
    local openai_key = vim.fn.system("security find-generic-password -s 'openai-api-key' -w"):gsub("%s+", "")
    local zai_key = vim.fn.system("security find-generic-password -s 'zai-api-key' -w"):gsub("%s+", "")

    require("codecompanion").setup({
      adapters = {
        http = {
          openai = function()
            return require("codecompanion.adapters").extend("openai", {
              env = { api_key = openai_key },
              schema = { model = { default = "gpt-4o-mini" } },
            })
          end,
          zai = function()
            return require("codecompanion.adapters").extend("openai", {
              name = "zai",
              formatted_name = "Z.AI (GLM)",
              url = "https://api.z.ai/api/coding/paas/v4/chat/completions",
              env = {
                api_key = zai_key,
              },
              schema = {
                model = {
                  default = "glm-5.1",
                  choices = {
                    ["glm-5.1"] = { opts = { can_reason = true } },
                    ["glm-5"] = { opts = { can_reason = true } },
                    ["glm-5-turbo"] = { opts = { can_reason = true } },
                    ["glm-4.7"] = { opts = { can_reason = true } },
                    ["glm-4.6"] = {},
                    ["glm-4.5"] = {},
                  },
                },
              },
            })
          end,
        },
      },
      strategies = {
        chat = { adapter = "openai" },
        inline = { adapter = "openai" },
        agent = { adapter = "openai" },
      },
    })
  end,
}
