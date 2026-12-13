-- Quick reference for Neovim 0.13 built-in multicursors.
-- Requiring this module creates the `:CursorHelp` command.

local lines = {
  'Neovim 0.13 multicursors  (see :help multicursor)',
  '',
  'Example: gg0 Q jQ jQ xx <C-l>   " 3 cursors, delete 2 chars at each, clear',
  '',
  'Q             Toggle a cursor here (move, then Q again for more)',
  '1Q            Cursor at every match of last search (/foo<CR>, then 1Q)',
  'zq + motion   Cursor on every motion target (e.g. zq*)',
  '{Visual}Q     One cursor per selected line (follow-mode on)',
  'Ctrl+click    Toggle a cursor at the click position',
  'edits         Normal/visual/insert actions replay at every cursor',
  '<C-l>         Clear cursors (or interrupt a cascade); gQ restores them',
  ']C / [C       Next / previous cursor (wraps, takes a count)',
  'q=            Toggle follow-mode: motions move all cursors (1q= on, 2q= off)',
  '',
  'One cascade = one undo; each cursor has its own register.',
  'Lua: vim.api.nvim_mcursor(buf, {row, col}) or extmarks in the nvim.multicursor namespace.',
}

local function show()
  local content_width = 0
  for _, line in ipairs(lines) do
    content_width = math.max(content_width, #line)
  end

  local preferred = content_width + 2
  local width = math.min(preferred, vim.o.columns - 4)
  local height = math.min(#lines, vim.o.lines - 4)

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].buftype = 'nofile'
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].modifiable = false

  local win = vim.api.nvim_open_win(buf, true, {
    relative = 'editor',
    style = 'minimal',
    border = 'rounded',
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    title = ' CursorHelp ',
    title_pos = 'center',
  })
  vim.wo[win].wrap = width < preferred

  local function close() vim.api.nvim_win_close(win, true) end
  vim.keymap.set('n', 'q', close, { buffer = buf, silent = true, desc = 'Close CursorHelp' })
  vim.keymap.set('n', '<Esc>', close, { buffer = buf, silent = true, desc = 'Close CursorHelp' })
end

vim.api.nvim_create_user_command('CursorHelp', show, {
  desc = 'Show a quick reference for Neovim 0.13 multicursors',
})
