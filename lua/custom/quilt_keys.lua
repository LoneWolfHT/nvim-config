-- by LandarVargan (AI-written), MIT
--- Make the config's own keys work in a quilt (see custom/plugins/quilt.lua).
---
--- A quilt buffer has no language server, git signs, diagnostics or indent settings of its own.
--- These act on the file behind the line under the cursor instead. Anything for a whole file is
--- one `<leader>op` away: that peeks the file itself, where every key works.

local M = {}

local api = vim.api

local function warn(message) vim.notify('quilt: ' .. message, vim.log.levels.WARN) end

--- The model of the quilt in `buf`, after edits that are still on their way to the files.
local function model_of(buf)
  local buffer = require 'quilt.buffer'
  buffer.flush(buf)
  local state = buffer.get(buf)
  return state and state.model
end

--- What the cursor is on: { src, row, col }, row and col 0-based.
local function source_at_cursor()
  local model, cursor = model_of(api.nvim_get_current_buf()), api.nvim_win_get_cursor(0)
  if not model then return end
  local span, row = model:locate(cursor[1] - 1)
  if span then return { src = span.src, row = row, col = cursor[2] } end
end

-- Indent and comment settings follow the file under the cursor, or `>>`, <Tab> and `gcc` would
-- put the quilt's defaults into it.
local OPTIONS = { 'shiftwidth', 'tabstop', 'softtabstop', 'expandtab', 'commentstring', 'comments' }

local function follow_options(buf, qrow)
  local state = require('quilt.buffer').get(buf)
  local span = state and state.model:locate(qrow)
  if not span or not api.nvim_buf_is_valid(span.src) then return end
  for _, name in ipairs(OPTIONS) do
    local value = vim.bo[span.src][name]
    if vim.bo[buf][name] ~= value then vim.bo[buf][name] = value end
  end
end

--- Reindent quilt lines first..last (1-based) in the files they come from.
local function reindent(first, last)
  local model = model_of(api.nvim_get_current_buf())
  if not model then return end
  for _, span in ipairs(model:spans()) do
    local from, to = math.max(first - 1, span.q_start), math.min(last, span.q_start + span.count)
    if from < to then
      local offset = span.src_start - span.q_start
      api.nvim_buf_call(span.src, function() vim.cmd(('silent keepjumps normal! %dGV%dG='):format(from + offset + 1, to + offset)) end)
    end
  end
end

--- 'operatorfunc' of `=`.
function M.reindent() reindent(vim.fn.line "'[", vim.fn.line "']") end

