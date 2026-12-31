-- Derived from kickstart.nvim template; changes by LandarVargan (AI-written), MIT
-- You can add your own plugins here or in other files in this directory!
--  I promise not to create any merge conflicts in this directory :)
--
-- See the kickstart.nvim README for more information

-- Iterate over all Lua files in the plugins directory and load them.
-- `vim.fs.dir()` iteration order is unspecified and must not be relied upon.
local plugins_dir = vim.fs.joinpath(vim.fn.stdpath 'config', 'lua', 'custom', 'plugins')
for file_name, type in vim.fs.dir(plugins_dir, { follow = true }) do
  if (type == 'file' or type == 'link') and file_name:match '%.lua$' and file_name ~= 'init.lua' then
    local module = file_name:gsub('%.lua$', '')
    require('custom.plugins.' .. module)
  end
end

vim.pack.add { 'https://github.com/sindrets/diffview.nvim' }

vim.pack.add {
  'https://github.com/tris203/precognition.nvim'
}

-- Precognition renders a blank virtual line on lines with no text, which
-- looks like a broken hint and puts an extra (empty) row under the line.
-- There is no option for this, so suppress rendering entirely on
-- whitespace-only lines by wrapping the hint plan before the plugin uses it.
-- skip_render also clears any previously rendered hints (virt line and gutter
-- signs), so this works for the normal view and the pending-motion views.
local hint_plan = require 'precognition.hint_plan'
local build_hint_plan = hint_plan.build
hint_plan.build = function(ctx)
  if not ctx.current_line or not ctx.current_line:match '%S' then
    return { skip_render = true, message = nil, kind = 'none' }
  end
  return build_hint_plan(ctx)
end

require('precognition').setup {
  -- Off by default; toggle with `:Precognition toggle`.
  startVisible = false,
}

vim.pack.add({
  "https://github.com/max397574/better-escape.nvim",
})

require("better_escape").setup {
    timeout = vim.o.timeoutlen, -- after `timeout` passes, you can press the escape key and the plugin will ignore it
    default_mappings = true, -- setting this to false removes all the default mappings
    mappings = {
        -- mode = {
        --     firstkey = {
        --        secondkey = "Escape key", -- make a key press "Escape key"
        --        secondkey = false, -- disable a key
        --     },
        -- }
    }
}

