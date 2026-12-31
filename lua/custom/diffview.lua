-- by LandarVargan (AI-written), MIT
-- Helpers for the Diffview setup: VSCode-like hunk staging, a whitespace
-- toggle, fold text for collapsed unchanged regions, and hiding precognition
-- hints while a diff view is active.

local M = {}

local actions = require 'diffview.actions'
local lib = require 'diffview.lib'
local RevType = require('diffview.vcs.rev').RevType
local File = require('diffview.vcs.file').File

-- Whether Diffview hid precognition.nvim's hints, so they are only restored if
-- this module was the one that turned them off.
local precognition_hidden = false

local function notify(message, level) vim.notify('Diffview: ' .. message, level or vim.log.levels.WARN) end

-- A file whose buffer is usable as a diff source/target. Nulled files (new or
-- binary entries) share the plugin's null buffer and must be handled as a whole.
local function usable(file) return file and not file.nulled and file.bufnr ~= File.NULL_FILE.bufnr and file:is_valid() end

-- Return the two files of the current 2-way diff, or nil.
local function current_pair()
  local view = lib.get_current_view()
  local entry = view and view.cur_entry
  local layout = entry and entry.layout
  if not layout or not layout.a or not layout.b then return nil end
  return layout.a.file, layout.b.file
end

-- The range selected in visual mode, or an empty string.
local function visual_range()
  if vim.api.nvim_get_mode().mode:match '^[vV\22]' then
    local first, last = vim.fn.line '.', vim.fn.line 'v'
    if first > last then
      first, last = last, first
    end
    return ('%d,%d'):format(first, last)
  end
  return ''
end

local function apply_hunk(command, target)
  local range = visual_range()
  vim.cmd((range ~= '' and (range .. ' ') or '') .. command .. ' ' .. target)
  if range ~= '' then vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<esc>', true, false, true), 'n', false) end
end

local function write_buf(bufnr)
  if bufnr and vim.api.nvim_buf_is_valid(bufnr) then vim.api.nvim_buf_call(bufnr, function() vim.cmd 'silent write' end) end
end

function M.stage_hunk()
  local a, b = current_pair()
  if not (a and b) then return notify 'not in a 2-way diff' end
  if vim.api.nvim_get_current_buf() ~= b.bufnr then return notify 'put the cursor on the working-tree side' end
  if b.rev.type ~= RevType.LOCAL or a.rev.type ~= RevType.STAGE then return notify 'staging is only available in the Changes view' end

  -- New/untracked files use the shared null buffer on the index side; stage
  -- the whole entry instead of a single hunk.
  if a.nulled then return actions.toggle_stage_entry() end
  if not (usable(a) and usable(b)) then return notify 'diff buffer unavailable, refreshing' end

  apply_hunk('diffput', a.bufnr)
  write_buf(a.bufnr)
end

function M.unstage_hunk()
  local a, b = current_pair()
  if not (a and b) then return notify 'not in a 2-way diff' end
  if vim.api.nvim_get_current_buf() ~= b.bufnr then return notify 'put the cursor on the index side' end
  if b.rev.type ~= RevType.STAGE then return notify 'unstaging is only available in the Staged changes view' end
  -- A file added to the index has no HEAD counterpart: unstage the whole entry.
  if a.nulled then return actions.toggle_stage_entry() end
  if not (usable(a) and usable(b)) then return notify 'diff buffer unavailable, refreshing' end

  apply_hunk('diffget', a.bufnr)
  write_buf(b.bufnr)
end

function M.revert_hunk()
  local a, b = current_pair()
  if not (a and b) then return notify 'not in a 2-way diff' end
  if vim.api.nvim_get_current_buf() ~= b.bufnr then return notify 'put the cursor on the working-tree side' end
  if b.rev.type ~= RevType.LOCAL then return notify 'reverting is only available in the Changes view' end
  -- An untracked file has no index counterpart: discard the whole file.
  if a.nulled then return actions.restore_entry() end
  if not (usable(a) and usable(b)) then return notify 'diff buffer unavailable, refreshing' end

  apply_hunk('diffget', a.bufnr)
  write_buf(b.bufnr)
end

function M.toggle_stage_file() return actions.toggle_stage_entry() end

