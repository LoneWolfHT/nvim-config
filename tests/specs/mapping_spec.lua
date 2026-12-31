-- Map-shape checks.
local function rhs(mode, lhs) return vim.fn.maparg(lhs, mode, false, true).rhs or '' end

local ok, err = pcall(function()
  assert(rhs('n', 'P') == '', 'normal P intentionally left unmapped')
  assert(vim.fn.maparg('<S-Tab>', 'n', false, true).desc == 'Previous buffer', 'normal <S-Tab> buffer map')
  assert(vim.fn.maparg('i', 'n', false, true).expr == 1, 'expr insert mapping')

  local fallback = require 'blink.cmp.keymap.fallback'
  assert(fallback.wrap('i', '<S-Tab>')(true) == vim.api.nvim_replace_termcodes('<C-d>', true, true, true), 'blink fallback')

  for _, seq in ipairs { '<Esc>[Z', '<Esc>[9;2u', '<Esc>[27;2;9~' } do
    assert(rhs('i', seq) == '', 'unexpected raw ESC map: ' .. seq)
  end

  local bs = vim.fn.maparg('<BS>', 'i', false, true)
  assert(bs.callback and bs.expr == 1 and bs.buffer == 0, 'single backspace map')
  assert(bs.replace_keycodes == 1, 'backspace map replaces keycodes')

  local indicator = require('custom.indent_status').section()
  assert(not indicator:find '%%@', 'statusline indent must not be clickable')
  assert(indicator:match 'tabs%[%d+%]' or indicator:match 'spaces%[%d+%]', 'indent indicator missing')
  assert(vim.fn.exists ':IndentConvert' == 2 and vim.fn.exists ':IndentToggle' == 2, 'convert commands')
  assert(vim.fn.exists ':CursorHelp' == 2, 'CursorHelp command')

  -- Register keys say what they did.
  local echo, said = vim.api.nvim_echo, nil
  vim.api.nvim_echo = function(chunks) said = chunks[1][1] end
  local clip = { { '' }, 'v' }
  vim.g.clipboard = {
    name = 'test',
    copy = { ['+'] = function(lines, kind) clip = { lines, kind } end, ['*'] = function() end },
    paste = { ['+'] = function() return clip end, ['*'] = function() return clip end },
  }
  vim.cmd.enew()
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'one two', 'b', 'c' })
  local function says(keys, expected)
    said = nil
    vim.api.nvim_feedkeys(vim.keycode(keys), 'xt', false)
    vim.wait(200, function() return said ~= nil end, 5)
    assert(said == expected, ('%s said %s'):format(keys, tostring(said)))
  end
  says('"zyy<Space>P', 'Nothing to copy: the clipboard is empty')
  says('gg3yy<Space>y', '3 lines yanked to the clipboard')
  assert(clip[2] == 'V' and clip[1][1] == 'one two', 'linewise yank reaches the clipboard')
  says('ggyiw<Space>Y', '3 characters yanked to the clipboard')
  says('2<Space>p', '2 x 3 characters pasted from the last yank')
  assert(vim.api.nvim_get_current_line() == 'ooneonene two', 'paste of register 0')
  says('<Space>P', '3 characters loaded from the clipboard, paste with p')
  assert(vim.fn.getreg '"' == 'one', 'clipboard in the unnamed register')
  vim.api.nvim_echo = echo
  vim.cmd 'bwipeout!'

  -- T3 Courier has <leader>c to itself in diffs; conflicts are on <leader>x.
  local maps = require('diffview.config').get_config().keymaps
  for _, group in ipairs { 'view', 'file_panel', 'file_history_panel' } do
    for _, map in ipairs(maps[group]) do
      assert(not map[2]:lower():find('<leader>c', 1, true), group .. ' shadows ' .. map[2])
    end
  end
  assert(vim.iter(maps.view):any(function(map) return map[2] == '<leader>xo' end), 'conflict keys')

  vim.cmd.edit '/tmp/opencode/statusline_fileinfo.lua'
  local si = require('mini.statusline')
  vim.o.columns = 200
  local wide = si.section_fileinfo { trunc_width = 120 }
  assert(wide:find('[unix]', 1, true), 'format missing when wide: ' .. wide)
  vim.o.columns = 130
  local narrow = si.section_fileinfo { trunc_width = 120 }
  assert(not narrow:find('[unix]', 1, true), 'format not hidden: ' .. narrow)
  assert(narrow:find('0B', 1, true) or narrow:find('KiB', 1, true), 'size dropped: ' .. narrow)
  vim.o.columns = 200
end)
if not ok then
  print('FAIL: ' .. tostring(err))
  vim.cmd 'cq'
end

print 'mapping_spec OK'
vim.cmd 'qa!'
