-- by LandarVargan (AI-written), MIT
-- Files that change on disk while they are open, such as by a coding agent: they are read
-- again at once, what the user has not saved is kept, and the new lines light up for a moment.
local Merge = require('livemerge.merge')
local Util = require('livemerge.util')

local M = {}
local config = { fade_ms = 4000, use_disk_key = nil }
local api = vim.api
local changed_ns = api.nvim_create_namespace('livemerge_changed')
local conflict_ns = api.nvim_create_namespace('livemerge_conflicts')

-- Neovim keeps no undo step for reading a longer file again ('undoreload').
local MAX_LINES = 10000
local SHOWN = 8 -- lines of the other version

local known = {} -- buffer -> its lines when it was last the same as the file
local reread = {} -- buffer -> its lines, when it was read while it was known
local before = {} -- buffer -> how it was just before it is read again
local conflicts = {} -- buffer -> mark -> the lines on disk
local gone = {} -- buffers whose file was deleted; Neovim does not look at those again
local waiting = {} -- buffers to check once the user is in normal mode
local lit = {} -- buffer -> the timer after which its new lines look normal, or false
local watchers = {} -- folder -> uv_fs_event_t
local focused = true

local function lines_of(buf)
  return api.nvim_buf_get_lines(buf, 0, -1, false)
end

local function say(text, level)
  -- Not in the middle of reading or saving a file.
  vim.schedule(function() vim.notify(text, level or vim.log.levels.INFO, { title = 'livemerge' }) end)
end

local function is_file(buf)
  return api.nvim_buf_is_valid(buf) and api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == ''
    and api.nvim_buf_get_name(buf) ~= ''
end

local function remember(buf)
  if not is_file(buf) then return end
  if vim.bo[buf].modified then return end -- `:write` to another file
  known[buf] = api.nvim_buf_line_count(buf) <= MAX_LINES and lines_of(buf) or nil
end

---------------------------------------------------------------------------
-- What is shown
---------------------------------------------------------------------------

--- The new lines look normal again a while after the user could see them.
local function fade(buf)
  if lit[buf] ~= false or not focused or #vim.fn.win_findbuf(buf) == 0 then return end
  local timer = assert(vim.uv.new_timer())
  lit[buf] = timer
  timer:start(config.fade_ms, 0, vim.schedule_wrap(function()
    timer:close()
    if lit[buf] ~= timer then return end
    lit[buf] = nil
    if api.nvim_buf_is_valid(buf) then api.nvim_buf_clear_namespace(buf, changed_ns, 0, -1) end
  end))
end

local function light_up(buf, ranges)
  local any = false
  for _, range in ipairs(ranges) do
    for row = range[1], range[2] - 1 do
      any = true
      api.nvim_buf_set_extmark(buf, changed_ns, row, 0, { line_hl_group = 'LiveMergeChanged' })
    end
  end
  if not any then return end
  lit[buf] = false
  fade(buf)
end

local function in_normal()
  return api.nvim_get_mode().mode:find '^[nc]' ~= nil
end

