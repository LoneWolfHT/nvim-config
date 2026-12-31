-- by LandarVargan (AI-written), MIT
-- Neoscroll: smooth animated scrolling for the standard scroll motions.
vim.pack.add { 'https://github.com/karb94/neoscroll.nvim' }

local neoscroll = require 'neoscroll'
local neoscroll_logic = require 'neoscroll.logic'
local neoscroll_window = require 'neoscroll.window'

neoscroll.setup {
  -- Keys to animate (mapped in normal, visual and select modes). The half/full
  -- page scrolls are wrapped below; `zt`, `zz`, `zb`, `<C-y>` and `<C-e>` keep
  -- Neoscroll's own mappings.
  mappings = { '<C-y>', '<C-e>', 'zt', 'zz', 'zb' },

  hide_cursor = true, -- Hide the cursor during a scroll animation
  stop_eof = true, -- Stop at the end of the file when scrolling down
  respect_scrolloff = false, -- Don't stop early at the scrolloff margin
  cursor_scrolls_alone = true, -- Keep moving the cursor once the window hits a limit
  duration_multiplier = 1.0, -- Global animation speed
  easing = 'linear', -- Constant speed (alternatives: sine, quadratic, cubic, ...)
  ignored_events = { 'WinScrolled', 'CursorMoved' },
  -- Those events are lost, not delayed, so tell others (quilt.lua) when a scroll ends.
  post_hook = function() vim.api.nvim_exec_autocmds('User', { pattern = 'NeoscrollPost' }) end,

  -- Leave performance mode off. faster.nvim already disables treesitter and
  -- syntax on big/long-line buffers; Neoscroll's teardown re-enables both,
  -- which would undo faster.nvim there. For an in-between case, use
  -- :NeoscrollEnableBufferPM / :NeoscrollDisableBufferPM on that buffer.
  performance_mode = false,
}

-- Recentering scroll keys: an animated `zz` takes the place of a page scroll
-- (no page scrolling happens) only when the cursor has a real offset from
-- center in the scroll's direction:
--   up   (<C-u>, <C-b>) while the cursor is well above center
--   down (<C-d>, <C-f>) while the cursor is well below center
-- "Real" means past the scrolloff margin, or at least one line (what
-- `<C-y>`/`<C-e>` move by). Scroll clamping leaves the cursor only a row or two
-- off center; recentering that would consume a whole scroll press. Once
-- centered, the next Ctrl press scrolls as usual. `zz` can be a no-op at a file
-- edge; Neoscroll's own scroll-limit check catches that so the keypress scrolls
-- instead of retrying `zz` forever. `<C-y>`/`<C-e>` are left alone: they move
-- the view without the cursor and repeat too often for this to be useful.
-- Calls mirror Neoscroll's defaults.
local function scroll_with_recenter(key, direction, scroll)
  vim.keymap.set({ 'n', 'v', 'x' }, key, function()
    -- Never substitute a `zz` autocenter in a diff window: the two panes
    -- hold different cursor lines (inserted/deleted lines differ), so
    -- centering on this pane's cursor scrolls the view around the wrong
    -- pane's cursor and leaves the panes looking out of sync. A plain
    -- page scroll moves the cursor and, via 'cursorbind', its counterpart
    -- in the other pane, keeping both in step.
    if not vim.wo.diff then
      local center = math.ceil(vim.api.nvim_win_get_height(0) / 2)
      local lines = vim.fn.winline() - center
      local threshold = math.max(neoscroll_window.scrolloff(), 1)
      if (direction == 'up' and lines < -threshold) or (direction == 'down' and lines > threshold) then
        local data = neoscroll_window.get_data(0)
        if neoscroll_logic.who_scrolls(data, false, lines) then
          neoscroll.zz { half_win_duration = 250 }
          return
        end
      end
    end
    scroll()
  end)
end

scroll_with_recenter('<C-u>', 'up', function() neoscroll.ctrl_u { duration = 250 } end)
scroll_with_recenter('<C-b>', 'up', function() neoscroll.ctrl_b { duration = 450 } end)
scroll_with_recenter('<C-d>', 'down', function() neoscroll.ctrl_d { duration = 250 } end)
scroll_with_recenter('<C-f>', 'down', function() neoscroll.ctrl_f { duration = 450 } end)

-- Telescope preview: smooth-scroll `<C-u>`/`<C-d>` (and friends) instead of
-- jumping half a page. Neoscroll ships `telescope_scroll_fn` for exactly this;
-- inject it as the default `scroll_fn` for every buffer previewer (file, grep,
-- qflist) by wrapping the shared constructor.
do
  local ok, buffer_previewer = pcall(require, 'telescope.previewers.buffer_previewer')
  if ok and buffer_previewer.new_buffer_previewer then
    local orig_new = buffer_previewer.new_buffer_previewer
    buffer_previewer.new_buffer_previewer = function(opts)
      opts = opts or {}
      opts.scroll_fn = opts.scroll_fn or neoscroll.telescope_scroll_fn
      return orig_new(opts)
    end
  end
end

-- Telescope preview: keep treesitter-context's sticky header working in the
-- preview window. The context plugin already runs in multiwindow mode (see
-- Section 9); it just needs a nudge when a new preview buffer loads.
vim.api.nvim_create_autocmd('User', {
  pattern = 'TelescopePreviewerLoaded',
  callback = function()
    local ok, tscontext = pcall(require, 'treesitter-context')
    if ok then
      -- Update synchronously so the sticky lines match the previewed buffer.
      pcall(tscontext.update)
    end
  end,
})
