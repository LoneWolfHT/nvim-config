-- quilt.nvim with our wrappers: whole functions, divider lines, and `:w` to every file.
local ok, err = pcall(function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, 'p')
  vim.cmd.cd(dir)
  vim.fn.writefile(
    { 'local x = 1', '', 'local f = function()', '  local a = 1', '  a = a + 1', '  a = a + 1', '  a = a + 1', '  return target', 'end', '', 'f()' },
    'a.lua'
  )
  vim.fn.writefile({ '1', '2', '3', '4', '5', 'target', '7', '8', '9', '10' }, 'b.txt')

  local qbuf = assert(require('quilt').open_hits({ { path = dir .. '/a.lua', row = 7 }, { path = dir .. '/b.txt', row = 5 } }, 'spec'))

  local ns = vim.api.nvim_create_namespace 'quilt.decor.headers'
  local function dividers()
    local out = {}
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(qbuf, ns, 0, -1, { details = true })) do
      local text = ''
      for _, chunk in ipairs(mark[4].virt_lines[#mark[4].virt_lines]) do
        text = text .. chunk[1]
      end
      out[#out + 1] = mark[2] .. ' ' .. text:gsub('%-+$', '-')
    end
    return out
  end
  -- The function in a.lua; three lines either side in b.txt, which has no parser.
  assert(vim.deep_equal(dividers(), { '0 ---- a.lua:3-9 -', '7 ---- b.txt:3-9 -' }), vim.inspect(dividers()))

  -- Back on line 1, the divider above it is on screen again.
  vim.fn.winrestview { topline = 1, topfill = 0 }
  vim.api.nvim_exec_autocmds('CursorMoved', { buffer = qbuf })
  assert(vim.fn.winsaveview().topfill == 1, 'first divider hidden')

  -- Keys that need the file behind the line (custom/quilt_keys.lua): its indent, comments and diagnostics.
  local a, b = vim.fn.bufnr 'a.lua', vim.fn.bufnr 'b.txt'
  vim.bo[a].shiftwidth, vim.bo[a].expandtab = 2, true
  vim.bo[b].shiftwidth, vim.bo[b].tabstop, vim.bo[b].expandtab = 8, 8, false
  local function press(row, keys)
    vim.api.nvim_win_set_cursor(0, { row, 0 })
    vim.api.nvim_exec_autocmds('CursorMoved', { buffer = qbuf })
    vim.api.nvim_feedkeys(vim.keycode(keys), 'xt', false)
    local line = vim.api.nvim_get_current_line()
    vim.wait(50)
    return line
  end
  assert(press(2, '>>') == '    local a = 1', 'indent of a.lua')
  press(2, '<lt><lt>')
  assert(press(2, 'gcc') == '  -- local a = 1', 'comment in a.lua')
  press(2, 'gcc')
  assert(press(8, '>>') == '\t3', 'indent of b.txt')
  press(8, '<lt><lt>')
  vim.diagnostic.set(vim.api.nvim_create_namespace 'quilt_spec', b, { { lnum = 5, col = 0, message = 'here' }, { lnum = 0, col = 0, message = 'not shown' } })
  assert(press(1, ']d') == 'target', 'diagnostic in b.txt')

  vim.cmd [[%s/target/renamed/]]
  vim.api.nvim_buf_set_lines(qbuf, 1, 1, false, { '  -- new' })
  vim.cmd.write()
  assert(vim.fn.readfile('a.lua')[4] == '  -- new', 'inserted line not saved')
  assert(vim.fn.readfile('a.lua')[9] == '  return renamed', 'a.lua not saved')
  assert(vim.fn.readfile('b.txt')[6] == 'renamed', 'b.txt not saved')
  assert(vim.wait(1000, function() return dividers()[1] == '0 ---- a.lua:3-10 -' end), 'line range not updated: ' .. vim.inspect(dividers()))
end)
if not ok then
  print('FAIL: ' .. tostring(err))
  vim.cmd 'cq'
end

print 'quilt_spec OK'
vim.cmd 'qa!'
