-- ~/.config/nvim/lua/telescope/pickers/links.lua
-- Picker : liste les liens du buffer courant et les ouvre dans le browser par défaut

local M = {}
local pickers = require("telescope.pickers")
local finders = require("telescope.finders")
local conf = require("telescope.config").values
local actions = require("telescope.actions")
local action_state = require("telescope.actions.state")
local previewers = require("telescope.previewers")

-- ─── EXTRACTION DES LIENS ─────────────────────────────────────────────────────
local function extract_links()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local links = {}

  local seen = {}
  for lnum, line in ipairs(lines) do
    for url in line:gmatch("https?://[%w%.%-%_%~%:%/%?%#%@%!%$%&%'%*%+%,%;%=]+") do
      if not seen[url] then
        seen[url] = true
        table.insert(links, {
          url = url,
          lnum = lnum,
          display = string.format("%4d  %s", lnum, url),
        })
      end
    end
  end

  return links
end

-- ─── PREVIEWER ────────────────────────────────────────────────────────────────
local function link_previewer()
  return previewers.new_buffer_previewer({
    title = "URL",
    define_preview = function(self, entry)
      vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, {
        entry.url,
        "",
        "↵  Ouvrir dans le browser",
        "⌃y  Copier l'URL",
      })
    end,
  })
end

-- ─── OUVRIR UN LIEN ───────────────────────────────────────────────────────────
local function open_url(url)
  vim.fn.jobstart({ "open", url }, { detach = true })
end

-- ─── PICKER PRINCIPAL ─────────────────────────────────────────────────────────
function M.open_picker()
  local links = extract_links()

  if #links == 0 then
    vim.notify("Aucun lien trouvé dans le buffer", vim.log.levels.INFO)
    return
  end

  pickers
    .new({}, {
      prompt_title = " Links",
      finder = finders.new_table({
        results = links,
        entry_maker = function(entry)
          return {
            value = entry.url,
            display = entry.display,
            ordinal = entry.url,
            url = entry.url,
            lnum = entry.lnum,
          }
        end,
      }),
      sorter = conf.generic_sorter({}),
      previewer = link_previewer(),
      attach_mappings = function(prompt_bufnr, map)
        -- Entrée : ouvrir dans le browser
        actions.select_default:replace(function()
          local selection = action_state.get_selected_entry()
          actions.close(prompt_bufnr)
          if selection then
            open_url(selection.url)
          end
        end)

        -- Ctrl+Y : copier l'URL
        map("i", "<C-y>", function()
          local selection = action_state.get_selected_entry()
          if selection then
            vim.fn.setreg("+", selection.url)
            vim.notify("Copié : " .. selection.url, vim.log.levels.INFO)
          end
        end)

        return true
      end,
    })
    :find()
end

-- ─── KEYMAP ───────────────────────────────────────────────────────────────────
function M.get_keymap()
  return {
    "<leader>tl",
    M.open_picker,
    desc = " Links picker",
  }
end

return M
