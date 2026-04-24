local function load_chromium_bookmarks()
  local path = vim.fn.expand("~/Library/Application Support/Chromium/Profile 2/Bookmarks")
  if vim.fn.filereadable(path) ~= 1 then
    vim.notify("browse.nvim: Chromium bookmarks file not found: " .. path, vim.log.levels.WARN)
    return {}
  end

  local ok_read, lines = pcall(vim.fn.readfile, path)
  if not ok_read then
    vim.notify("browse.nvim: Failed to read Chromium bookmarks", vim.log.levels.WARN)
    return {}
  end

  local ok_json, data = pcall(vim.fn.json_decode, table.concat(lines, "\n"))
  if not ok_json or type(data) ~= "table" then
    vim.notify("browse.nvim: Failed to parse Chromium bookmarks JSON", vim.log.levels.WARN)
    return {}
  end

  local grouped = {}

  local function add(folder, title, url)
    if type(url) ~= "string" or not url:match("^https?://") then
      return
    end

    folder = (folder == "" and "Chromium") or folder
    grouped[folder] = grouped[folder] or { name = folder }

    local base_key = (title and title ~= "") and title or url
    local key = base_key
    local i = 2
    while grouped[folder][key] ~= nil do
      key = string.format("%s (%d)", base_key, i)
      i = i + 1
    end
    grouped[folder][key] = url
  end

  local function walk_folder(folder, prefix)
    if type(folder) ~= "table" or type(folder.children) ~= "table" then
      return
    end

    for _, item in ipairs(folder.children) do
      if item.type == "url" then
        add(prefix, item.name, item.url)
      elseif item.type == "folder" then
        local name = item.name or "Folder"
        local next_prefix = (prefix == "") and name or (prefix .. " / " .. name)
        walk_folder(item, next_prefix)
      end
    end
  end

  if type(data.roots) == "table" then
    for root_name, root in pairs(data.roots) do
      if type(root) == "table" and type(root.children) == "table" then
        local prefix = (root_name == "bookmark_bar") and "" or root_name
        walk_folder(root, prefix)
      end
    end
  end

  return grouped
end

return {
  {
    url = "http://host.tailnet.example:3000/jeremiealcaraz/browse.nvim.git",
    name = "browse.nvim",
    cmd = { "Browse" },
    dependencies = {
      "nvim-telescope/telescope.nvim",
      "nvim-lua/plenary.nvim",
    },
    keys = {
      {
        "<leader>tw",
        "<cmd>Browse bookmarks_manual<cr>",
        desc = "Browse: Chromium bookmarks",
      },
      {
        "<leader>tW",
        function()
          require("browse").browse()
        end,
        desc = "Browse: menu web/docs/bookmarks",
      },
      {
        "<leader>tI",
        "<cmd>Browse input<cr>",
        desc = "Browse: web search",
      },
      {
        "<leader>tD",
        "<cmd>Browse devdocs_ft<cr>",
        desc = "Browse: DevDocs (filetype)",
      },
      {
        "<leader>tM",
        "<cmd>Browse mdn_ft<cr>",
        desc = "Browse: MDN (filetype)",
      },
    },
    opts = function()
      return {
        provider = "duckduckgo",
        -- Load Chromium bookmarks directly and expose them as manual bookmarks.
        bookmarks = load_chromium_bookmarks(),
        browser_bookmarks = {
          enabled = false,
        },
        bookmark_picker = {
          show_nested = false,
        },
        create_commands = true,
      }
    end,
  },
}
