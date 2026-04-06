local M = {}

M.pending_action = nil

local function split_lines(text)
  if text == "" then
    return { "" }
  end
  return vim.split(text, "\n", { plain = true })
end

local function get_range_text(buf, s_row, s_col, e_row, e_col)
  local lines = vim.api.nvim_buf_get_text(buf, s_row, s_col, e_row, e_col, {})
  return table.concat(lines, "\n")
end

local function replace_range_text(buf, s_row, s_col, e_row, e_col, replacement)
  vim.api.nvim_buf_set_text(buf, s_row, s_col, e_row, e_col, split_lines(replacement))
end

local function clamp_col(buf, row, col)
  local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
  return math.max(0, math.min(col, #line))
end

local function apply_action_to_marks(action, start_mark, end_mark)
  local buf = 0
  local start_pos = vim.api.nvim_buf_get_mark(buf, start_mark)
  local end_pos = vim.api.nvim_buf_get_mark(buf, end_mark)

  local s_row, s_col = start_pos[1] - 1, start_pos[2]
  local e_row, e_col = end_pos[1] - 1, end_pos[2] + 1

  s_col = clamp_col(buf, s_row, s_col)
  e_col = clamp_col(buf, e_row, e_col)

  local original = get_range_text(buf, s_row, s_col, e_row, e_col)
  local updated = action(original)
  if not updated then
    return
  end

  replace_range_text(buf, s_row, s_col, e_row, e_col, updated)
end

function M.operator(_)
  local action = M.pending_action
  M.pending_action = nil
  if not action then
    return
  end

  apply_action_to_marks(action, "[", "]")
end

local function start_operator(action)
  M.pending_action = action
  vim.go.operatorfunc = "v:lua.require'config.notes_mode'.operator"
  return "g@"
end

local function set_buffer_mode(enabled)
  vim.b.notes_mode = enabled
end

local function notify_mode(enabled)
  vim.notify(enabled and "NOTES mode: ON" or "NOTES mode: OFF", vim.log.levels.INFO)
end

local function map_buffer_keys(buf)
  local map_opts = { buffer = buf, silent = true }

  vim.keymap.set("n", "s", function()
    return start_operator(function(text)
      return "~~" .. text .. "~~"
    end)
  end, vim.tbl_extend("force", map_opts, { expr = true, desc = "Notes: strikethrough (operator)" }))

  vim.keymap.set("n", "b", function()
    return start_operator(function(text)
      return "**" .. text .. "**"
    end)
  end, vim.tbl_extend("force", map_opts, { expr = true, desc = "Notes: bold (operator)" }))

  vim.keymap.set("n", "l", function()
    return start_operator(function(text)
      local url = vim.fn.input("URL: ")
      if not url or url == "" then
        return text
      end
      return string.format("[%s](%s)", text, url)
    end)
  end, vim.tbl_extend("force", map_opts, { expr = true, desc = "Notes: link (operator)" }))

  vim.keymap.set("x", "s", function()
    apply_action_to_marks(function(text)
      return "~~" .. text .. "~~"
    end, "<", ">")
  end, vim.tbl_extend("force", map_opts, { desc = "Notes: strikethrough selection" }))

  vim.keymap.set("x", "b", function()
    apply_action_to_marks(function(text)
      return "**" .. text .. "**"
    end, "<", ">")
  end, vim.tbl_extend("force", map_opts, { desc = "Notes: bold selection" }))

  vim.keymap.set("x", "l", function()
    local url = vim.fn.input("URL: ")
    if not url or url == "" then
      return
    end
    apply_action_to_marks(function(text)
      return string.format("[%s](%s)", text, url)
    end, "<", ">")
  end, vim.tbl_extend("force", map_opts, { desc = "Notes: link selection" }))
end

local function unmap_buffer_keys(buf)
  for _, mode in ipairs({ "n", "x" }) do
    for _, lhs in ipairs({ "s", "b", "l" }) do
      pcall(vim.keymap.del, mode, lhs, { buffer = buf })
    end
  end
end

function M.toggle()
  local buf = vim.api.nvim_get_current_buf()
  local enabled = vim.b.notes_mode == true

  if enabled then
    unmap_buffer_keys(buf)
    set_buffer_mode(false)
    notify_mode(false)
    return
  end

  map_buffer_keys(buf)
  set_buffer_mode(true)
  notify_mode(true)
end

return M