-- Visual-mode display-line motion (matching init.lua's normal-mode j/k).
-- better-escape's "v" keymap covers Visual mode and is set up after init.lua's
-- mappings, overwriting them. Wrap its expr callback: a plain press gives
-- gj/gk, while its `jk` -> <Esc> sequence still fires. Select mode ("s") keeps
-- the plugin's own mapping, and other modes are untouched.
for key, motion in pairs({ j = "gj", k = "gk" }) do
    local escape_cb = vim.fn.maparg(key, "x", false, true).callback
    vim.keymap.set("x", key, function()
        local out = escape_cb and escape_cb() or key
        return out == key and motion or out
    end, { expr = true, desc = "Move one display line (or " .. key .. key .. " to escape)" })
end

-- Faster.nvim: selectively disables features (LSP, treesitter, syntax, ...)
-- for big files, long-line files, and macros. Defaults as-is. Pre-set the
-- plugin's own guard so our explicit setup() is the only one: its
-- after/plugin would otherwise call setup() again, and its require-cached
-- commands module would stay bound to the default config tables.
vim.g.loaded_faster_nvim = 1
vim.pack.add { 'https://github.com/pteroctopus/faster.nvim' }
require('faster').setup {}

local actions = require 'diffview.actions'
local diffview_helpers = require 'custom.diffview'

-- Telescope-style preview scrolling: <C-f> left, <C-k> right. These return
-- callables so they can be installed in both the diff view and the file panels.
local scroll_view_left = diffview_helpers.scroll_view_horizontal(-1)
local scroll_view_right = diffview_helpers.scroll_view_horizontal(1)

-- Keep both sides of a diff bound when scrolling with the mouse wheel. Neovim
-- scrolls the window under the pointer without making it current, and
-- 'scrollbind' only follows the current window (see custom.diffview.scroll_wheel).
-- Shift/Ctrl+wheel pages like the builtin mouse scroll.
local wheel_keymaps = {}
for _, mod in ipairs { '', 'S-', 'C-' } do
  local page = mod ~= ''
  for _, dir in ipairs { { 'Up', false }, { 'Down', true } } do
    wheel_keymaps[#wheel_keymaps + 1] = {
      'n',
      ('<%sScrollWheel%s>'):format(mod, dir[1]),
      function() diffview_helpers.scroll_wheel(dir[2], page) end,
      { desc = dir[2] and 'Scroll down' or 'Scroll up' },
    }
  end
end

-- Keyboard scrolls from the file lists drive the viewed diff (not the list
-- itself), mirroring the smooth Neoscroll motions used in the diff windows.
-- Distances/durations match `lua/custom/plugins/neoscroll.lua`: half-page for
-- `<C-u>`/`<C-d>`, full-page for `<C-b>`/`<C-S-f>`, a 0.1-window step for
-- `<C-y>`/`<C-e>`, and recenter for `zt`/`zz`/`zb`. `<c-f>`/`<c-k>` scroll
-- horizontally (telescope preview style), so full-page-down moved to `<C-S-f>`.
-- NOTE: '<c-b>'/'<c-f>'/'<c-k>' are spelled lowercase to match Diffview's
-- defaults ('<c-b>'/'<c-f>' scroll_view): its keymap merge dedupes by raw lhs
-- string, so '<C-b>' would leave both maps installed with the winner
-- decided by application order.
local panel_view_keymaps = {
  { 'n', '<cr>', diffview_helpers.select_entry, { desc = 'Open the diff for the selected entry' } },
  { 'n', 'o', diffview_helpers.select_entry, { desc = 'Open the diff for the selected entry' } },
  { 'n', 'l', diffview_helpers.select_entry, { desc = 'Open the diff for the selected entry' } },
  { 'n', '<2-LeftMouse>', diffview_helpers.select_entry, { desc = 'Open the diff for the selected entry' } },
  { 'n', '<C-u>', diffview_helpers.scroll_view_smooth(-0.5, 250), { desc = 'Scroll view up (half page)' } },
  { 'n', '<C-d>', diffview_helpers.scroll_view_smooth(0.5, 250), { desc = 'Scroll view down (half page)' } },
  { 'n', '<c-b>', diffview_helpers.scroll_view_smooth(-1, 450), { desc = 'Scroll view up (full page)' } },
  { 'n', '<C-S-f>', diffview_helpers.scroll_view_smooth(1, 450), { desc = 'Scroll view down (full page)' } },
  { 'n', '<c-f>', scroll_view_left, { desc = 'Scroll view left' } },
  { 'n', '<c-k>', scroll_view_right, { desc = 'Scroll view right' } },
  { 'n', '<C-y>', diffview_helpers.scroll_view_smooth(-0.1, 100), { desc = 'Scroll view up' } },
  { 'n', '<C-e>', diffview_helpers.scroll_view_smooth(0.1, 100), { desc = 'Scroll view down' } },
  { 'n', 'zt', diffview_helpers.recenter_view 'zt', { desc = 'Recenter view at top' } },
  { 'n', 'zz', diffview_helpers.recenter_view 'zz', { desc = 'Recenter view at center' } },
  { 'n', 'zb', diffview_helpers.recenter_view 'zb', { desc = 'Recenter view at bottom' } },
}

-- <Tab>/<S-Tab> are the next/previous-buffer keys everywhere (see init.lua),
-- so in the Diffview panels they must not do the default next/previous-file
-- jump (that is on <C-n>/<C-p> below): the buffer-local maps Diffview
-- installs would otherwise shadow the global ones. The functions below
-- carry the same buftype/diff guard as init.lua, so in the panel itself
-- (a nofile buffer) <tab> is a no-op rather than :bnext switching the
-- panel window's own buffer away. (Not applied to the diff panes
-- themselves: buffers are not switched from there, so they keep the
-- default <tab> next-file jump.)
-- NOTE: lhs must be spelled '<tab>'/'<s-tab>' exactly as in Diffview's
-- defaults: its keymap merge dedupes by the raw lhs string, so '<Tab>'
-- would survive alongside the default and whichever was applied last
-- would (non-deterministically) win.
local function bnext_cmd()
  if vim.bo.buftype ~= '' or vim.wo.diff then return end
  -- Honor a count like `:2bnext` does (skip one), instead of always
  -- going to the next buffer.
  vim.cmd(vim.v.count > 0 and (vim.v.count .. 'bnext') or 'bnext')