--- Jump to the next or previous of `find(src)`: a list of { first, last, col?, item? }, rows 0-based
--- and inclusive. Only what the quilt shows counts. Wraps around, as in a file.
local function jump(direction, what, find)
  local model = model_of(api.nvim_get_current_buf())
  if not model then return end
  local places, found = {}, {}
  for _, span in ipairs(model:spans()) do
    found[span.src] = found[span.src] or find(span.src)
    for _, place in ipairs(found[span.src]) do
      local row = math.max(place.first, span.src_start)
      if row <= place.last and row < span.src_start + span.count then
        places[#places + 1] = { row = span.q_start + row - span.src_start, col = place.col or 0, src = span.src, item = place.item }
      end
    end
  end
  if #places == 0 then return warn('no ' .. what .. ' here') end
  table.sort(places, function(a, b)
    if a.row ~= b.row then return a.row < b.row end
    return a.col < b.col
  end)

  local cursor = api.nvim_win_get_cursor(0)
  local row, col = cursor[1] - 1, cursor[2]
  local before, upto = 0, 0 -- how many are before the cursor, and how many before or at it
  for _, place in ipairs(places) do
    -- Neovim keeps the cursor on the text, also for something past its end.
    local length = #api.nvim_buf_get_lines(0, place.row, place.row + 1, false)[1]
    place.col = math.min(place.col, math.max(length - 1, 0))
    if place.row < row or (place.row == row and place.col < col) then before = before + 1 end
    if place.row < row or (place.row == row and place.col <= col) then upto = upto + 1 end
  end
  local index = direction > 0 and upto + vim.v.count1 or before + 1 - vim.v.count1
  local place = places[(index - 1) % #places + 1]
  vim.cmd "normal! m'"
  api.nvim_win_set_cursor(0, { place.row + 1, place.col })
  return place
end

local function jump_diagnostic(direction)
  local place = jump(direction, 'diagnostics', function(src)
    return vim.tbl_map(function(d) return { first = d.lnum, last = d.lnum, col = d.col, item = d } end, vim.diagnostic.get(src))
  end)
  if not place then return end
  vim.schedule(function() vim.diagnostic.open_float { bufnr = place.src, scope = 'cursor', pos = { place.item.lnum, place.item.col }, focus = false } end)
end

--- Bring gitsigns' hunks of a file up to date and return the unstaged ones, grouped as its own
--- keys do. It leaves files alone that no window of the tab shows, so give this one an invisible
--- window for as long as that takes.
local function read_hunks(src)
  local win, hunks
  local shown = vim.iter(api.nvim_tabpage_list_wins(0)):any(function(w) return api.nvim_win_get_buf(w) == src end)
  local ignored = vim.o.eventignore
  vim.o.eventignore = 'all'
  if not shown then win = api.nvim_open_win(src, false, { relative = 'editor', row = 0, col = 0, width = 1, height = 1, hide = true, focusable = false }) end
  local ok, err = pcall(function()
    local done = false
    require('gitsigns.async')
      .run(function()
        require('gitsigns.manager').update(src)
        local cache = require('gitsigns.cache').cache[src]
        hunks = cache and cache:get_hunks(true, false)
      end)
      :await(function(err)
        done = true
        if err then warn(tostring(err)) end
      end)
    vim.wait(1000, function() return done end, 2)
  end)
  if win then pcall(api.nvim_win_close, win, true) end
  vim.o.eventignore = ignored
  if not ok then warn('could not read the git changes: ' .. tostring(err)) end
  return hunks or {}
end

--- The unstaged hunks of a file as { first, last, item }. A deletion sits on the line above it.
local function hunks_of(src)
  return vim.tbl_map(function(hunk)
    local first = math.max(hunk.added.start, 1) - 1
    return { first = first, last = first + math.max(hunk.added.count, 1) - 1, item = hunk }
  end, read_hunks(src))
end

local function hunk_at_cursor()
  local at = source_at_cursor()
  for _, hunk in ipairs(at and hunks_of(at.src) or {}) do
    if at.row >= hunk.first and at.row <= hunk.last then return hunk, at.src end
  end
  warn 'no unstaged hunk under the cursor'
end

--- Run a gitsigns action on lines of a file. It takes the buffer from the current one, and lines
--- rather than the cursor, because it may look at that only later.
local function on_lines(action, src, first, last)
  api.nvim_buf_call(src, function() require('gitsigns')[action] { first + 1, last + 1 } end)
end

local function on_hunk(action)
  local hunk, src = hunk_at_cursor()
  if hunk then on_lines(action, src, hunk.first, hunk.last) end
end

local function on_selection(action)
  local model = model_of(api.nvim_get_current_buf())
  if not model then return end
  local a, first = model:locate(vim.fn.line 'v' - 1)
  local b, last = model:locate(vim.fn.line '.' - 1)
  api.nvim_feedkeys(vim.keycode '<Esc>', 'nx', false)
  if not a or not b or a.id ~= b.id then return warn 'select lines of one piece of code only' end
  read_hunks(a.src) -- or gitsigns compares with old ones
  on_lines(action, a.src, math.min(first, last), math.max(first, last))
end

--- Ask the file's language server for locations; cb(items) gets quickfix items, or nil without a server.
local function locations(at, method, cb)
  local client = vim.lsp.get_clients({ bufnr = at.src, method = method })[1]
  if not client then return cb(nil) end
  local line = api.nvim_buf_get_lines(at.src, at.row, at.row + 1, false)[1] or ''
  client:request(method, {
    textDocument = { uri = vim.uri_from_bufnr(at.src) },
    position = { line = at.row, character = vim.str_utfindex(line, client.offset_encoding, at.col, false) },
  }, function(err, result)
    if err then return warn(err.message) end
    if result and not vim.islist(result) then result = { result } end
    cb(vim.lsp.util.locations_to_items(result or {}, client.offset_encoding))
  end, at.src)
end

--- Go to the first location, inside the quilt when it shows that line.
local function go_to(method, what)
  local at, win, buf = source_at_cursor(), api.nvim_get_current_win(), api.nvim_get_current_buf()
  if not at then return end
  locations(at, method, function(items)
    if not items then return warn('no language server here can find a ' .. what) end
    if not items[1] then return warn('no ' .. what .. ' found') end
    if api.nvim_get_current_win() ~= win or api.nvim_get_current_buf() ~= buf then return end -- moved on
    local target = vim.fn.bufadd(items[1].filename)
    local row = model_of(buf):to_quilt(target, items[1].lnum - 1)
    vim.cmd "normal! m'"
    if not row then
      vim.bo[target].buflisted = true
      api.nvim_win_set_buf(0, target)
    end
    api.nvim_win_set_cursor(0, { row and row + 1 or items[1].lnum, items[1].col - 1 })
  end)
end

--- Peek the file itself, at this line. Every key works in that popup, also those for whole files.
local function peek_source()
  local at = source_at_cursor()
  if not at then return end
  return require('overlook.api').peek { bufnr = at.src, lnum = at.row + 1, col = at.col + 1 }
end

local function peek_definition()
  local at = source_at_cursor()
  if not at then return end
  locations(at, 'textDocument/definition', function(items)
    if items and items[1] then
      require('overlook.peek.location').open(items)
    else
      require('custom.overlook_word_peek').peek_cached()
    end
  end)
end

--- Set up a new quilt buffer.
function M.attach(buf)
  local function map(mode, lhs, rhs, desc, expr) vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc, expr = expr }) end

  map('n', ']d', function() jump_diagnostic(1) end, 'Jump to the next diagnostic')
  map('n', '[d', function() jump_diagnostic(-1) end, 'Jump to the previous diagnostic')
  map('n', ']c', function() jump(1, 'git changes', hunks_of) end, 'Jump to next git [c]hange')
  map('n', '[c', function() jump(-1, 'git changes', hunks_of) end, 'Jump to previous git [c]hange')

  map('n', '<leader>hs', function() on_hunk 'stage_hunk' end, 'git [s]tage hunk')
  map('n', '<leader>hr', function() on_hunk 'reset_hunk' end, 'git [r]eset hunk')
  map('x', '<leader>hs', function() on_selection 'stage_hunk' end, 'git [s]tage hunk')
  map('x', '<leader>hr', function() on_selection 'reset_hunk' end, 'git [r]eset hunk')
  map('n', '<leader>hp', function()
    local hunk = hunk_at_cursor()
    if not hunk then return end
    local lines = vim.tbl_map(function(line) return '-' .. line end, hunk.item.removed.lines)
    vim.list_extend(lines, vim.tbl_map(function(line) return '+' .. line end, hunk.item.added.lines))
    vim.lsp.util.open_floating_preview(lines, 'diff', { border = 'rounded', focus_id = 'quilt_hunk' })
  end, 'git [p]review hunk')
  -- The blame popup only stays next to the file itself.
  map('n', '<leader>hb', function()
    if peek_source() then require('gitsigns').blame_line { full = true } end
  end, 'git [b]lame line')

  map('n', 'grD', function() go_to('textDocument/declaration', 'declaration') end, 'LSP: [G]oto [D]eclaration')
  map('n', 'grt', function() go_to('textDocument/typeDefinition', 'type definition') end, '[G]oto [T]ype Definition')

  map('n', '<leader>op', peek_source, '[O]verlook: peek the file here')
  map('n', '<leader>od', peek_definition, '[O]verlook: peek [d]efinition (word-search fallback)')

  -- `=` runs in the file, where the indent rules see all of the code.
  map('n', '=', function()
    vim.o.operatorfunc = "v:lua.require'custom.quilt_keys'.reindent"
    return 'g@'
  end, 'Reindent', true)
  map('n', '==', function()
    local row = vim.fn.line '.'
    reindent(row, row + vim.v.count1 - 1)
  end, 'Reindent line')
  map('x', '=', function()
    local first, last = vim.fn.line 'v', vim.fn.line '.'
    api.nvim_feedkeys(vim.keycode '<Esc>', 'nx', false)
    reindent(math.min(first, last), math.max(first, last))
  end, 'Reindent')

  follow_options(buf, 0)
  api.nvim_create_autocmd({ 'BufEnter', 'CursorMoved', 'CursorMovedI' }, {
    group = api.nvim_create_augroup('custom_quilt_options_' .. buf, { clear = true }),
    buffer = buf,
    callback = function() follow_options(buf, api.nvim_win_get_cursor(0)[1] - 1) end,
  })
end

return M
