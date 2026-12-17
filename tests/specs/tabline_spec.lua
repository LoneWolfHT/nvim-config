-- Tabline shape checks: close buttons gone, roomy padding, coloured bar.
local ok, err = pcall(function()
  vim.cmd 'edit /tmp/opencode/tabline_spec_a.lua'
  vim.cmd 'edit /tmp/opencode/tabline_spec_b.lua'
  local tabline = cokeline.tabline()

  assert(not tabline:find('×', 1, true), 'close button still rendered: ' .. tabline)
  assert(not tabline:find('close_', 1, true), 'close handler still rendered: ' .. tabline)
  assert(tabline:find('▍', 1, true), 'tab bar/separator missing: ' .. tabline)
  assert(tabline:find('    ', 1, true), 'tab padding missing: ' .. tabline)

  local bar = require('cokeline.hlgroups').get_hl_attr('TabLineSel', 'fg')
  local bar_color = tonumber(bar:gsub('#', ''), 16)
  local found = false
  for name, hl in pairs(vim.api.nvim_get_hl(0, {})) do
    if name:match '^Cokeline_' and hl.fg == bar_color then found = true end
  end
  assert(found, 'focused tab bar missing')

  for name, hl in pairs(vim.api.nvim_get_hl(0, {})) do
    if name:match '^Cokeline_' then assert(not hl.bold, 'bold tab text: ' .. name) end
  end

  -- Identical filenames get a path prefix so the focused tab is identifiable.
  vim.cmd 'edit /tmp/opencode/tabline_dup_a/init.lua'
  vim.cmd 'edit /tmp/opencode/tabline_dup_b/init.lua'
  local dup = cokeline.tabline()
  assert(dup:find('tabline_dup_a/', 1, true), 'missing duplicate prefix: ' .. dup)
  assert(dup:find('tabline_dup_b/', 1, true), 'missing duplicate prefix: ' .. dup)

  local bs = require('cokeline.buffers').get_valid_buffers()
  if #bs >= 2 then
    local cmp = require('cokeline.config').buffers.new_buffers_position
    assert(cmp(bs[1], bs[2]) == (bs[1].number < bs[2].number), 'single-buffer tab was grouped')
  end
end)
if not ok then
  print('FAIL: ' .. tostring(err))
  vim.cmd 'cq'
end

print 'tabline_spec OK'
vim.cmd 'qa!'