end

local function bprevious_cmd()
  if vim.bo.buftype ~= '' or vim.wo.diff then return end
  vim.cmd(vim.v.count > 0 and (vim.v.count .. 'bprevious') or 'bprevious')
end

local buffer_keymaps = {
  { 'n', '<tab>', bnext_cmd, { desc = 'Next buffer' } },
  { 'n', '<s-tab>', bprevious_cmd, { desc = 'Previous buffer' } },
}

-- Diffview's keys for resolving merge conflicts are on <leader>c by default, in
-- every diff and with nowait, which hides the T3 Courier keys there (init.lua).
-- They are on <leader>x instead, like Diffview's own ]x / [x / dx.
local conflict_file_keymaps = {}
local conflict_keymaps = {}
for key, side in pairs { o = 'ours', t = 'theirs', b = 'base', a = 'all' } do
  local upper = key:upper()
  vim.list_extend(conflict_file_keymaps, {
    { 'n', '<leader>c' .. upper, false },
    { 'n', '<leader>x' .. upper, actions.conflict_choose_all(side), { desc = 'Conflicts in the whole file: take ' .. side } },
  })
  vim.list_extend(conflict_keymaps, {
    { 'n', '<leader>c' .. key, false },
    { 'n', '<leader>x' .. key, actions.conflict_choose(side), { desc = 'Conflict: take ' .. side } },
  })
end
vim.list_extend(conflict_keymaps, conflict_file_keymaps)

