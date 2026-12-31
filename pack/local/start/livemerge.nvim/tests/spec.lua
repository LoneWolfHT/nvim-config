-- Run by tests/run.sh, in a Neovim without a config.
local root = assert(os.getenv 'LIVEMERGE_ROOT')
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp, 'p')

local function check(cond, msg)
  if not cond then error(msg or 'check failed', 2) end
end
local function eq(got, want, msg)
  if not vim.deep_equal(got, want) then
    error(('%s\n  got:  %s\n  want: %s'):format(msg or 'not equal', vim.inspect(got), vim.inspect(want)), 2)
  end
end
local function wait(predicate, msg)
  if not vim.wait(5000, predicate, 10) then error('timed out: ' .. (msg or 'condition'), 2) end
end
local Merge = require 'livemerge.merge'

local function letters(text) return vim.split(text, '') end
local function merged(base, mine, theirs)
  local got = Merge.merge(letters(base), letters(mine), letters(theirs))
  return { table.concat(got.lines), got.changed, vim.tbl_map(function(c) return { c.from, c.to, table.concat(c.theirs) } end, got.conflicts) }
end
eq(merged('abcdef', 'aBcdef', 'abcdXef'), { 'aBcdXef', { { 4, 5 } }, {} })
eq(merged('abcdef', 'abcdef', 'bcdef!'), { 'bcdef!', { { 0, 0 }, { 5, 6 } }, {} })
eq(merged('abcdef', 'xabcdef', 'abcdef'), { 'xabcdef', {}, {} })
eq(merged('abcdef', 'aBCdef', 'abXYZdef'), { 'aBCdef', {}, { { 1, 3, 'bXYZ' } } })
eq(merged('abcdef', 'aBcdef', 'aBcdef'), { 'aBcdef', {}, {} }, 'the same change twice')
eq(merged('abcdef', 'aBcdef', 'abCdef'), { 'aBCdef', { { 2, 3 } }, {} }, 'next to each other')
eq(merged('abc', 'abcX', 'abcYZ'), { 'abcX', {}, { { 3, 4, 'YZ' } } })
eq(merged('abcdef', 'adef', 'abCdef'), { 'adef', {}, { { 1, 1, 'bC' } } })
eq(merged('abcdefgh', 'aBCDEfgh', 'abXdYfgh'), { 'aBCDEfgh', {}, { { 1, 5, 'bXdY' } } }, 'several under one')
eq(merged('abcdefgh', 'Aabcdefgh', 'abcdefgHI'), { 'AabcdefgHI', { { 8, 10 } }, {} })
-- Anything: without conflicts both sides agree on the result, and nothing of either is lost.
math.randomseed(7)
for _ = 1, 400 do
  local function edit(text)
    local out = letters(text)
    for _ = 1, math.random(0, 3) do
      local at, what = math.random(#out), math.random(3)
      if what == 1 then table.remove(out, at) elseif what == 2 then table.insert(out, at, string.char(math.random(65, 90))) else out[at] = string.char(math.random(65, 90)) end
      if #out == 0 then out = { 'z' } end
    end
    return table.concat(out)
  end
  local base = 'abcdefghijkl'
  local mine, theirs = edit(base), edit(base)
  local one, two = merged(base, mine, theirs), merged(base, theirs, mine)
  if #one[3] == 0 then eq(one[1], two[1], vim.inspect { mine, theirs }) end
  eq(#one[3], #two[3])
  eq({ merged(base, mine, base)[1], merged(base, base, theirs)[1] }, { mine, theirs })
end
print 'files: merge ok'

-- With real keys and files.
local child = vim.fn.jobstart({ vim.v.progpath, '--embed', '-u', 'NONE', '--cmd', 'set rtp^=' .. root .. ' noswapfile' }, { rpc = true })
local function lua(code, ...) return vim.rpcrequest(child, 'nvim_exec_lua', code, { ... }) end
local function input(keys) vim.rpcrequest(child, 'nvim_input', keys) end
vim.rpcrequest(child, 'nvim_ui_attach', 80, 20, { rgb = true })
lua [[
  vim.g.mapleader = ' '
  NOTES = {}
  vim.notify = function(text) NOTES[#NOTES + 1] = text end
  require('livemerge').setup { use_disk_key = '<leader>cu', fade_ms = 400 }
  function rows(name)
    local ns = vim.api.nvim_get_namespaces()[name]
    return vim.tbl_map(function(m) return m[2] + 1 end, vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}))
  end
  function below()
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, vim.api.nvim_get_namespaces().livemerge_conflicts, 0, -1, { details = true })) do
      if m[4].virt_lines then
        return vim.tbl_map(function(row) return vim.iter(row):map(function(c) return c[1] end):join '' end, m[4].virt_lines)
      end
    end
  end
]]
local path = tmp .. '/a.txt'
local function numbered(changes)
  local out = {}
  for i = 1, 60 do vim.list_extend(out, changes and changes[i] or { 'line ' .. i }) end
  return out
end
-- As agents do it: a new file in place of the old one.
local function disk(lines)
  vim.fn.writefile(lines, path .. '.new')
  assert(vim.uv.fs_rename(path .. '.new', path))
