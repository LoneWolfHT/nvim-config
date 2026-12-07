-- by LandarVargan (AI-written), MIT
-- marks.nvim: view, set, navigate and manage marks via gutter signs.
-- https://github.com/chentoast/marks.nvim
vim.pack.add { 'https://github.com/chentoast/marks.nvim' }

local marks = require 'marks'

-- Keep native m{a-z}/d{m} behaviour intact; all actions live under <leader>m.
require('marks').setup {
  default_mappings = false,
  -- Show only user marks (a-z/A-Z) as signs, not noisy builtin marks.
  builtin_marks = {},
}

-- Uppercase marks are global in Vim: once set they can be jumped to from any
-- buffer. Lowercase marks are buffer-local, so the leader setters below
-- normalize any typed letter to uppercase before placing/deleting it.
local GLOBAL_MARKS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'

---@return string|nil
local function prompt_global_mark()
  local ok, input = pcall(function() return string.char(vim.fn.getchar()) end)
  if not ok or not input:match '^[a-zA-Z]$' then return nil end
  return input:upper()
end

local function refresh()
  marks.refresh(true)
end

local function set_global_mark()
  local mark = prompt_global_mark()
  if not mark then return end
  vim.cmd('normal! m' .. mark)
  refresh()
end

local function delete_global_mark()
  local mark = prompt_global_mark()
  if not mark then return end
  vim.cmd('delmark ' .. mark)
  refresh()
end

-- Delete a global mark already on this line, otherwise place the next unused
-- uppercase letter at the cursor.
local function toggle_global_mark()
  local bufnr = vim.api.nvim_get_current_buf()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  local used = {}

  for _, data in ipairs(vim.fn.getmarklist()) do
    local mark = data.mark:sub(2, 3)
    if GLOBAL_MARKS:find(mark, 1, true) then
      used[mark] = true
      if data.pos[1] == bufnr and data.pos[2] == line then
        vim.cmd('delmark ' .. mark)
        refresh()
        return
      end
    end
  end

  for mark in GLOBAL_MARKS:gmatch '.' do
    if not used[mark] then
      vim.cmd('normal! m' .. mark)
      refresh()
      return
    end
  end
end

-- List marks from every tracked buffer. The location list gets two local
-- mappings: <Esc> cancels, <CR> jumps to the entry and closes the list.
local function list_all_marks()
  marks.mark_state:all_to_list()
  vim.cmd 'lopen'

  local listwin = vim.fn.getloclist(0, { winid = 0 }).winid
  if listwin == 0 then return end
  local listbuf = vim.api.nvim_win_get_buf(listwin)

  local function close_list()
    vim.api.nvim_buf_del_keymap(listbuf, 'n', '<Esc>')
    vim.api.nvim_buf_del_keymap(listbuf, 'n', '<CR>')
    if vim.api.nvim_win_is_valid(listwin) then vim.api.nvim_win_close(listwin, true) end
  end

  vim.keymap.set('n', '<Esc>', close_list, { buffer = listbuf, desc = '[M]arks: close mark list' })
  vim.keymap.set('n', '<CR>', function()
    local lnum = vim.api.nvim_win_get_cursor(0)[1]
    if vim.fn.getloclist(0)[lnum] then vim.cmd('ll ' .. lnum) end
    close_list()
  end, { buffer = listbuf, desc = '[M]arks: jump to mark and close list' })
end

vim.keymap.set('n', '<leader>ms', set_global_mark, { desc = '[M]arks: [s]et global mark (letter)' })
vim.keymap.set('n', '<leader>mt', toggle_global_mark, { desc = '[M]arks: [t]oggle global mark at cursor' })
vim.keymap.set('n', '<leader>md', delete_global_mark, { desc = '[M]arks: [d]elete global mark (letter)' })
vim.keymap.set('n', '<leader>mn', marks.next, { desc = '[M]arks: [n]ext mark in buffer' })
vim.keymap.set('n', '<leader>mp', marks.prev, { desc = '[M]arks: [p]revious mark in buffer' })
vim.keymap.set('n', '<leader>mv', marks.preview, { desc = '[M]arks: [v]iew/preview mark' })
vim.keymap.set('n', '<leader>mD', marks.delete_buf, { desc = '[M]arks: [D]elete all marks in buffer' })
vim.keymap.set('n', '<leader>ml', list_all_marks, { desc = '[M]arks: [l]ist marks from all buffers' })
vim.keymap.set('n', '<leader>mS', marks.toggle_signs, { desc = '[M]arks: toggle [S]igns' })

require('which-key').add { { '<leader>m', group = '[M]arks' } }