require('diffview').setup {
  enhanced_diff_hl = false, -- Show old-side insertions as deletions, like VSCode
  use_icons = true,
  show_help_hints = false,
  watch_index = true,
  view = {
    default = {
      layout = 'diff2_horizontal', -- Side-by-side, like VSCode's default
      winbar_info = true, -- WORKING TREE / INDEX labels above each side
    },
    file_history = {
      layout = 'diff2_horizontal',
      winbar_info = true,
    },
  },
  file_panel = {
    listing_style = 'tree',
    win_config = {
      position = 'left',
      width = 40,
    },
  },
  default_args = {
    -- Use the editable local file for the local side of revision diffs so LSP
    -- features keep working, like VSCode's diff editors.
    DiffviewOpen = { '--imply-local' },
  },
  hooks = {
    diff_buf_read = function()
      -- Undo global options that make the diff look unlike VSCode's editor.
      vim.opt_local.list = false
      vim.opt_local.wrap = true -- long lines stay readable without scrolling sideways
      vim.opt_local.relativenumber = false
      vim.opt_local.signcolumn = 'no'
      vim.wo.foldtext = "v:lua.require('custom.diffview').foldtext()"
    end,
    -- Precognition's motion hints are distracting in a diff; hide them while
    -- the view is active and restore them when leaving or closing it.
    -- Colour the old side of the diff red and the new one green.
    view_post_layout = diffview_helpers.use_side_highlights,
    view_enter = diffview_helpers.hide_precognition,
    view_leave = diffview_helpers.restore_precognition,
    view_closed = diffview_helpers.restore_precognition,
  },
  keymaps = {
    -- No buffer_keymaps here: buffers are not switched from inside the
    -- diff panes, so they keep Diffview's default <tab> next-file jump.
    -- Diffview's default <leader>b (toggle files) is disabled in every
    -- group: <leader>b is the global buffer-command prefix (see init.lua),
    -- and Diffview installs its maps with nowait=true, so its exact
    -- buffer-local <leader>b would fire immediately and swallow the global
    -- <leader>bd etc. Toggle files stays on <leader>gt.
    view = vim.list_extend(vim.list_extend({
      { 'n', '<leader>b', false },
      { 'n', 'q', actions.close, { desc = 'Close diff view' } },
      { { 'n', 'x' }, '<leader>hs', diffview_helpers.stage_hunk, { desc = 'Stage hunk' } },
      { { 'n', 'x' }, '<leader>hu', diffview_helpers.unstage_hunk, { desc = 'Unstage hunk' } },
      { { 'n', 'x' }, '<leader>hr', diffview_helpers.revert_hunk, { desc = 'Revert hunk' } },
      { 'n', '<leader>hS', diffview_helpers.toggle_stage_file, { desc = 'Stage/unstage file' } },
      { 'n', '<leader>hR', diffview_helpers.discard_file, { desc = 'Discard file changes' } },
      { 'n', '<leader>uw', diffview_helpers.toggle_whitespace, { desc = 'Toggle whitespace handling' } },
      -- Telescope-style horizontal scroll (also available from the file lists).
      { 'n', '<c-f>', scroll_view_left, { desc = 'Scroll view left' } },
      { 'n', '<c-k>', scroll_view_right, { desc = 'Scroll view right' } },
    }, wheel_keymaps), conflict_keymaps),
    file_panel = vim.list_extend(
      vim.list_extend(
        vim.list_extend(vim.list_extend({
          { 'n', '<leader>b', false },
          { 'n', 'q', actions.close, { desc = 'Close diff view' } },
          -- Next/previous file with preview, staying in the panel: this is
          -- what the default <Tab>/<S-Tab> used to do here before those keys
          -- became buffer navigation. Plain j/k (next_entry) only move the
          -- panel cursor and leave the previewed file unchanged, and
          -- Diffview defines no <C-n>/<C-p> defaults (Neovim's builtin
          -- cursor-down/up applied) — these are new maps, not replacements.
          { 'n', '<C-n>', actions.select_next_entry, { desc = 'Open the diff for the next file' } },
          { 'n', '<C-p>', actions.select_prev_entry, { desc = 'Open the diff for the previous file' } },
        }, conflict_file_keymaps), wheel_keymaps),
        panel_view_keymaps
      ),
      buffer_keymaps
    ),
    file_history_panel = vim.list_extend(
      vim.list_extend(
        vim.list_extend({
          { 'n', '<leader>b', false },
          { 'n', 'q', actions.close, { desc = 'Close diff view' } },
          -- Replacements for the overridden <tab>/<s-tab> here too, so this
          -- panel keeps its next/previous-entry-with-preview keys.
          { 'n', '<C-n>', actions.select_next_entry, { desc = 'Open the diff for the next entry' } },
          { 'n', '<C-p>', actions.select_prev_entry, { desc = 'Open the diff for the previous entry' } },
        }, wheel_keymaps),
        panel_view_keymaps
      ),
      buffer_keymaps
    ),
  },
}

vim.keymap.set('n', '<leader>gd', '<cmd>DiffviewOpen<cr>', { desc = 'Open git [d]iff view' })
vim.keymap.set('n', '<leader>gb', diffview_helpers.open_current_file, { desc = 'Open git diff view of the current [b]uffer' })
vim.keymap.set('n', '<leader>gD', '<cmd>DiffviewOpen HEAD<cr>', { desc = 'Diff working tree against HEAD' })
vim.keymap.set('n', '<leader>gf', '<cmd>DiffviewFileHistory %<cr>', { desc = 'File [h]istory for current file' })
vim.keymap.set('n', '<leader>gF', '<cmd>DiffviewFileHistory<cr>', { desc = 'File [h]istory for repository' })
vim.keymap.set('n', '<leader>gc', '<cmd>DiffviewClose<cr>', { desc = 'Close diff view' })
vim.keymap.set('n', '<leader>gt', '<cmd>DiffviewToggleFiles<cr>', { desc = 'Toggle git diff view file panel' })
vim.keymap.set('n', '<leader>gs', diffview_helpers.toggle_one_side, { desc = 'Show one [s]ide of the diff, or both' })