end
local function buffer() return lua 'return vim.api.nvim_buf_get_lines(0, 0, -1, false)' end
local function becomes(want, message)
  local got
  if not vim.wait(4000, function() got = buffer() return vim.deep_equal(got, want) end, 20) then eq(got, want, message) end
end
local function start(keys)
  disk(numbered())
  lua('vim.cmd("silent! %bwipeout!") vim.cmd.edit(...) NOTES = {}', path)
  eq(#buffer(), 60)
  vim.wait(150, function() return false end) -- the watching starts
  if keys then input(keys) end
end
local function mode_is(want) wait(function() return lua 'return vim.api.nvim_get_mode().mode' == want end, 'mode ' .. want) end
local AT = 'return { vim.fn.getline ".", vim.fn.winline(), vim.bo.modified }'

-- Nothing unsaved: read again without asking or a new focus, the cursor on its text.
start '40Gzz'
wait(function() return lua 'return vim.fn.line "."' == 40 end, 'cursor')
local row = lua(AT)[2]
local theirs = numbered { [3] = { 'line 3', 'new a', 'new b' }, [50] = { 'line fifty' } }
disk(theirs)
becomes(theirs)
eq(lua(AT), { 'line 40', row, false })
eq(lua 'return rows "livemerge_changed"', { 4, 5, 52 })
wait(function() return #lua 'return rows "livemerge_changed"' == 0 end, 'the lines stay lit')
eq(lua 'return NOTES', {})
input 'u'
becomes(numbered(), 'undo')
input '<C-r>'
becomes(theirs)
print 'files: reading again ok'

-- Unsaved changes are kept, and undone alone.
start '40GA mine<Esc>'
mode_is 'n'
local mine = numbered { [40] = { 'line 40 mine' } }
becomes(mine)
disk(theirs)
local both = numbered { [3] = { 'line 3', 'new a', 'new b' }, [40] = { 'line 40 mine' }, [50] = { 'line fifty' } }
becomes(both)
eq({ lua(AT)[1], lua(AT)[3] }, { 'line 40 mine', true })
wait(function() return #lua 'return NOTES' == 1 end, 'a notification')
input 'u'
becomes(mine, 'one step')
input '<C-r>'
becomes(both)
lua 'vim.cmd.write()'
eq(vim.fn.readfile(path), both)
eq(lua 'return vim.bo.modified', false)

-- Not while typing, but before it is saved, also from insert mode.
start '40GA mine'
mode_is 'i'
disk(theirs)
vim.wait(400, function() return false end)
eq(buffer(), mine, 'pulled away while typing')
input '<Esc>'
becomes(both)
start '40GA mine'
mode_is 'i'
disk(theirs)
lua 'vim.cmd.write()'
eq(vim.fn.readfile(path), both, 'saved over the file')
eq(buffer(), both)
input ' too'
wait(function() return lua 'return vim.fn.getline "."' == 'line 40 mine too' end, 'typing goes on')
input '<Esc>'
mode_is 'n'
print 'files: unsaved changes ok'

-- The same lines: the user's stay, those on disk are below, and one key away.
start '40GA mine<Esc>gg'
becomes(mine)
theirs = numbered { [2] = { 'two' }, [40] = { 'line forty', 'and more' } }
disk(theirs)
becomes(numbered { [2] = { 'two' }, [40] = { 'line 40 mine' } })
eq(lua 'return below()', { ' the version on disk · <leader>cu uses it', 'line forty', 'and more' })
input 'i'
wait(function() return lua 'return below()[1]' == ' the version on disk' end, 'a key that does not work')
input '<Esc>'
wait(function() return lua 'return below()[1]':find '<leader>cu' ~= nil end, 'the key')
-- It stays when the file changes somewhere else.
theirs[60] = 'the end'
disk(theirs)
local kept = numbered { [2] = { 'two' }, [40] = { 'line 40 mine' }, [59] = { 'the end' }, [60] = { 'line 60' } }
kept = numbered { [2] = { 'two' }, [40] = { 'line 40 mine' } }
kept[59] = 'the end' -- theirs has one line more
becomes(kept)
eq(lua 'return below()[2]', 'line forty')
input '<Space>cu'
becomes(theirs)
eq(lua 'return { below() or false, vim.fn.line "." }', { false, 40 })
-- Saving is the user's answer too.
start '40GA mine<Esc>'
becomes(mine)
disk(numbered { [40] = { 'line forty' } })
wait(function() return lua 'return below() ~= nil' end, 'the conflict')
lua 'vim.cmd.write()'
eq(vim.fn.readfile(path), mine)
eq(lua 'return below() == nil', true)
eq(lua 'return vim.v.errmsg', '')
print 'files: conflicts ok'

-- A deleted file keeps its buffer.
start()
vim.uv.fs_unlink(path)
vim.wait(400, function() return false end)
eq(#buffer(), 60)
eq(lua 'return NOTES', { 'a.txt was deleted on disk, it is still open here' })
disk(numbered { [1] = { 'back' } })
becomes(numbered { [1] = { 'back' } })
vim.fn.jobstop(child)
check(true)
print 'files: deleting ok'
