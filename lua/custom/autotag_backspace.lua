-- Insert <BS>: delete an autotag closer, else autopairs pair deletion.
local M = {}

---@return string? text of a recorded closer at the cursor
local function closer_at_cursor()
  local mark = vim.b.autotag_closer
  if not mark then return end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  if row ~= mark.row or col ~= mark.col then return end
  local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ''
  if line:sub(col + 1, col + #mark.text) == mark.text then return mark.text end
end

local function record_closer()
  local internal = require 'nvim-ts-autotag.internal'
  local original = internal.close_tag
  internal.close_tag = function(...)
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local result = original(...)
    local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ''
    local text = line:sub(col + 2):match '^</[%w%-:%.]+>'
    vim.b.autotag_closer = text and { row = row, col = col + 1, text = text } or nil
    return result
  end
end

function M.setup()
  pcall(record_closer)

  vim.keymap.set('i', '<BS>', function()
    local closing = closer_at_cursor()
    vim.b.autotag_closer = nil
    if closing and vim.bo.buftype == '' and vim.bo.modifiable and not vim.bo.readonly then return string.rep('<Del>', #closing) end
    return vim.fn.keytrans(require('nvim-autopairs').autopairs_bs())
  end, {
    expr = true,
    replace_keycodes = true,
    desc = 'Delete an auto-inserted closing tag, else normal Backspace',
  })
end

return M