--- Mark the user's lines from `from` to `to`, with those on disk below them.
local function mark_conflict(buf, from, to, theirs, id)
  local rows = { { { ' the version on disk', 'LiveMergeConflictHint' } } }
  if #theirs == 0 then rows[1][1][1] = ' deleted on disk' end
  if config.use_disk_key and in_normal() then
    vim.list_extend(rows[1], { { ' · ', 'LiveMergeConflictHint' }, { config.use_disk_key, 'LiveMergeKey' },
      { ' uses it', 'LiveMergeConflictHint' } })
  end
  for i = 1, #theirs > SHOWN and SHOWN - 1 or #theirs do
    rows[#rows + 1] = { { theirs[i] == '' and ' ' or (theirs[i]:gsub('\t', (' '):rep(vim.bo[buf].tabstop))), 'LiveMergeConflictText' } }
  end
  if #theirs > SHOWN then rows[#rows + 1] = { { (' +%d more'):format(#theirs - SHOWN + 1), 'LiveMergeConflictHint' } } end
  local last = api.nvim_buf_line_count(buf)
  id = api.nvim_buf_set_extmark(buf, conflict_ns, math.min(from, last), 0, {
    id = id, end_row = math.min(to, last), end_col = 0, right_gravity = false, end_right_gravity = true,
    hl_group = to > from and 'LiveMergeConflict' or nil, hl_eol = true,
  })
  -- Lines hang on a line, so they have a mark of their own.
  api.nvim_buf_set_extmark(buf, conflict_ns, math.max(0, math.min(to, last) - 1), 0, { id = id + 1000000, virt_lines = rows })
  conflicts[buf] = conflicts[buf] or {}
  conflicts[buf][id] = theirs
end

--- The conflicts of a buffer in order: { id, from, to, theirs }.
local function conflicts_of(buf)
  local out = {}
  for id, theirs in pairs(conflicts[buf] or {}) do
    local mark = api.nvim_buf_get_extmark_by_id(buf, conflict_ns, id, { details = true })
    if mark[1] then out[#out + 1] = { id = id, from = mark[1], to = math.max(mark[1], mark[3].end_row), theirs = theirs } end
  end
  table.sort(out, function(a, b) return a.from < b.from end)
  return out
end

local function forget_conflicts(buf)
  conflicts[buf] = nil
  if api.nvim_buf_is_valid(buf) then api.nvim_buf_clear_namespace(buf, conflict_ns, 0, -1) end
end

--- Replace the user's lines at the cursor, or else the next ones that also changed on disk,
--- by the lines on disk.
function M.use_disk()
  local buf, row = api.nvim_get_current_buf(), api.nvim_win_get_cursor(0)[1] - 1
  local all, found = conflicts_of(buf), nil
  for _, conflict in ipairs(all) do
    if not found and row < math.max(conflict.to, conflict.from + 1) then found = conflict end
  end
  found = found or all[1]
  if not found then return say 'None of your changes here conflict with the file on disk' end
  api.nvim_buf_set_lines(buf, found.from, found.to, false, found.theirs)
  api.nvim_buf_del_extmark(buf, conflict_ns, found.id)
  api.nvim_buf_del_extmark(buf, conflict_ns, found.id + 1000000)
  conflicts[buf][found.id] = nil
  api.nvim_win_set_cursor(0, { math.min(found.from + 1, api.nvim_buf_line_count(buf)), 0 })
end

---------------------------------------------------------------------------
-- Reading again
---------------------------------------------------------------------------

local function snapshot(buf)
  local views = {}
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do views[win] = api.nvim_win_call(win, vim.fn.winsaveview) end
  return { lines = lines_of(buf), views = views, conflicts = conflicts_of(buf) }
end

--- Each cursor stays on its line of text, and that where it is on the screen.
local function restore_views(views, old, new)
  for win, view in pairs(views) do
    if api.nvim_win_is_valid(win) then
      local line, now = math.min(view.lnum, #old), nil
      while line > 0 and not now do
        now = Util.follow_lines(old, new, line, line)
        line = line - 1
      end
      now = now or 1
      view.topline, view.lnum = math.max(1, view.topline + now - view.lnum), now
      api.nvim_win_call(win, function() vim.fn.winrestview(view) end)
    end
  end
end

--- Only touch the lines that differ, in the undo step of the reading.
local function rewrite(buf, old, new)
  local hunks = Merge.hunks(old, new)
  if #hunks == 0 then return end
  api.nvim_buf_call(buf, function() pcall(vim.cmd.undojoin) end)
  for i = #hunks, 1, -1 do
    local lo, hi, from, to = unpack(hunks[i])
    api.nvim_buf_set_lines(buf, lo, hi, false, vim.list_slice(new, from + 1, to))
  end
end

--- The file was read again.
local function put_together(buf, was)
  local base, theirs = known[buf], lines_of(buf)
  remember(buf)
  if not base or not was.lines or #theirs > MAX_LINES then return end
  local merged = Merge.merge(base, was.lines, theirs)
  rewrite(buf, theirs, merged.lines)
  restore_views(was.views, was.lines, merged.lines)
  api.nvim_buf_clear_namespace(buf, changed_ns, 0, -1)
  light_up(buf, merged.changed)

  forget_conflicts(buf)
  for _, new in ipairs(merged.conflicts) do mark_conflict(buf, new.from, new.to, new.theirs) end
  -- Those from before are still there, unless the file changed there again.
  for _, old in ipairs(was.conflicts) do
    local from, to = old.from, old.to
    if to > from then
      from, to = Util.follow_lines(was.lines, merged.lines, from + 1, to)
      if from then from = from - 1 end
    end
    local again = not from or vim.iter(merged.conflicts):any(function(new) return from <= new.to and to >= new.from end)
    if not again then mark_conflict(buf, from, to, old.theirs) end
  end

  local name = vim.fs.basename(api.nvim_buf_get_name(buf))
  if #merged.conflicts > 0 then
    say(('%s changed on disk where you changed it too. Your lines are kept%s'):format(name,
      config.use_disk_key and ', ' .. config.use_disk_key .. ' uses the others' or ''))
  elseif not vim.deep_equal(merged.lines, theirs) then
    say(name .. ' changed on disk, your unsaved changes are kept')
  end
end

--- Read the files again that changed. In the middle of typing or selecting that would
--- pull the text away, so it waits.
local function check()
  if not next(waiting) or api.nvim_get_mode().mode ~= 'n' or vim.fn.getcmdwintype() ~= ''
    or vim.fn.reg_executing() ~= '' then return end
  local bufs = waiting
  waiting = {}
  for buf in pairs(bufs) do
    -- Neovim would have to ask about changes in a file that is too large.
    if is_file(buf) and (known[buf] or not vim.bo[buf].modified) then
      -- Without changes of the user's, 'autoread' does not ask first.
      if not vim.bo[buf].modified then before[buf] = snapshot(buf) end
      local back = gone[buf] and vim.uv.fs_stat(api.nvim_buf_get_name(buf)) and not vim.bo[buf].modified
      local ok, err = pcall(api.nvim_buf_call, buf, function() vim.cmd(back and 'silent edit' or 'checktime ' .. buf) end)
      if back then gone[buf] = nil end
      before[buf] = nil
      if not ok then say(tostring(err), vim.log.levels.ERROR) end
    end
  end
end

---------------------------------------------------------------------------
-- Watching
---------------------------------------------------------------------------

local function path_of(buf)
  local name = api.nvim_buf_get_name(buf)
  return vim.uv.fs_realpath(name) or vim.fs.normalize(name)
end

local check_soon = Util.debounce(100, check)

local function changed_in(folder, name)
  for _, buf in ipairs(api.nvim_list_bufs()) do
    local path = is_file(buf) and path_of(buf)
    if path and (name and path == vim.fs.joinpath(folder, name) or not name and vim.fs.dirname(path) == folder) then
      waiting[buf] = true
    end
  end
  if next(waiting) then check_soon() end
end

--- Watch the folders of the open files. A file itself is often replaced by a new one.
local watch = Util.debounce(50, function()
  local wanted = {}
  for _, buf in ipairs(api.nvim_list_bufs()) do
    if is_file(buf) then wanted[vim.fs.dirname(path_of(buf))] = true end
  end
  for folder, watcher in pairs(watchers) do
    if not wanted[folder] then
      watcher:close()
      watchers[folder] = nil
    end
  end
  for folder in pairs(wanted) do
    if not watchers[folder] and vim.uv.fs_stat(folder) then
      local watcher = assert(vim.uv.new_fs_event())
      -- When that is not possible, Neovim still looks when it gets the focus.
      if watcher:start(folder, {}, vim.schedule_wrap(function(_, name) changed_in(folder, name) end)) then
        watchers[folder] = watcher
      else
        watcher:close()
      end
    end
  end
end)

local function highlights()
  local function tint(name, group, amount, link)
    local bg = Util.tint('Normal', group, amount)
    Util.set_computed_hl(name, bg and { bg = bg } or { link = link })
  end
  tint('LiveMergeChanged', 'DiagnosticOk', 0.25, 'DiffAdd')
  tint('LiveMergeConflict', 'DiagnosticWarn', 0.2, 'DiffChange')
  Util.set_computed_hl('LiveMergeConflictText', { link = 'DiffDelete' })
  Util.set_computed_hl('LiveMergeConflictHint', { link = 'DiagnosticWarn' })
  Util.set_computed_hl('LiveMergeKey', { link = 'Special' })
end

--- `use_disk_key` is a normal mode mapping for `use_disk()`, also shown at conflicts;
--- `fade_ms` is how long changed lines stay lit.
---@param opts? { use_disk_key?: string, fade_ms?: integer }
function M.setup(opts)
  config = vim.tbl_extend('force', config, opts or {})
  if config.use_disk_key then
    vim.keymap.set('n', config.use_disk_key, M.use_disk, { desc = 'Use the lines on disk instead of mine' })
  end
  -- Without a UI nobody is looking, as when a script or an agent runs Neovim.
  if #api.nvim_list_uis() == 0 then return end
  highlights()
  local group = api.nvim_create_augroup('livemerge', { clear = true })
  local function on(event, fn, nested)
    api.nvim_create_autocmd(event, { group = group, nested = nested, callback = fn })
  end
  for _, buf in ipairs(api.nvim_list_bufs()) do remember(buf) end
  watch()
  on('ColorScheme', highlights)
  on('BufReadPost', function(ev)
    local buf = ev.buf
    if known[buf] then
      -- When it is read because it changed on disk, the lines from before are still needed.
      reread[buf] = lines_of(buf)
      vim.schedule(function()
        if reread[buf] then known[buf], reread[buf] = #reread[buf] <= MAX_LINES and reread[buf] or nil, nil end
      end)
    else
      remember(buf)
    end
    watch()
  end)
  on('FileChangedShell', function(ev)
    local reason = vim.v.fcs_reason
    if reason == 'deleted' then
      -- Neovim's own message can ask for a key.
      gone[ev.buf], vim.v.fcs_choice = true, ''
      say(vim.fs.basename(api.nvim_buf_get_name(ev.buf)) .. ' was deleted on disk, it is still open here')
      return
    end
    if reason == 'mode' or vim.bo[ev.buf].modified and not known[ev.buf] then
      vim.v.fcs_choice = 'ask'
      return
    end
    before[ev.buf] = snapshot(ev.buf)
    vim.v.fcs_choice = 'reload'
  end)
  on('FileChangedShellPost', function(ev)
    local was = before[ev.buf]
    before[ev.buf], reread[ev.buf] = nil, nil
    if vim.bo[ev.buf].modified or not is_file(ev.buf) then return end
    if not was then
      -- By 'autoread', so it had no changes, and the views moved as little as they could.
      was = snapshot(ev.buf)
      was.lines, was.conflicts = known[ev.buf], {}
    end
    put_together(ev.buf, was)
  end)
  -- Before the user's version goes over the one on disk.
  on('BufWritePre', function(ev)
    if is_file(ev.buf) and vim.bo[ev.buf].modified then vim.cmd('silent! checktime ' .. ev.buf) end
  end, true)
  on('BufWritePost', function(ev)
    remember(ev.buf)
    if not vim.bo[ev.buf].modified then forget_conflicts(ev.buf) end
    watch()
  end)
  on({ 'BufFilePost', 'BufUnload' }, function(ev)
    if ev.event == 'BufUnload' then
      for _, of in ipairs { known, reread, gone, conflicts, lit, waiting } do of[ev.buf] = nil end
    end
    vim.schedule(watch)
  end)
  local was_normal = in_normal()
  on('ModeChanged', function()
    if next(waiting) then check_soon() end
    if in_normal() == was_normal then return end
    was_normal = not was_normal
    for buf in pairs(conflicts) do
      for _, conflict in ipairs(api.nvim_buf_is_valid(buf) and conflicts_of(buf) or {}) do
        mark_conflict(buf, conflict.from, conflict.to, conflict.theirs, conflict.id)
      end
    end
  end)
  on('BufWinEnter', function(ev) fade(ev.buf) end)
  on('FocusLost', function() focused = false end)
  on('FocusGained', function()
    focused = true
    for buf in pairs(lit) do fade(buf) end
  end)
end

return M
