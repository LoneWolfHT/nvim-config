-- by LandarVargan (AI-written), MIT
-- Mouse-wheel scrolling that doesn't change where you're editing.
--
-- Wheel events are consumed and replayed as <C-e>/<C-y> so the view moves on
-- its own. Neovim always keeps the cursor inside the visible window, so once
-- the view passes it the cursor gets dragged along; we remember the original
-- position and restore it on the next real keypress, recentering the view with
-- `zz`. Mouse clicks and drags choose the cursor position themselves and cancel
-- the pending restore.

local M = {}

local mouse_names = {
  '<LeftMouse>',
  '<RightMouse>',
  '<MiddleMouse>',
  '<LeftDrag>',
  '<RightDrag>',
  '<MiddleDrag>',
  '<LeftRelease>',
  '<RightRelease>',
  '<MiddleRelease>',
  '<ScrollWheelUp>',
  '<ScrollWheelDown>',
  '<ScrollWheelLeft>',
  '<ScrollWheelRight>',
}
local mouse_codes = vim.tbl_map(vim.keycode, mouse_names)

local wheel_up = vim.keycode '<ScrollWheelUp>'
local wheel_down = vim.keycode '<ScrollWheelDown>'
local page_wheels = {
  vim.keycode '<S-ScrollWheelUp>',
  vim.keycode '<S-ScrollWheelDown>',
  vim.keycode '<C-ScrollWheelUp>',
  vim.keycode '<C-ScrollWheelDown>',
}

local pending = {} -- [winid] = { lnum, col } captured on the first wheel event

local function contains(key, code) return key:find(code, 1, true) ~= nil end

local function hovered_win()
  local winid = vim.fn.getmousepos().winid
  if winid and winid > 0 and vim.api.nvim_win_is_valid(winid) then return winid end
  return vim.api.nvim_get_current_win()
end

local function is_page(key)
  for _, code in ipairs(page_wheels) do
    if contains(key, code) then return true end
  end
  return false
end

local function scroll(winid, down, page)
  if not vim.api.nvim_win_is_valid(winid) then return false end
  local buftype = vim.bo[vim.api.nvim_win_get_buf(winid)].buftype
  if buftype == 'terminal' or buftype == 'prompt' then return false end

  -- Remember the editing position before Neovim has a chance to drag it.
  if not pending[winid] then
    local pos = vim.api.nvim_win_get_cursor(winid)
    pending[winid] = { lnum = pos[1], col = pos[2] }
  end

  local step = page and vim.api.nvim_win_get_height(winid) or tonumber((vim.o.mousescroll or ''):match 'ver:(%d+)') or 3
  if step <= 0 then return false end

  local key = vim.keycode(down and '<C-e>' or '<C-y>')
  vim.api.nvim_win_call(winid, function() vim.cmd(('normal! %d%s'):format(step, key)) end)
  return true
end

local function restore()
  for winid, saved in pairs(pending) do
    pending[winid] = nil
    if vim.api.nvim_win_is_valid(winid) then
      -- Skip diff windows entirely: restoring only this pane's cursor and
      -- recentering it with `zz` leaves the counterpart cursor in the
      -- other pane where the wheel dragged it, so the panes can end up
      -- out of sync. The wheel scroll itself already stayed synced via
      -- 'scrollbind'; leaving the dragged cursor is the native behaviour.
      if not vim.api.nvim_get_option_value('diff', { win = winid }) then
        vim.api.nvim_win_call(winid, function()
          vim.api.nvim_win_set_cursor(winid, { saved.lnum, saved.col })
          vim.cmd 'normal! zz'
        end)
      end
    end
  end
end

function M.setup()
  vim.on_key(function(key, typed)
    for _, code in ipairs(mouse_codes) do
      if contains(key, code) then
        local winid = hovered_win()
        if contains(key, wheel_up) or contains(key, wheel_down) then
          if scroll(winid, contains(key, wheel_down), is_page(key)) then
            return '' -- consume: don't let Neovim's wheel move the cursor itself
          end
          return
        end
        pending[winid] = nil -- click/drag: the mouse chose the cursor position
        return
      end
    end
    -- Only real keypresses end the scroll. Plugins that simulate keys (e.g.
    -- precognition's motion hints, fed through normal!) also reach on_key,
    -- but those keys have an empty `typed` value; restoring on them snaps the
    -- view straight back and cancels the wheel scroll.
    if typed and typed ~= '' and next(pending) then restore() end
  end, vim.api.nvim_create_namespace 'mouse_scroll')
end

return M
