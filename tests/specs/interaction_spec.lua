-- Insert-mode key paths and buffer conversions via feedkeys + defer_fn.
local cases
local function advance()
  local next = table.remove(cases, 1)
  if next then
    next()
  else
    print 'interaction_spec OK'
    vim.cmd 'qa!'
  end
end

local function check(name, ft, lines, lnum, col, keys, expected, setup)
  vim.cmd 'enew!'
  if ft then vim.bo.filetype = ft end
  vim.bo.expandtab = true
  vim.bo.shiftwidth = 4
  vim.bo.tabstop = 4
  vim.bo.softtabstop = 4
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  if ft then vim.cmd 'doautoall FileType' end
  if setup then setup() end
  vim.defer_fn(function()
    vim.api.nvim_win_set_cursor(0, { lnum, col })
    vim.api.nvim_feedkeys(vim.keycode(keys), 't', false)
    vim.defer_fn(function()
      vim.api.nvim_feedkeys(vim.keycode '<Esc>', 't', false)
      vim.defer_fn(function()
        local ok, err = pcall(function()
          local got = vim.api.nvim_buf_get_lines(0, 0, -1, false)
          assert(vim.deep_equal(expected, got), name .. ': ' .. vim.inspect(got))
          advance()
        end)
        if not ok then
          print('FAIL: ' .. tostring(err))
          vim.cmd 'cq'
        end
      end, 60)
    end, 200)
  end, ft and 600 or 100)
end

local function task(name, fn)
  vim.defer_fn(function()
    local ok, err = pcall(fn)
    if not ok then
      print('FAIL: ' .. tostring(err))
      vim.cmd 'cq'
    else
      advance()
    end
  end, 300)
end

cases = {
  function() check('counted insert', nil, { 'abcdef' }, 1, 0, '3iX', { 'XXXabcdef' }) end,
  function() check('empty line insert', 'lua', { 'function f() {', '', '}' }, 2, 0, 'iX', { 'function f() {', '    X', '}' }) end,
  function() check('whitespace-only insert', 'lua', { 'function f() {', '    ', '}' }, 2, 0, 'iX', { 'function f() {', '    X', '}' }) end,
  function() check('A on whitespace-only', 'lua', { 'function f() {', '    ', '}' }, 2, 0, 'AX', { 'function f() {', '    X', '}' }) end,
  function() check('autotag backspace', 'html', { '' }, 1, 0, 'i<p><BS><BS>', { '<p' }) end,
  function() check('autopairs backspace', nil, { '()' }, 1, 1, 'i<BS>', { '' }) end,
  function() check('manual closer', 'lua', { '<div></div>' }, 1, 4, 'i<BS>', { '<di></div>' }) end,
  function() check('shift-tab dedent', nil, { '    x' }, 1, 0, 'i<S-Tab>', { 'x' }) end,
  function()
    task('convert to tabs', function()
      local si = require 'custom.indent_status'
      vim.cmd 'enew!'
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 4
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { '    foo', 'foo\tbar' })
      si.convert(0, { expandtab = false, tabstop = 4, width = 4, softtabstop = 4 })
      assert(vim.deep_equal({ '\tfoo', 'foo\tbar' }, vim.api.nvim_buf_get_lines(0, 0, -1, false)))
      assert(not vim.bo.expandtab and vim.bo.shiftwidth == 4)
    end)
  end,
  function()
    task('convert preserves columns', function()
      vim.cmd 'enew!'
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 4
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { ' /* comment', '  * more' })
      vim.cmd 'IndentConvert tabs'
      assert(vim.deep_equal({ ' /* comment', '  * more' }, vim.api.nvim_buf_get_lines(0, 0, -1, false)))
      assert(not vim.bo.expandtab, 'style not changed')
    end)
  end,
  function()
    task('toggle uses shiftwidth', function()
      local si = require 'custom.indent_status'
      vim.cmd 'enew!'
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 8
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { '    foo' })
      si.toggle(0)
      assert(vim.deep_equal({ '\tfoo' }, vim.api.nvim_buf_get_lines(0, 0, -1, false)))
      assert(vim.bo.tabstop == 4 and vim.bo.shiftwidth == 4)
    end)
  end,
  function()
    task('undo restores options', function()
      local si = require 'custom.indent_status'
      local path = '/tmp/opencode/indent_undo_test.txt'
      local file = assert(io.open(path, 'w'))
      file:write '    foo\n'
      file:close()
      vim.cmd.edit(path)
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 4
      si.convert(0, { expandtab = false, tabstop = 4, width = 4 })
      vim.wait(250, function() return vim.b.tabs_vs_spaces_undo ~= nil end)
      vim.api.nvim_feedkeys(vim.keycode 'u', 'x', false)
      vim.wait(200, function() return vim.bo.expandtab == true end)
      assert(vim.bo.expandtab and vim.bo.shiftwidth == 4, 'options not restored')
      assert(vim.deep_equal({ '    foo' }, vim.api.nvim_buf_get_lines(0, 0, -1, false)))
    end)
  end,
  function()
    task('readonly guard', function()
      local si = require 'custom.indent_status'
      vim.cmd 'enew!'
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 4
      vim.bo.readonly = true
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { '    foo' })
      si.convert(0, { expandtab = false, tabstop = 4, width = 4 })
      assert(vim.bo.expandtab, 'readonly buffer changed')
    end)
  end,
  function()
    task('IndentConvert command', function()
      vim.cmd 'enew!'
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 4
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { '    foo' })
      vim.cmd 'IndentConvert tabs'
      assert(vim.deep_equal({ '\tfoo' }, vim.api.nvim_buf_get_lines(0, 0, -1, false)))
      assert(not vim.bo.expandtab, 'command did not change style')
      local statusline = MiniStatusline.active()
      local start = statusline:find('tabs[4]', 1, true)
      assert(start, 'statusline stale: ' .. statusline)
      assert(statusline:sub(1, start - 1):match('%%#MiniStatuslineFileinfo# $'), 'mode-coloured gap before indent: ' .. statusline)
      assert(not statusline:find('%%@', 1, true), 'statusline clickable')
    end)
  end,
  function()
    task('IndentConvert width', function()
      vim.cmd 'enew!'
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 4
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { '        foo', '    bar' })
      vim.cmd 'IndentConvert spaces 2'
      assert(vim.deep_equal({ '    foo', '  bar' }, vim.api.nvim_buf_get_lines(0, 0, -1, false)))
      assert(vim.bo.shiftwidth == 2 and vim.bo.tabstop == 2, 'width not set')
    end)
  end,
  function()
    task('plugin command width', function()
      vim.cmd 'enew!'
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 4
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { '        foo' })
      vim.cmd 'TabsVsSpacesConvert spaces 2'
      assert(vim.deep_equal({ '    foo' }, vim.api.nvim_buf_get_lines(0, 0, -1, false)))
      assert(vim.bo.expandtab and vim.bo.tabstop == 2, 'plugin width not applied')
    end)
  end,
  function()
    task('plugin command no-op', function()
      vim.cmd 'enew!'
      vim.bo.expandtab, vim.bo.shiftwidth, vim.bo.tabstop = true, 4, 4
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { '    foo' })
      vim.cmd 'TabsVsSpacesConvert spaces'
      assert(vim.deep_equal({ '    foo' }, vim.api.nvim_buf_get_lines(0, 0, -1, false)))
      assert(vim.bo.expandtab, 'style changed')
    end)
  end,
}
vim.schedule(advance)