function M.discard_file() return actions.restore_entry() end

-- Hide precognition.nvim's motion hints while the diff view is active. The
-- hints are global, so remember whether we were the ones who hid them.
function M.hide_precognition()
  local ok, precognition = pcall(require, 'precognition')
  if not ok or not precognition.is_visible() then return end
  precognition.hide()
  precognition_hidden = true
end

function M.restore_precognition()
  if not precognition_hidden then return end
  precognition_hidden = false
  local ok, precognition = pcall(require, 'precognition')
  if ok then precognition.show() end
end

-- Cycle whitespace handling: off (default) -> trim (ignore trailing) -> all -> off.
local whitespace_modes = { 'off', 'trim', 'all' }
local whitespace_flags = { off = nil, trim = 'iwhiteeol', all = 'iwhiteall' }

function M.toggle_whitespace()
  local diffopt = vim.opt.diffopt:get()
  local current = 'off'
  if vim.tbl_contains(diffopt, 'iwhiteall') then
    current = 'all'
  elseif vim.tbl_contains(diffopt, 'iwhiteeol') then
    current = 'trim'
  end

  local next_mode = 'off'
  for i, mode in ipairs(whitespace_modes) do
    if mode == current then next_mode = whitespace_modes[i % #whitespace_modes + 1] end
  end

  vim.opt.diffopt:remove { 'iwhite', 'iwhiteeol', 'iwhiteall' }
  local flag = whitespace_flags[next_mode]
  if flag then vim.opt.diffopt:append(flag) end
  pcall(vim.cmd, 'diffupdate')
  notify('whitespace: ' .. next_mode, vim.log.levels.INFO)
end

-- Scroll by one mouse-wheel step. Neovim scrolls the window under the pointer
-- without making it current, and 'scrollbind' only follows scrolling of the
-- current window: wheeling over the side without the cursor moved that side
-- alone and the panes drifted apart. Focus a hovered diff window first so
-- 'scrollbind' keeps both sides aligned; other windows (e.g. the file panel)
-- keep the default behaviour of scrolling under the pointer.
function M.scroll_wheel(down, page)
  local cmd
  if page then
    cmd = 'normal! ' .. vim.keycode(down and '<C-f>' or '<C-b>')
  else
    local step = tonumber((vim.o.mousescroll or ''):match 'ver:(%d+)') or 3
    cmd = ('normal! %d%s'):format(step, vim.keycode(down and '<C-e>' or '<C-y>'))
  end

  local hovered = vim.fn.getmousepos().winid
  if hovered ~= 0 and hovered ~= vim.api.nvim_get_current_win() and vim.api.nvim_win_is_valid(hovered) then
    if vim.api.nvim_get_option_value('diff', { win = hovered }) then
      vim.api.nvim_set_current_win(hovered)
    else
      vim.api.nvim_win_call(hovered, function() vim.cmd(cmd) end)
      return
    end
  end
  vim.cmd(cmd)
end

-- Find the tallest diff window of the current view (same target that
-- `actions.scroll_view` scrolls) so keyboard scrolls from the file panels can
-- drive the viewed diff instead of the file list.
---@return integer|nil winid
local function diff_target_win()
  local ok, view = pcall(lib.get_current_view)
  if not ok or not view then return nil end
  local layout = view.cur_layout
  if not layout or not layout.windows then return nil end
  local utils_ok, utils = pcall(require, 'diffview.utils')
  local max, target = -1, nil
  for _, win in ipairs(layout.windows) do
    local id = win and win.id or win
    if id and vim.api.nvim_win_is_valid(id) then
      local height = 0
      if utils_ok and utils.win_content_height then
        local h_ok, h = pcall(utils.win_content_height, id)
        if h_ok and type(h) == 'number' then height = h end
      else
        height = vim.api.nvim_win_get_height(id)
      end
      if height > max then
        max = height
        target = id
      end
    end
  end
  return target
end

-- Smooth-scroll the viewed diff (via neoscroll on the target window) without
-- moving the file-panel cursor. Falls back to Diffview's instant
-- `scroll_view` when neoscroll or a diff target is unavailable.
---@param distance number lines (integer) or window fractions (float), like `scroll_view`
---@param duration integer animation length in ms
function M.scroll_view_smooth(distance, duration)
  return function()
    local target = diff_target_win()
    local ok, neoscroll = pcall(require, 'neoscroll')
    if target and ok and neoscroll.scroll then
      -- The cursor of the diff goes along, like when scrolling in the diff itself.
      -- Left behind, it lets the text scroll out at the end of the file, which
      -- jumps back as soon as the window is entered.
      local ok_scroll = pcall(neoscroll.scroll, distance, { move_cursor = true, duration = duration, winid = target })
      if ok_scroll then return end
    end
    actions.scroll_view(distance)()
  end
end

-- Scroll the viewed diff horizontally without moving the file-panel cursor.
-- 'scrollbind' only follows vertical scrolling, so scroll one pane by a
-- telescope-style half-page step and copy its resulting leftcol to the others;
-- applying the same count to every pane would let narrow/wide panes drift.
---@param direction integer -1 for left, 1 for right
function M.scroll_view_horizontal(direction)
  return function()
    local target = diff_target_win()
    if not target then return end
    local count = math.max(1, math.floor(vim.api.nvim_win_get_width(target) / 2))
    local key = direction < 0 and 'zh' or 'zl'
    local desired = vim.api.nvim_win_call(target, function()
      vim.cmd('normal! ' .. count .. key)
      return vim.fn.winsaveview().leftcol
    end)

    local ok, view = pcall(lib.get_current_view)
    if not ok or not view or not view.cur_layout or not view.cur_layout.windows then return end
    for _, win in ipairs(view.cur_layout.windows) do
      local id = win and win.id or win
      if id and id ~= target and vim.api.nvim_win_is_valid(id) and vim.api.nvim_get_option_value('diff', { win = id }) then
        vim.api.nvim_win_call(id, function()
          local saved = vim.fn.winsaveview()
          saved.leftcol = desired
          vim.fn.winrestview(saved)
        end)
      end
    end
  end
end

-- Recenter the viewed diff (`zt`/`zz`/`zb`) on its own cursor while focus
-- stays in the file panel. Falls back to focusing the target briefly.
-- Neoscroll's `zt`/`zz`/`zb` ignore `winid` when computing how far to
-- scroll (they read `winline()`/`winheight()` of the current window), so
-- from the panel they scroll by a panel-derived amount. Compute the line
-- count inside the target window instead, then animate that scroll.
---@param kind 'zt'|'zz'|'zb'
function M.recenter_view(kind)
  return function()
    local target = diff_target_win()
    local ok, neoscroll = pcall(require, 'neoscroll')
    if target and ok and neoscroll.scroll then
      -- NOTE: nvim_win_call returns only the callback's first value, so
      -- pack both results into a table.
      local measured = vim.api.nvim_win_call(target, function()
        local winline = vim.fn.winline()
        local h = vim.fn.winheight(0)
        local scrolloff = vim.wo.scrolloff
        if scrolloff < 0 then scrolloff = vim.o.scrolloff end
        local count
        if kind == 'zt' then
          count = (winline - 1) - scrolloff
        elseif kind == 'zb' then
          count = -(h - winline) + scrolloff
        else -- zz
          count = winline - math.ceil(h / 2)
        end
        return { count = count, height = h }
      end)
      local lines, height = measured.count, measured.height
      if lines and lines ~= 0 then
        local duration = math.floor(250 * (math.abs(lines) / (height / 2)) + 0.5)
        local ok_scroll = pcall(neoscroll.scroll, lines, { move_cursor = false, duration = duration, winid = target })
        if ok_scroll then return end
      end
    end
    if target then vim.api.nvim_win_call(target, function() vim.cmd('normal! ' .. kind) end) end
  end
end

-- Open the entry under the cursor in a file list. Diffview also reloads the one that
-- is open already, which loses the scroll position.
function M.select_entry()
  local view = lib.get_current_view()
  if view and view.panel:is_focused() and view.cur_layout:is_valid() then
    local item = view.panel:get_item_at_cursor()
    if item and item.files and view.panel.single_file then item = item.files[1] end
    if item and item == view.cur_entry then return end
  end
  actions.select_entry()
end

-- VSCode labels collapsed unchanged regions with their line count.
function M.foldtext()
  local count = vim.v.foldend - vim.v.foldstart + 1
  return ('  %d unchanged line%s'):format(count, count == 1 and '' or 's')
end

-- Diffview colours both sides of a diff through the theme's Diff* groups, which
-- are faint and the same on both. Like VSCode, the old side is red and the new
-- one green instead: lightly for a changed line, strongly for the words in it.
local function mix(from, to, amount)
  local out = 0
  for shift = 16, 0, -8 do
    local a, b = bit.band(bit.rshift(from, shift), 255), bit.band(bit.rshift(to, shift), 255)
    out = out * 256 + math.floor(a + (b - a) * amount + 0.5)
  end
  return out
end

local function set_highlights()
  local dark = vim.o.background == 'dark'
  local bg = vim.api.nvim_get_hl(0, { name = 'Normal', link = false }).bg or (dark and 0x000000 or 0xffffff)
  for side, color in pairs { Old = 0xf85149, New = 0x2ea043 } do
    vim.api.nvim_set_hl(0, 'CustomDiffLine' .. side, { bg = mix(bg, color, 0.32) })
    vim.api.nvim_set_hl(0, 'CustomDiffText' .. side, { bg = mix(bg, color, 0.65) })
  end
end

set_highlights()
vim.api.nvim_create_autocmd('ColorScheme', {
  group = vim.api.nvim_create_augroup('custom-diffview-colors', { clear = true }),
  callback = set_highlights,
})

-- Called from the `view_post_layout` hook, before entries copy `winopts` into
-- their files. DiffDelete is the filler for lines that only the other side has.
function M.use_side_highlights(view)
  local sides = view.winopts and view.winopts.diff2
  if not sides then return end
  for name, side in pairs { a = 'Old', b = 'New' } do
    sides[name] = sides[name] or {}
    sides[name].winhl = {
      'DiffAdd:CustomDiffLine' .. side,
      'DiffChange:CustomDiffLine' .. side,
      'DiffText:CustomDiffText' .. side,
      'DiffTextAdd:CustomDiffText' .. side,
      'DiffDelete:DiffviewDiffDeleteDim',
    }
  end
end

-- Give the side with the cursor (the new one from the file list) all the room of
-- both, or share it equally again. Diffview needs both windows, so the other side
-- keeps one column, or one line when they are stacked. The file list keeps its size.
function M.toggle_one_side()
  local view = lib.get_current_view()
  local layout = view and view.cur_layout
  if not layout or not layout.a or not layout.b or layout.c or not layout:is_valid() then return notify 'not in a 2-way diff' end
  local win, other = layout.b.id, layout.a.id
  if vim.api.nvim_get_current_win() == other then
    win, other = other, win
  end
  local stacked = vim.api.nvim_win_get_position(win)[2] == vim.api.nvim_win_get_position(other)[2]
  local get = stacked and vim.api.nvim_win_get_height or vim.api.nvim_win_get_width
  local set = stacked and vim.api.nvim_win_set_height or vim.api.nvim_win_set_width
  local least = stacked and (vim.wo[other].winbar ~= '' and 2 or 1) or 1
  local both = get(win) + get(other)
  set(win, get(other) <= least and math.floor(both / 2) or both - least)
end

-- Diff only the current file, like a plain :DiffviewOpen but without the list.
function M.open_current_file()
  local path = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= '' or path == '' then return notify 'this buffer is not a file' end
  local real = vim.uv.fs_realpath(path) or path
  local ok, status = pcall(function()
    return vim.system({ 'git', '--no-optional-locks', 'status', '--porcelain', '--', real },
      { cwd = vim.fs.dirname(real), text = true }):wait()
  end)
  if not ok or status.code ~= 0 then return notify 'this file is not in a git repository' end
  if status.stdout == '' then
    return notify(vim.bo.modified and 'no saved changes in this file' or 'no changes in this file', vim.log.levels.INFO)
  end
  local before = lib.get_current_view()
  vim.cmd.DiffviewOpen { args = { '--', vim.fn.fnameescape(real) } }
  if lib.get_current_view() ~= before then vim.cmd.DiffviewToggleFiles() end
end

return M
