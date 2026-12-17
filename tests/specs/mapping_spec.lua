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
