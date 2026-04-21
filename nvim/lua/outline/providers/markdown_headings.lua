local M = {
  name = "markdown_headings",
}

local function is_markdown_ft(ft)
  return ft == "markdown" or ft == "md" or ft == "mdx" or ft == "quarto" or ft == "rmd"
end

---@param bufnr integer
---@return boolean
function M.supports_buffer(bufnr)
  local ft = vim.api.nvim_get_option_value("filetype", { buf = bufnr })
  return is_markdown_ft(ft)
end

---@return outline.ProviderSymbol[]
local function parse_headings()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)

  local root = { children = {} }
  local levels = { [1] = root }

  for i, line in ipairs(lines) do
    local hashes, title = line:match("^(#+)%s+(.+)$")
    if hashes and title then
      local depth = math.min(#hashes, 6) + 1

      local parent
      for d = depth - 1, 1, -1 do
        if levels[d] then
          parent = levels[d].children
          break
        end
      end
      parent = parent or root.children

      local node = {
        kind = 15,
        name = title,
        selectionRange = {
          start = { character = 0, line = i - 1 },
          ["end"] = { character = 0, line = i - 1 },
        },
        range = {
          start = { character = 0, line = i - 1 },
          ["end"] = { character = 0, line = i - 1 },
        },
        children = {},
      }

      parent[#parent + 1] = node
      levels[depth] = node
      for d = depth + 1, 8 do
        levels[d] = nil
      end
    end
  end

  return root.children
end

---@param on_symbols fun(symbols?:outline.ProviderSymbol[], opts?:table)
---@param opts table
function M.request_symbols(on_symbols, opts)
  on_symbols(parse_headings(), opts)
end

return M
