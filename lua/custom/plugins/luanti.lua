-- by LandarVargan (AI-written), MIT
-- luanti-tools.nvim is our own plugin, a submodule at pack/local/start: tools for
-- Luanti games, mods and texture packs. A fresh clone of this config gets it with
-- `git submodule update --init`. Formatting with Flint is set up in init.lua
-- Section 7.
local ok, luanti = pcall(require, 'luanti-tools')
if not ok then
  vim.notify('luanti-tools.nvim missing: run `git submodule update --init`', vim.log.levels.WARN)
  return
end

local bin = vim.fs.normalize '~/Apps/luanti/bin/luanti'
luanti.setup {
  run = { bin = vim.fn.executable(bin) == 1 and bin or nil },
}

local function map(keys, command, desc) vim.keymap.set('n', '<leader>l' .. keys, '<cmd>Luanti ' .. command .. '<cr>', { desc = 'Luanti: ' .. desc }) end
map('d', 'docs', 'search [D]ocs')
map('k', 'lookup', 'docs of this name')
map('v', 'docs-version', 'docs [V]ersion')
map('i', 'items', '[I]tems')
map('p', 'preview', '[P]review texture')
map('l', 'lint', '[L]int project')
map('m', 'modernize', '[M]odernize mod')
map('g', 'generate', '[G]enerate files')
map('r', 'run', '[R]un')
map('s', 'server', 'run [S]erver')
map('R', 'restart', '[R]estart')
map('q', 'stop', 'stop ([Q]uit)')
map('e', 'errors', '[E]rrors of the last run')
map('o', 'log', 'L[o]g')
map('n', 'new', '[N]ew mod or game')
