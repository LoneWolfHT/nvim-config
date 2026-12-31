--[[
=====================================================================
==================== READ THIS BEFORE CONTINUING ====================
=====================================================================
========                                    .-----.          ========
========         .----------------------.   | === |          ========
========         |.-""""""""""""""""""-.|   |-----|          ========
========         ||                    ||   | === |          ========
========         ||   KICKSTART.NVIM   ||   |-----|          ========
========         ||                    ||   | === |          ========
========         ||                    ||   |-----|          ========
========         ||:Tutor              ||   |:::::|          ========
========         |'-..................-'|   |____o|          ========
========         `"")----------------(""`   ___________      ========
========        /::::::::::|  |::::::::::\  \ no mouse \     ========
========       /:::========|  |==hjkl==:::\  \ required \    ========
========      '""""""""""""'  '""""""""""""'  '""""""""""'   ========
========                                                     ========
=====================================================================
=====================================================================
]]--
-- Restores the cursor to the position stored in the '"' mark, clamped to the
-- file's line count. Used by the BufReadPost autocmd (Section 1) and by the
-- gzip fallback recovery (Section 2).
local function restore_cursor_mark()
  local mark = vim.api.nvim_buf_get_mark(0, '"')
  local line_count = vim.api.nvim_buf_line_count(0)
  if mark[1] > 0 and mark[1] <= line_count then
    vim.api.nvim_win_set_cursor(0, mark)
  end
end
-- ============================================================
-- SECTION 1: OPTIONS
-- Core Neovim settings, leaders, options
-- ============================================================
do
  -- Enable faster startup by caching compiled Lua modules
  vim.loader.enable()

  -- Set <space> as the leader key
  -- See `:help mapleader`
  --  NOTE: Must happen before plugins are loaded (otherwise wrong leader will be used)
  vim.g.mapleader = ' '
  vim.g.maplocalleader = ' '

  -- Set to true if you have a Nerd Font installed and selected in the terminal
  vim.g.have_nerd_font = true

  -- [[ Setting options ]]
  --  See `:help vim.o`
  -- NOTE: You can change these options as you wish!
  --  For more options, you can see `:help option-list`

  -- Make line numbers default
  vim.o.number = true
  -- You can also add relative line numbers, to help with jumping.
  --  Experiment for yourself to see if you like it!
  vim.o.relativenumber = true

  -- Enable mouse mode, can be useful for resizing splits for example!
  vim.o.mouse = 'a'

  -- Use 24-bit colors; required by cokeline (hex highlight colors).
  vim.o.termguicolors = true

  -- Don't show the mode, since it's already in the status line
  vim.o.showmode = false

  -- Keep the OS clipboard independent from Neovim's unnamed register.
  --  Schedule the setting after `UiEnter` because it can increase startup-time.
  --  See `:help 'clipboard'`
  vim.schedule(function() vim.o.clipboard = '' end)

  -- Enable break indent
  vim.o.breakindent = true

  -- Enable undo/redo changes even after closing and reopening a file
  vim.o.undofile = true

  -- Case-insensitive searching UNLESS \C or one or more capital letters in the search term
  vim.o.ignorecase = true
  vim.o.smartcase = true

  -- Keep signcolumn on by default
  vim.o.signcolumn = 'yes'

  -- Decrease update time
  vim.o.updatetime = 250

  -- Decrease mapped sequence wait time
  vim.o.timeoutlen = 300

  -- Configure how new splits should be opened
  vim.o.splitright = true
  vim.o.splitbelow = true

  -- Default border for floating windows (hover docs, diagnostics, etc.)
  vim.o.winborder = 'rounded'

  -- Sets how neovim will display certain whitespace characters in the editor.
  --  See `:help 'list'`
  --  and `:help 'listchars'`
  --
  --  Notice listchars is set using `vim.opt` instead of `vim.o`.
  --  It is very similar to `vim.o` but offers an interface for conveniently interacting with tables.
  --   See `:help lua-options`
  --   and `:help lua-guide-options`
  vim.o.list = true
  vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }

  -- Trim trailing whitespace, then save. Trims before writing so the write
  -- persists the trimmed content. Special and readonly buffers are not trimmed.
  vim.keymap.set({ 'i', 'n', 'v' }, '<C-s>', function()
    -- Leave insert/visual mode first so the save and trim apply to the final state.
    local mode = vim.api.nvim_get_mode().mode
    if mode == 'i' or mode:match '^[vV\22]' then vim.api.nvim_feedkeys(vim.keycode '<Esc>', 'n', true) end

    local buf = vim.api.nvim_get_current_buf()
    local name = vim.api.nvim_buf_get_name(buf)
    if name ~= '' and vim.bo[buf].buftype == '' and vim.bo[buf].modifiable and not vim.bo[buf].readonly then
      require('mini.trailspace').trim()
    end

    local ok, err = pcall(function() vim.cmd 'silent update' end)
    if not ok then vim.notify(err or 'ERROR', vim.log.levels.WARN) end
  end, { desc = 'Trim trailing whitespace and save file' })

  vim.api.nvim_create_user_command('PackUpdate', function()
    vim.pack.update()
  end, {})

  vim.api.nvim_create_user_command('Q', function(opts)
    vim.cmd('qall' .. (opts.bang and '!' or ''))
  end, { bang = true, desc = 'Quit all windows (alias of :qall)' })

  require 'custom.cursor_help'

  vim.api.nvim_create_autocmd("BufReadPost", {
    callback = restore_cursor_mark,
  })

  -- Preview substitutions live, as you type!
  vim.o.inccommand = 'split'

  -- Show which line your cursor is on
  vim.o.cursorline = true

  -- Minimal number of screen lines to keep above and below the cursor.
  vim.o.scrolloff = 10

  -- Make diff mode behave more like VSCode's diff editor: word-level inline
  -- highlights, similar-line alignment, and three lines of unchanged context.
  -- Whitespace changes are shown by default; <leader>uw can hide them.
  vim.opt.diffopt:remove { 'inline:char', 'linematch:40', 'iwhite', 'iwhiteeol', 'iwhiteall' }
  vim.opt.diffopt:append { 'inline:word', 'linematch:60', 'context:3', 'closeoff' }

  -- if performing an operation that would fail due to unsaved changes in the buffer (like `:q`),
  -- instead raise a dialog asking if you wish to save the current file(s)
  -- See `:help 'confirm'`
  vim.o.confirm = true

  -- Eta templates (https://eta.js.org/) get their own filetype so they can be
  -- handled specially (see Section 7, formatting).
  vim.filetype.add {
    extension = {
      eta = 'eta',
    },
  }
end

-- ============================================================
-- SECTION 2: KEYMAPS & AUTOCMDS
-- basic keymaps, basic autocmds
-- ============================================================
do
  -- [[ Basic Keymaps ]]
  --  See `:help vim.keymap.set()`

  -- Clear highlights on search when pressing <Esc> in normal mode
  --  See `:help hlsearch`
  vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')

  -- Diagnostic Config & Keymaps
  --  See `:help vim.diagnostic.Opts`
  vim.diagnostic.config {
    update_in_insert = false,
    severity_sort = true,
    float = { border = 'rounded', source = 'if_many' },
    underline = { severity = { min = vim.diagnostic.severity.WARN } },

    -- Can switch between these as you prefer
    virtual_text = true, -- Text shows up at the end of the line
    virtual_lines = false, -- Text shows up underneath the line, with virtual lines

    -- Auto open the float, so you can easily read the errors when jumping with `[d` and `]d`
    jump = {
      on_jump = function(_, bufnr)
        vim.diagnostic.open_float {
          bufnr = bufnr,
          scope = 'cursor',
          focus = false,
        }
      end,
    },
  }

  vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic [Q]uickfix list' })

  -- Exit terminal mode in the builtin terminal with a shortcut that is a bit easier
  -- for people to discover. Otherwise, you normally need to press <C-\><C-n>, which
  -- is not what someone will guess without a bit more experience.
  --
  -- NOTE: This won't work in all terminal emulators/tmux/etc. Try your own mapping
  -- or just use <C-\><C-n> to exit terminal mode
  vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

  -- TIP: Disable arrow keys in normal mode
  -- vim.keymap.set('n', '<left>', '<cmd>echo "Use h to move!!"<CR>')
  -- vim.keymap.set('n', '<right>', '<cmd>echo "Use l to move!!"<CR>')
  -- vim.keymap.set('n', '<up>', '<cmd>echo "Use k to move!!"<CR>')
  -- vim.keymap.set('n', '<down>', '<cmd>echo "Use j to move!!"<CR>')

  -- Move by display row instead of buffer line, so wrapped lines step one
  -- visual row at a time. Counts still work. Visual mode (`x`) gets the same
  -- motion; operator-pending is deliberately left alone because `gj` is a
  -- characterwise motion and would change `dj`/`yj` from linewise operations.
  -- Select mode (`s`) is left alone too, since printable keys insert text.
  vim.keymap.set({ 'n', 'x' }, 'j', 'gj', { desc = 'Move down one display line' })
  vim.keymap.set({ 'n', 'x' }, 'k', 'gk', { desc = 'Move up one display line' })
  vim.keymap.set({ 'n', 'x' }, '<Down>', 'gj', { desc = 'Move down one display line' })
  vim.keymap.set({ 'n', 'x' }, '<Up>', 'gk', { desc = 'Move up one display line' })

  -- Word-wise editing in insert mode: Ctrl-Backspace deletes the word before
  -- the cursor. Kitty (and most terminals) send Ctrl+Backspace as <C-h> (0x08),
  -- which is otherwise an alias for <BS>; some terminals send a distinct
  -- <C-BS> sequence instead, so map both. Plain <BS> (0x7f) is unchanged.
  -- Ctrl+Left/Ctrl+Right already jump whole words in insert mode (built-in
  -- equivalents of b/w), so no mapping is needed for word-wise navigation.
  vim.keymap.set('i', '<C-BS>', '<C-w>', { desc = 'Delete word before cursor' })
  vim.keymap.set('i', '<C-h>', '<C-w>', { desc = 'Delete word before cursor' })

  -- Keybinds to make split navigation easier.
  --  Use CTRL+<hjkl> to switch between windows
  --
  --  See `:help wincmd` for a list of all window commands
  vim.keymap.set('n', '<C-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
  vim.keymap.set('n', '<C-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
  vim.keymap.set('n', '<C-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
  vim.keymap.set('n', '<C-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })

  -- Tabpages.
  vim.keymap.set('n', '<leader>tn', '<cmd>tabnew<CR>', { desc = '[T]ab [N]ew' })
  vim.keymap.set('n', '<leader>tc', function()
    if vim.fn.tabpagenr '$' > 1 then vim.cmd 'tabclose' end
  end, { desc = '[T]ab [C]lose' })

  -- NOTE: Some terminals have colliding keymaps or are not able to send distinct keycodes
  -- vim.keymap.set("n", "<C-S-h>", "<C-w>H", { desc = "Move window to the left" })
  -- vim.keymap.set("n", "<C-S-l>", "<C-w>L", { desc = "Move window to the right" })
  -- vim.keymap.set("n", "<C-S-j>", "<C-w>J", { desc = "Move window to the lower" })
  -- vim.keymap.set("n", "<C-S-k>", "<C-w>K", { desc = "Move window to the upper" })

  -- Move text between Neovim's registers and the system clipboard, since
  --  automatic clipboard syncing is disabled in Section 1. `:let` copies the
  --  source register's contents and type, so linewise yanks stay linewise.
  --  `:let` says nothing, so report what was copied, as a yank does.
  local function register_size(name) -- '3 lines', or nil when it is empty
    local lines = vim.fn.getreg(name, 1, true)
    local kind = vim.fn.getregtype(name)
    if #lines == 0 or (#lines == 1 and lines[1] == '' and kind == 'v') then return end
    local count, unit = #lines, 'line'
    if kind == 'v' and #lines == 1 then count, unit = vim.fn.strchars(lines[1], 1), 'character' end
    local block = kind:sub(1, 1) == '\22' and 'block of ' or ''
    return ('%s%d %s%s'):format(block, count, unit, count == 1 and '' or 's')
  end
  local function copy_register(from, to, done)
    local size = register_size(from)
    if not size then
      vim.api.nvim_echo({ { 'Nothing to copy: ' .. (from == '+' and 'the clipboard' or 'the register') .. ' is empty', 'WarningMsg' } }, false, {})
      return
    end
    local ok, err = pcall(vim.cmd, ('let @%s = @%s'):format(to, from))
    if not ok then
      vim.api.nvim_echo({ { tostring(err), 'ErrorMsg' } }, false, {})
      return
    end
    vim.api.nvim_echo({ { size .. ' ' .. done } }, false, {})
  end
  vim.keymap.set('n', '<leader>y', function() copy_register('"', '+', 'yanked to the clipboard') end, { desc = 'Put unnamed register in system clipboard' })
  vim.keymap.set('n', '<leader>Y', function() copy_register('0', '+', 'yanked to the clipboard') end, { desc = 'Put last yank in system clipboard' })

  -- Paste the last yank from register 0; plain `p` keeps using the unnamed
  -- register, which deletes and visual pastes also write to.
  vim.keymap.set('n', '<leader>p', function()
    local size, times = register_size '0', vim.v.count1
    if size and vim.bo.modifiable then
      if times > 1 then size = ('%d x %s'):format(times, size) end
      -- After the paste, whose own message only comes with three lines or more.
      vim.schedule(function() vim.api.nvim_echo({ { size .. ' pasted from the last yank' } }, false, {}) end)
    end
    return '"0p'
  end, { expr = true, desc = '[P]aste last yank' })
  -- Load the clipboard into the unnamed register, so a plain `p` pastes it.
  vim.keymap.set('n', '<leader>P', function() copy_register('+', '"', 'loaded from the clipboard, paste with p') end, { desc = 'Put system clipboard in unnamed register' })

  -- Keep visual selections after indenting, so `>`/`<` can be repeated.
  vim.keymap.set('v', '<', '<gv', { desc = 'Dedent and keep selection' })
  vim.keymap.set('v', '>', '>gv', { desc = 'Indent and keep selection' })

  -- Insert Shift+Tab dedents; global so blink's fallback can run it.
  -- Normal <S-Tab> still switches buffers below.
  vim.keymap.set('i', '<S-Tab>', '<C-d>', { desc = 'Decrease indent' })

  -- <Tab>/<S-Tab> cycle buffers in cokeline's displayed order, honoring a
  -- count (`2<Tab>` skips one). (In a terminal <Tab> is the same keycode as
  -- <C-i>, so the jump-forward key gives way to this; insert-mode <Tab> for
  -- completion/snippets is unaffected. Buffer-local <Tab> maps still win in
  -- their windows: telescope's toggle_selection and Diffview's own
  -- panels/panes as configured.)
  -- Buffer switching is for normal file buffers only: in a diff pane or a
  -- special window (Diffview panel, terminal, ...) it would switch the very
  -- buffer that window is showing. (This is also what makes <Tab> safe in
  -- Diffview's panels, where Diffview's own maps below override it with the
  -- same guard.)
  local function guard_buffer_action()
    return vim.bo.buftype ~= '' or vim.wo.diff
  end
  local function buffer_action(cmd)
    return function()
      if not guard_buffer_action() then vim.cmd(cmd) end
    end
  end
  local function cokeline_step(step)
    if guard_buffer_action() then return end
    local mappings = require 'cokeline.mappings'
    local count = vim.v.count > 0 and vim.v.count or 1
    for _ = 1, count do
      mappings.by_step('focus', step)
    end
  end
  vim.keymap.set('n', '<Tab>', function() cokeline_step(1) end, { desc = 'Next buffer' })
  vim.keymap.set('n', '<S-Tab>', function() cokeline_step(-1) end, { desc = 'Previous buffer' })

  -- Buffer manipulation under <leader>b.
  vim.keymap.set('n', '<leader>bd', buffer_action 'bdelete', { desc = 'Delete buffer' })
  vim.keymap.set('n', '<leader>bn', function() cokeline_step(1) end, { desc = 'Next buffer' })
  vim.keymap.set('n', '<leader>bp', function() cokeline_step(-1) end, { desc = 'Previous buffer' })
  vim.keymap.set('n', '<leader>bb', buffer_action 'buffer #', { desc = 'Alternate buffer' })
  vim.keymap.set('n', '<leader>bl', buffer_action 'buffers', { desc = 'List buffers' })
  vim.keymap.set('n', '<leader>bf', buffer_action 'bfirst', { desc = 'First buffer' })
  vim.keymap.set('n', '<leader>bL', buffer_action 'blast', { desc = 'Last buffer' })

  -- [[ Basic Autocommands ]]
  --  See `:help lua-guide-autocommands`

  -- Highlight when yanking (copying) text
  --  Try it with `yap` in normal mode
  --  See `:help vim.hl.hl_op()`
  vim.api.nvim_create_autocmd('TextYankPost', {
    desc = 'Highlight when yanking (copying) text',
    group = vim.api.nvim_create_augroup('kickstart-highlight-yank', { clear = true }),
    callback = function() (vim.hl.hl_op or vim.hl.on_yank)() end,
  })

  vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter' }, {
    command = 'checktime',
  })

  -- livemerge.nvim shows what changed, and keeps unsaved changes.

  -- Stock gzip unconditionally decompresses by extension and errors (the
  -- "Press ENTER" prompt) when the decompressor is missing or the data is
  -- not actually compressed — e.g. a .Z file that is plain text. We keep
  -- stock gzip untouched and instead detect its failure right after the user
  -- dismisses the error, then silently reopen the file as text.
  -- Set vim.g.compress_fallback = false to disable the automatic reopen.
  local compress_group = vim.api.nvim_create_augroup('compress-fallback', { clear = true })

  vim.api.nvim_create_autocmd('BufReadPost', {
    group = compress_group,
    pattern = '*.br,*.bz2,*.bz3,*.gz,*.lz,*.lz4,*.lzma,*.lzo,*.xz,*.Z,*.zst,*.z',
    callback = function(args)
      if vim.g.compress_fallback == false then return end
      -- Overlook loads peeked buffers off-screen with bufload(). There is no
      -- window to re-edit then: `:e!` would re-read whichever buffer is
      -- current (or the popup itself), and the warning would cover the popup.
      -- Only recover when the file was read into a normal, non-preview window
      -- that still displays it when the deferred check runs.
      local winid = vim.api.nvim_get_current_win()
      if vim.api.nvim_win_get_buf(winid) ~= args.buf then return end
      if vim.wo[winid].previewwindow or vim.api.nvim_win_get_config(winid).relative ~= '' then return end
      -- Stock's handler runs synchronously within the same event; check the
      -- outcome one tick later, when b:uncompressOk is final. (nil = stock's
      -- safety check bailed out, e.g. tool missing; 0 = decompression failed;
      -- 1 = success.)
      vim.defer_fn(function()
        if not vim.api.nvim_buf_is_valid(args.buf) then return end
        if vim.b[args.buf].uncompressOk == 1 then return end
        if not vim.api.nvim_win_is_valid(winid) or vim.api.nvim_win_get_buf(winid) ~= args.buf then return end
        local path = vim.api.nvim_buf_get_name(args.buf)
        vim.api.nvim_win_call(winid, function()
          vim.bo[args.buf].binary = false
          vim.cmd 'noautocmd keepalt e! ++nobin'
          restore_cursor_mark()
        end)
        vim.notify(('%s: not compressed data — reopened as text'):format(path), vim.log.levels.WARN)
      end, 0)
    end,
  })

  -- Wheel scrolling keeps the cursor in place; the next non-mouse key brings
  -- the view back to it (see lua/custom/mouse_scroll.lua).
  require('custom.mouse_scroll').setup()
end

-- Tracks optional system tools that are missing (see :MissingTools). Required
-- early so the checks below can record rather than fail.
local missing_tools = require 'custom.missing_tools'

-- ============================================================
-- SECTION 3: PLUGIN MANAGER INTRO
-- vim.pack intro, build hooks
-- ============================================================
do
  -- [[ Intro to `vim.pack` ]]
  -- `vim.pack` is a new plugin manager built into Neovim,
  --  which provides a Lua interface for installing and managing plugins.
  --
  --  See `:help vim.pack`, `:help vim.pack-examples` or the
  --  excellent blog post from the creator of vim.pack and mini.nvim:
  --  https://echasnovski.com/blog/2026-03-13-a-guide-to-vim-pack
  --
  --  To inspect plugin state and pending updates, run
  --    :lua vim.pack.update(nil, { offline = true })
  --
  --  To update plugins, run
  --    :lua vim.pack.update()
  --
  --
  --  Throughout the rest of the config there will be examples
  --  of how to install and configure plugins using `vim.pack`.
  --
  --  In this section we set up some autocommands to run build
  --  steps for certain plugins after they are installed or updated.

  local function run_build(name, cmd, cwd)
    local result = vim.system(cmd, { cwd = cwd }):wait()
    if result.code ~= 0 then
      local stderr = result.stderr or ''
      local stdout = result.stdout or ''
      local output = stderr ~= '' and stderr or stdout
      if output == '' then output = 'No output from build command.' end
      vim.notify(('Build failed for %s:\n%s'):format(name, output), vim.log.levels.ERROR)
    end
  end

  -- This autocommand runs after a plugin is installed or updated and
  --  runs the appropriate build command for that plugin if necessary.
  --
  -- See `:help vim.pack-events`
  vim.api.nvim_create_autocmd('PackChanged', {
    callback = function(ev)
      local name = ev.data.spec.name
      local kind = ev.data.kind
      if kind ~= 'install' and kind ~= 'update' then return end

      if name == 'telescope-fzf-native.nvim' and missing_tools.has 'make' then
        run_build(name, { 'make' }, ev.data.path)
        return
      end

      if name == 'LuaSnip' then
        if vim.fn.has 'win32' ~= 1 and missing_tools.has 'make' then run_build(name, { 'make', 'install_jsregexp' }, ev.data.path) end
        return
      end

      if name == 'nvim-treesitter' then
        if not ev.data.active then vim.cmd.packadd 'nvim-treesitter' end
        vim.cmd 'TSUpdate'
        return
      end
    end,
  })
end

--- Because most plugins are hosted on GitHub, you can use the helper
--- function to have less repetition in the following sections.
---@param repo string
---@return string
local function gh(repo) return 'https://github.com/' .. repo end

-- ============================================================
-- SECTION 4: UI / CORE UX PLUGINS
-- guess-indent, gitsigns, which-key, colorscheme, todo-comments, mini modules
-- ============================================================
do
  -- [[ Installing and Configuring Plugins ]]
  --
  -- To install a plugin simply call `vim.pack.add` with its git url.
  -- This will download the default branch of the plugin, which will usually be `main` or `master`
  -- You can also have more advanced specs, which we will talk about later.
  --
  -- For most plugins its not enough to install them, you also need to call their `.setup()` to start them.
  --
  -- For example, lets say we want to install `guess-indent.nvim` - a plugin for
  -- automatically detecting and setting the indentation.
  --
  -- We first install it from https://github.com/NMAC427/guess-indent.nvim
  -- and then call its `setup()` function to start it with default settings.
  vim.pack.add { gh 'NMAC427/guess-indent.nvim' }
  require('guess-indent').setup {}

  -- Here is a more advanced configuration example that passes options to `gitsigns.nvim`
  --
  -- See `:help gitsigns` to understand what each configuration key does.
  -- Adds git related signs to the gutter, as well as utilities for managing changes
  vim.pack.add { gh 'lewis6991/gitsigns.nvim' }
  local gitsigns = require 'gitsigns'
  gitsigns.setup {
    signs = {
      add = { text = '+' }, ---@diagnostic disable-line: missing-fields
      change = { text = '~' }, ---@diagnostic disable-line: missing-fields
      delete = { text = '_' }, ---@diagnostic disable-line: missing-fields
      topdelete = { text = '‾' }, ---@diagnostic disable-line: missing-fields
      changedelete = { text = '~' }, ---@diagnostic disable-line: missing-fields
    },
    -- gitsigns.nvim's recommended keymaps:
    on_attach = function(bufnr)
      -- Navigation
      vim.keymap.set('n', ']c', function()
        if vim.wo.diff then
          vim.cmd.normal { ']c', bang = true }
        else
          gitsigns.nav_hunk 'next'
        end
      end, { desc = 'Jump to next git [c]hange', buf = bufnr })

      vim.keymap.set('n', '[c', function()
        if vim.wo.diff then
          vim.cmd.normal { '[c', bang = true }
        else
          gitsigns.nav_hunk 'prev'
        end
      end, { desc = 'Jump to previous git [c]hange', buf = bufnr })

      -- Visual mode actions
      vim.keymap.set('v', '<leader>hs', function() gitsigns.stage_hunk { vim.fn.line '.', vim.fn.line 'v' } end, { desc = 'git [s]tage hunk', buf = bufnr })
      vim.keymap.set('v', '<leader>hr', function() gitsigns.reset_hunk { vim.fn.line '.', vim.fn.line 'v' } end, { desc = 'git [r]eset hunk', buf = bufnr })
      -- Normal mode actions
      vim.keymap.set('n', '<leader>hs', gitsigns.stage_hunk, { desc = 'git [s]tage hunk', buf = bufnr })
      vim.keymap.set('n', '<leader>hr', gitsigns.reset_hunk, { desc = 'git [r]eset hunk', buf = bufnr })
      vim.keymap.set('n', '<leader>hS', gitsigns.stage_buffer, { desc = 'git [S]tage buffer', buf = bufnr })
      vim.keymap.set('n', '<leader>hR', gitsigns.reset_buffer, { desc = 'git [R]eset buffer', buf = bufnr })
      vim.keymap.set('n', '<leader>hp', gitsigns.preview_hunk, { desc = 'git [p]review hunk', buf = bufnr })
      vim.keymap.set('n', '<leader>hi', gitsigns.preview_hunk_inline, { desc = 'git preview hunk [i]nline', buf = bufnr })
      vim.keymap.set('n', '<leader>hb', function() gitsigns.blame_line { full = true } end, { desc = 'git [b]lame line', buf = bufnr })
      vim.keymap.set('n', '<leader>hd', gitsigns.diffthis, { desc = 'git [d]iff against index', buf = bufnr })
      vim.keymap.set('n', '<leader>hD', function() gitsigns.diffthis '~' end, { desc = 'git [D]iff against last commit', buf = bufnr })
      vim.keymap.set('n', '<leader>hQ', function() gitsigns.setqflist 'all' end, { desc = 'git hunk [Q]uickfix list (all files in repo)', buf = bufnr })
      vim.keymap.set('n', '<leader>hq', gitsigns.setqflist, { desc = 'git hunk [q]uickfix list (all changes in this file)', buf = bufnr })
      -- Toggles
      vim.keymap.set('n', '<leader>tb', gitsigns.toggle_current_line_blame, { desc = '[T]oggle git show [b]lame line', buf = bufnr })
      vim.keymap.set('n', '<leader>tw', gitsigns.toggle_word_diff, { desc = '[T]oggle git intra-line [w]ord diff', buf = bufnr })
      -- Text object
      vim.keymap.set({ 'o', 'x' }, 'ih', gitsigns.select_hunk, { desc = 'text object [i]nside [h]unk', buf = bufnr })
    end,
  }

  -- Useful plugin to show you pending keybinds.
  -- Note: mini.surround maps `s` to <Nop> itself when no global `s` mapping
  -- exists (see MiniSurround's docs), so it must not be mapped here.
  vim.pack.add { gh 'folke/which-key.nvim' }

  require('which-key').setup {
    -- Wait as long as a mapping sequence before opening the popup. A shorter
    -- delay lets which-key's nowait prefix triggers fire ahead of fast
    -- sequences like <leader>ca or mini.surround's sa/sd/sr.
    delay = vim.o.timeoutlen,
    icons = { mappings = vim.g.have_nerd_font },
    -- Auto triggers never fire on single lowercase letters (only `g` and `z`
    -- are safe upstream), so register `s` explicitly to get the [S]urround
    -- popup from mini.surround. It shadows the global `s` <Nop> with a
    -- buffer-local trigger, like <leader> does.
    triggers = {
      { '<auto>', mode = 'nxso' },
      { 's', mode = 'nxo' },
    },
    -- Ignore plugin <Plug> placeholder mappings (e.g. fzf.vim's
    -- <Plug>(fzf-normal) <Nop>), which are internals, not user mappings.
    filter = function(mapping)
      return not mapping.lhs:find('<Plug>', 1, true)
    end,
    -- Document existing key chains
    spec = {
      { '<leader>s', group = '[S]earch', mode = { 'n', 'v' } },
      { '<leader>o', group = '[O]verlook (peek popups)' },
      { '<leader>c', group = 'T3 [C]ourier', mode = { 'n', 'x' } },
      { '<leader>t', group = '[T]ab / [T]oggle' },
      { '<leader>g', group = '[G]it' },
      { '<leader>l', group = '[L]uanti' }, -- see custom/plugins/luanti.lua
      { '<leader>e', group = 'Quilt [E]xcerpts' }, -- see custom/plugins/quilt.lua
      { '<leader>x', group = 'Merge conflict' }, -- only in Diffview (see custom/plugins/init.lua)
      { '<leader>h', group = 'Git [H]unk', mode = { 'n', 'v' } }, -- Enable gitsigns recommended keymaps first
      { 's', group = '[S]urround (t: tag, f: fn, q: quotes)', mode = { 'n', 'x', 'o' } }, -- mini.surround (sa/sd/sr/sf/sF/sh + prev/next suffixes)
      { 'g', group = '[G]o to', mode = { 'n', 'o', 'x' } }, -- gO, gW, gS (mini.splitjoin) and the gr* LSP group below
      { 'gr', group = 'LSP Actions', mode = { 'n', 'x' } },
      -- matchit is enabled by default; its o/x/n-mode g%/[%/]% have no descs.
      { 'g%', desc = 'Matching (){}[] backwards', mode = { 'n', 'o', 'x' } },
      { '[%', desc = 'Previous unmatched group', mode = { 'n', 'o', 'x' } },
      { ']%', desc = 'Next unmatched group', mode = { 'n', 'o', 'x' } },
      { 'a%', desc = 'Matching (){}[] around', mode = { 'o', 'x' } },
      { 'z', group = '[Z]folds', mode = { 'x' } }, -- zf
      -- Operator-pending/visual g chain (cgn, dgn, vge, ...): which-key shows
      -- the cg* popup but the builtin gn/gN/gE/g_/g0/g$ had no entries.
      { 'gn', desc = 'Search forwards and select', mode = { 'n', 'o', 'x' } },
      { 'gN', desc = 'Search backwards and select', mode = { 'n', 'o', 'x' } },
      { 'gE', desc = 'Prev end of WORD', mode = { 'n', 'o', 'x' } },
      { 'g_', desc = 'Last non-blank character', mode = { 'n', 'o', 'x' } },
      { 'g0', desc = 'Start of screen line', mode = { 'n', 'o', 'x' } },
      { 'g$', desc = 'End of screen line', mode = { 'n', 'o', 'x' } },
      { '[', group = '[P]revious', mode = { 'n', 'o', 'x' } }, -- [c: previous git hunk
      { ']', group = '[N]ext', mode = { 'n', 'o', 'x' } }, -- ]c: next git hunk
      { '@', desc = 'Execute macro from register', mode = 'n' },
    },
  }

  vim.keymap.set('n', '<leader>w', '<cmd>WhichKey<CR>', { desc = '[W]hichKey (show all keymaps)' })

  -- [[ Colorscheme ]]
  -- You can easily change to a different colorscheme.
  -- Change the name of the colorscheme plugin below, and then
  -- change the command under that to load whatever the name of that colorscheme is.
  --
  -- If you want to see what colorschemes are already installed, you can use `:Telescope colorscheme`.
  vim.pack.add { gh 'ofirgall/ofirkai.nvim' }
  -- try with `:colorscheme midnight`
  vim.pack.add { gh 'dasupradyumna/midnight.nvim' }

  require('ofirkai').setup {}

  vim.api.nvim_create_autocmd('ColorScheme', {
    pattern = 'ofirkai',
    callback = function()
      -- Swap: give DiffAdd what DiffChange had, and vice versa
      local text = vim.api.nvim_get_hl(0, { name = 'DiffText' })
      local change = vim.api.nvim_get_hl(0, { name = 'DiffChange' })

      vim.api.nvim_set_hl(0, 'DiffText', { bg = change.bg, fg = 'none' })
      vim.api.nvim_set_hl(0, 'DiffChange', { bg = text.bg, fg = 'none' })
    end,
  })

  -- Load the colorscheme here. Whatever is set with `:colorscheme` afterwards
  -- (including via `:Telescope colorscheme`) is remembered in stdpath('state')
  -- and restored on the next start, so the name below is only the initial fallback.
  local default_colorscheme = 'ofirkai-darkblue'
  local colorscheme_file = vim.fs.joinpath(vim.fn.stdpath 'state', 'colorscheme')

  vim.api.nvim_create_autocmd('ColorScheme', {
    callback = function()
      -- <amatch> is the name passed to `:colorscheme`; vim.g.colors_name can be
      -- rewritten by the theme itself (ofirkai always sets it to 'ofirkai').
      local name = vim.fn.expand '<amatch>'
      if name ~= '' then pcall(vim.fn.writefile, { name }, colorscheme_file) end
    end,
  })

  local saved_colorscheme = vim.fn.filereadable(colorscheme_file) == 1
    and vim.fn.readfile(colorscheme_file)[1]

  -- Fall back to the default if the remembered theme no longer exists.
  if not (saved_colorscheme and pcall(vim.cmd.colorscheme, saved_colorscheme)) then
    vim.cmd.colorscheme(default_colorscheme)
  end

  -- Highlight todo, notes, etc in comments
  vim.pack.add { gh 'folke/todo-comments.nvim' }
  require('todo-comments').setup { signs = false }

  vim.pack.add { gh 'rcarriga/nvim-notify' }

  require('notify').setup()
  vim.notify = require('notify').notify

  -- [[ mini.nvim ]]
  --  A collection of various small independent plugins/modules
  vim.pack.add { gh 'nvim-mini/mini.nvim' }

  require('mini.trailspace').setup()
  local starter = require('mini.starter')
  starter.setup {
    items = {
      starter.sections.recent_files(5, false, false),
      function()
        local has_courier, courier = pcall(require, 't3courier')
        if not has_courier then return {} end
        local items = vim.tbl_map(function(thread)
          local name = vim.fn.strcharpart(thread.title, 0, 60)
          if name ~= thread.title then name = name .. '…' end
          if thread.project then name = name .. ' · ' .. thread.project end
          return { name = name, section = 'T3 Code', action = thread.open }
        end, courier.recent(3))
        items[#items + 1] = { name = 'T3 threads', section = 'T3 Code', action = courier.pick_recent }
        return items
      end,
      starter.sections.builtin_actions(),
    },
  }
  require('mini.splitjoin').setup()
  require('mini.move').setup()
  -- Free <CR> for selection in pickers: 2d jump moves to <leader><CR>.
  require('mini.jump2d').setup { mappings = { start_jumping = '<leader><CR>' } }
  require('mini.indentscope').setup()
  require('mini.pick').setup()
  -- Registers the `:Pick lsp_symbols` picker (also mapped to `gO` in Section 5).
  require('custom.lsp_symbols')

  -- If a nerd font is available, load the icons modules for pretty icons in various plugins.
  if vim.g.have_nerd_font then
    vim.pack.add { gh 'nvim-tree/nvim-web-devicons' }
    require('nvim-web-devicons').setup {}
    require('mini.icons').setup {
      extension = {
        eta = { glyph = '', hl = 'MiniIconsGreen' },
      },
    }
  end

  -- [[ nvim-cokeline ]]
  --  Buffer tabs: grouped only when a split shows several, unfocused dimmed.
  vim.pack.add { gh 'willothy/nvim-cokeline' }

  local get_hl = require('cokeline.hlgroups').get_hl_attr
  local function current_tab_buffers()
    local bufs = {}
    for _, bufnr in ipairs(vim.fn.tabpagebuflist()) do
      if vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].buflisted then bufs[#bufs + 1] = bufnr end
    end
    table.sort(bufs) -- cokeline orders buffers by number, not by window order
    return bufs
  end

  local function tab_fg(buf)
    return buf.is_focused and get_hl('Normal', 'fg') or get_hl('Comment', 'fg')
  end
  local function tab_bg(buf)
    return buf.is_focused and get_hl('ColorColumn', 'bg') or get_hl('Normal', 'bg')
  end
  local function bar_color(buf)
    return buf.is_focused and get_hl('TabLineSel', 'fg') or get_hl('VertSplit', 'fg')
  end

  -- Padding is invisible and has the highest truncation priority, so it gives
  -- generous spacing when there is room and is dropped first when tabs shrink.
  local function padding(width)
    return {
      text = string.rep(' ', width),
      fg = tab_bg,
      bg = tab_bg,
      truncation = { priority = 99 },
    }
  end

  -- cokeline supplies a path prefix only when filenames collide.
  local prefix = {
    text = function(buf) return buf.unique_prefix end,
    fg = get_hl('Comment', 'fg'),
    truncation = { priority = 4 },
  }

  local components = {
    {
      text = '▍',
      fg = bar_color,
      bg = tab_bg,
      truncation = { priority = 50 },
    },
    padding(4),
    { text = function(buf) return buf.filename end },
    { text = ' ' },
    { text = function(buf) return buf.is_modified and '●' or '' end },
    padding(5),
    {
      text = function(buf)
        local here = current_tab_buffers()
        return #here > 0 and buf.number == here[#here] and ' - ' or ''
      end,
      fg = function() return get_hl('Comment', 'fg') end,
      bg = function() return get_hl('Normal', 'bg') end,
      on_click = function() end, -- inert separator
    },
  }
  if vim.g.have_nerd_font then
    table.insert(components, 3, {
      text = function(buf) return buf.devicon.icon end,
      fg = function(buf)
        if not buf.is_focused then return get_hl('Comment', 'fg') end
        return buf.devicon.color ~= '' and buf.devicon.color or nil
      end,
      truncation = { priority = 3 },
    })
    table.insert(components, 4, prefix)
  else
    table.insert(components, 3, prefix)
  end

  require('cokeline').setup {
    show_if_buffers_are_at_least = 1,
    buffers = {
      new_buffers_position = function(a, b)
        local here = current_tab_buffers()
        if #here < 2 then return a.number < b.number end
        local a_here = vim.tbl_contains(here, a.number)
        local b_here = vim.tbl_contains(here, b.number)
        if a_here ~= b_here then return a_here end
        return a.number < b.number
      end,
    },
    default_hl = {
      fg = tab_fg,
      bg = tab_bg,
    },
    components = components,
    tabs = {
      placement = 'left',
      components = {
        {
          text = function(tab)
            if #vim.api.nvim_list_tabpages() < 2 then return '' end
            local name = vim.t[tab.number] and vim.t[tab.number].t3_name
            if not name then
              local win = vim.api.nvim_tabpage_is_valid(tab.number)
                and vim.api.nvim_tabpage_get_win(tab.number) or nil
              local buf = win and vim.api.nvim_win_get_buf(win)
              name = buf and vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ':t') or ''
            end
            if name == '' then name = 'tab' end
            local named = vim.t[tab.number] and vim.t[tab.number].t3_name
            local limit = named and 20 or 5
            if vim.fn.strdisplaywidth(name) > limit then
              while vim.fn.strcharlen(name) > 0 and vim.fn.strdisplaywidth(name .. '…') > limit do
                name = vim.fn.strcharpart(name, 0, vim.fn.strcharlen(name) - 1)
              end
              name = name .. '…'
            end
            return (' %d %s '):format(tab.index, name)
          end,
          fg = function(tab)
            return get_hl(tab.is_active and 'TabLineSel' or 'Comment', 'fg')
          end,
          bg = function(tab)
            return get_hl(tab.is_active and 'TabLineSel' or 'Normal', 'bg')
          end,
        },
        {
          text = function(tab)
            if #vim.api.nvim_list_tabpages() < 2 then return '' end
            return tab.is_last and '│' or ''
          end,
          fg = function() return get_hl('Comment', 'fg') end,
          bg = function() return get_hl('Normal', 'bg') end,
          on_click = function() end, -- inert separator, not a clickable tab
        },
      },
    },
  }

  -- Cokeline re-sorts on every redraw; redraw on tab switches so the
  -- current-tab group moves to the front immediately.
  vim.api.nvim_create_autocmd('TabEnter', {
    callback = function() vim.cmd.redrawtabline() end,
  })

  -- Better Around/Inside textobjects
  --
  -- Examples:
  --  - va)  - [V]isually select [A]round [)]paren
  --  - yiiq - [Y]ank [I]nside [I]+1 [Q]uote
  --  - ci'  - [C]hange [I]nside [']quote
  require('mini.ai').setup {
    -- NOTE: Avoid conflicts with the built-in incremental selection mappings on Neovim>=0.12 (see `:help treesitter-incremental-selection`)
    mappings = {
      around_next = 'aa',
      inside_next = 'ii',
    },
    n_lines = 500,
  }

  -- Add/delete/replace surroundings (brackets, quotes, etc.)
  --
  -- - saiw) - [S]urround [A]dd [I]nner [W]ord [)]Paren
  -- - sd'   - [S]urround [D]elete [']quotes
  -- - sr)'  - [S]urround [R]eplace [)] [']
  require('mini.surround').setup {
    n_lines = 60,
  }

  -- Simple and easy statusline.
  --  You could remove this setup call if you don't like it,
  --  and try some other statusline plugin
  local statusline = require 'mini.statusline'
  -- Set `use_icons` to true if you have a Nerd Font
  local indent_status = require 'custom.indent_status'

  -- Indent indicator; :IndentConvert / :IndentToggle convert the buffer.
  indent_status.setup()

  -- Drop "<encoding>[<format>]" before the filename starts losing room to the
  -- right-hand sections; filetype and size stay until mini's own truncation.
  local default_fileinfo = statusline.section_fileinfo
  ---@diagnostic disable-next-line: duplicate-set-field
  statusline.section_fileinfo = function(args)
    local info = default_fileinfo(args)
    if statusline.is_truncated(160) and not statusline.is_truncated(args.trunc_width) then
      info = info:gsub('[%w%-]*%[%w+%]%s+', '')
    end
    return info
  end

  -- Keep the indent indicator and its padding on the fileinfo background.
  -- mini.statusline pads each group with a space in the group's highlight; the
  -- default mode highlight is linked to reversed Cursor, which makes that space
  -- a bright block in front of the indicator. Only the location text keeps the
  -- mode highlight.
  statusline.setup {
    use_icons = vim.g.have_nerd_font,
    content = {
      active = function()
        local mode, mode_hl = statusline.section_mode { trunc_width = 120 }
        local git = statusline.section_git { trunc_width = 40 }
        local diff = statusline.section_diff { trunc_width = 75 }
        local diagnostics = statusline.section_diagnostics { trunc_width = 75 }
        local lsp = statusline.section_lsp { trunc_width = 75 }
        local filename = statusline.section_filename { trunc_width = 140 }
        local fileinfo = statusline.section_fileinfo { trunc_width = 120 }
        local search = statusline.section_searchcount { trunc_width = 75 }
        local trailing = indent_status.section { trunc_width = 75 }
          .. '%#' .. mode_hl .. '#%2l:%-2v%#MiniStatuslineFileinfo#'

        return statusline.combine_groups {
          { hl = mode_hl, strings = { mode } },
          { hl = 'MiniStatuslineDevinfo', strings = { git, diff, diagnostics, lsp } },
          '%<',
          { hl = 'MiniStatuslineFilename', strings = { filename } },
          '%=',
          { hl = 'MiniStatuslineFileinfo', strings = { fileinfo } },
          { hl = mode_hl, strings = { search } },
          { hl = 'MiniStatuslineFileinfo', strings = { trailing } },
        }
      end,
    },
  }

  -- ... and there is more!
  --  Check out: https://github.com/nvim-mini/mini.nvim
end

-- ============================================================
-- SECTION 5: SEARCH & NAVIGATION
-- Telescope setup, keymaps, LSP picker mappings
-- ============================================================
do
  -- [[ Fuzzy Finder (files, lsp, etc) ]]
  --
  -- Telescope is a fuzzy finder that comes with a lot of different things that
  -- it can fuzzy find! It's more than just a "file finder", it can search
  -- many different aspects of Neovim, your workspace, LSP, and more!
  --
  -- There are lots of other alternative pickers (like snacks.picker, or fzf-lua)
  -- so feel free to experiment and see what you like!
  --
  -- The easiest way to use Telescope, is to start by doing something like:
  --  :Telescope help_tags
  --
  -- After running this command, a window will open up and you're able to
  -- type in the prompt window. You'll see a list of `help_tags` options and
  -- a corresponding preview of the help.
  --
  -- Two important keymaps to use while in Telescope are:
  --  - Insert mode: <c-/>
  --  - Normal mode: ?
  --
  -- This opens a window that shows you all of the keymaps for the current
  -- Telescope picker. This is really useful to discover what Telescope can
  -- do as well as how to actually do it!

  ---@type (string | vim.pack.Spec)[]
  local telescope_plugins = {
    gh 'nvim-lua/plenary.nvim',
    gh 'nvim-telescope/telescope.nvim',
  }
  if missing_tools.has 'make' then table.insert(telescope_plugins, gh 'nvim-telescope/telescope-fzf-native.nvim') end

  -- NOTE: You can install multiple plugins at once
  vim.pack.add(telescope_plugins)

  -- See `:help telescope` and `:help telescope.setup()`
  -- Filename portion of result paths uses `TelescopeResultsFilename` (linked
  -- to `TelescopeResultsIdentifier` below, so it follows any theme). To use a
  -- background tint instead, e.g.:
  --   vim.api.nvim_set_hl(0, 'TelescopeResultsFilename', { bg = '#3a3a3a' })
  vim.api.nvim_set_hl(0, 'TelescopeResultsFilename', { default = true, link = 'TelescopeResultsIdentifier' })
  require('telescope').setup {
    -- You can put your default mappings / updates / etc. in here
    --  All the info you're looking for is in `:help telescope.setup()`
    --
    defaults = {
      -- Highlight just the basename in `path:line:col:text` results so the
      -- filename stands out from its directory. Offsets are byte-based and
      -- merged with the devicon highlight by `make_entry`.
      path_display = function(_, path)
        local filename = path:match '[^/\\]+$' or path
        return path, { { { #path - #filename, #path }, 'TelescopeResultsFilename' } }
      end,
    },
    -- pickers = {}
  }

  -- Enable Telescope extensions if they are installed
  pcall(require('telescope').load_extension, 'fzf')

  -- See `:help telescope.builtin`
  local builtin = require 'telescope.builtin'
  vim.keymap.set('n', '<leader>sh', builtin.help_tags, { desc = '[S]earch [H]elp' })
  vim.keymap.set('n', '<leader>sk', builtin.keymaps, { desc = '[S]earch [K]eymaps' })
  vim.keymap.set('n', '<leader>sf', builtin.find_files, { desc = '[S]earch [F]iles' })
  -- Like <leader>sf but also lists files hidden by ignore rules and dotfiles.
  -- (.git is excluded explicitly; rg would otherwise dump its contents.)
  vim.keymap.set('n', '<leader>sF', function() builtin.find_files { find_command = { 'rg', '--files', '--color', 'never', '--hidden', '--no-ignore', '--no-ignore-parent', '--glob', '!.git/**' } } end, { desc = '[S]earch all [F]iles (incl. ignored)' })
  vim.keymap.set('n', '<leader>ss', builtin.builtin, { desc = '[S]earch [S]elect Telescope' })
  vim.keymap.set({ 'n', 'v' }, '<leader>sw', builtin.grep_string, { desc = '[S]earch current [W]ord' })
  vim.keymap.set('n', '<leader>sg', builtin.live_grep, { desc = '[S]earch by [G]rep' })
  vim.keymap.set('n', '<leader>sG', function() require('custom.git_diff_grep').pick() end, { desc = '[S]earch [G]it diff lines' })
  vim.keymap.set('n', '<leader>sd', builtin.diagnostics, { desc = '[S]earch [D]iagnostics' })
  vim.keymap.set('n', '<leader>sr', builtin.resume, { desc = '[S]earch [R]esume' })
  vim.keymap.set('n', '<leader>s.', builtin.oldfiles, { desc = '[S]earch Recent Files ("." for repeat)' })
  vim.keymap.set('n', '<leader>sc', builtin.commands, { desc = '[S]earch [C]ommands' })
  vim.keymap.set('n', '<leader><leader>', builtin.buffers, { desc = '[ ] Find existing buffers' })

  -- Add Telescope-based LSP pickers when an LSP attaches to a buffer.
  -- If you later switch picker plugins, this is where to update these mappings.
  vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('telescope-lsp-attach', { clear = true }),
    callback = function(event)
      local buf = event.buf

      -- Find references for the word under your cursor.
      vim.keymap.set('n', 'grr', builtin.lsp_references, { buffer = buf, desc = '[G]oto [R]eferences' })

      -- Jump to the implementation of the word under your cursor.
      -- Useful when your language has ways of declaring types without an actual implementation.
      vim.keymap.set('n', 'gri', builtin.lsp_implementations, { buffer = buf, desc = '[G]oto [I]mplementation' })

      -- Jump to the definition of the word under your cursor.
      -- This is where a variable was first declared, or where a function is defined, etc.
      -- To jump back, press <C-t>.
      vim.keymap.set('n', 'grd', builtin.lsp_definitions, { buffer = buf, desc = '[G]oto [D]efinition' })

      -- Outline of the current document, starting at the symbol under the cursor.
      -- Symbols are things like variables, functions, types, etc.
      -- (`<Tab>` toggles the code preview; `<CR>`/`<C-y>` jump, `<Esc>` cancels.)
      vim.keymap.set('n', 'gO', function() require('custom.lsp_symbols').pick() end, { buffer = buf, desc = 'Open Document Symbols (at cursor)' })

      -- Fuzzy find all the symbols in your current workspace.
      -- Similar to document symbols, except searches over your entire project.
      vim.keymap.set('n', 'gW', builtin.lsp_dynamic_workspace_symbols, { buffer = buf, desc = 'Open Workspace Symbols' })

      -- Jump to the type of the word under your cursor.
      -- Useful when you're not sure what type a variable is and you want to see
      -- the definition of its *type*, not where it was *defined*.
      vim.keymap.set('n', 'grt', builtin.lsp_type_definitions, { buffer = buf, desc = '[G]oto [T]ype Definition' })
    end,
  })

  -- Override default behavior and theme when searching
  vim.keymap.set('n', '<leader>/', function()
    -- You can pass additional configuration to Telescope to change the theme, layout, etc.
    builtin.current_buffer_fuzzy_find(require('telescope.themes').get_dropdown {
      winblend = 10,
      previewer = false,
    })
  end, { desc = '[/] Fuzzily search in current buffer' })

  -- It's also possible to pass additional configuration options.
  --  See `:help telescope.builtin.live_grep()` for information about particular keys
  vim.keymap.set(
    'n',
    '<leader>s/',
    function()
      builtin.live_grep {
        grep_open_files = true,
        prompt_title = 'Live Grep in Open Files',
      }
    end,
    { desc = '[S]earch [/] in Open Files' }
  )

  -- Shortcut for searching your Neovim configuration files
  vim.keymap.set('n', '<leader>sn', function() builtin.find_files { cwd = vim.fn.stdpath 'config', follow = true } end, { desc = '[S]earch [N]eovim files' })

  -- Workspace find & replace with per-line preview and individual sync.
  -- `:GrugFar` opens the editable results buffer; `<localleader>r` replaces,
  -- deleting result lines excludes them, `Sync Line` applies one at a time.
  vim.pack.add { gh 'MagicDuck/grug-far.nvim' }
  require('grug-far').setup {}
  vim.keymap.set({ 'n', 'v' }, '<leader>sR', '<cmd>GrugFar<cr>', { desc = '[S]earch & [R]eplace (workspace)' })

  -- [[ Peek without losing context (overlook.nvim) ]]
  -- Stackable, editable floating popups for LSP definitions, marks, and cursor
  -- positions. No global keymaps of its own; it only maps `q` buffer-locally in
  -- the topmost popup to close it (restoring any prior `q` mapping afterwards).
  vim.pack.add { gh 'WilliamHsieh/overlook.nvim' }
  require('overlook').setup {
    ui = {
      -- Stacked popups shrink by one column; offset them so their right edges
      -- stay lined up with the parent popup's right edge.
      stack_col_offset = 1,
    },
  }

  -- Overlook anchors the first popup at the cursor column, leaving it roughly
  -- centered. Right-align it against the host window instead by overriding
  -- `col` on the computed config before the popup opens. Only the first popup
  -- is anchored to the host; stacked ones anchor to the popup below them and
  -- inherit alignment from `stack_col_offset` above.
  local overlook_popup = require 'overlook.popup'
  local popup_new = overlook_popup.new
  overlook_popup.new = function(opts, ctx)
    local popup = popup_new(opts, ctx)
    if popup and popup.is_first_popup then
      local cfg = popup.win_config
      local border = cfg.border == 'none' and 0 or 2
      cfg.col = math.max(0, vim.api.nvim_win_get_width(cfg.win) - cfg.width - border)
    end
    return popup
  end

  -- `style = 'minimal'` turns off line numbers for Overlook's popups. Restore
  -- the global number/relativenumber settings on each popup right after it
  -- opens: this hook runs for fresh peeks and restored popups alike, and skips
  -- the promote-to-window path (where the window is no longer a popup).
  local popup_set_cursor = overlook_popup.set_cursor_position
  overlook_popup.set_cursor_position = function(winid, lnum, col)
    popup_set_cursor(winid, lnum, col)
    winid = winid == 0 and vim.api.nvim_get_current_win() or winid
    if vim.api.nvim_win_is_valid(winid) and vim.w[winid].is_overlook_popup then
      vim.wo[winid].number = vim.go.number
      vim.wo[winid].relativenumber = vim.go.relativenumber
    end
  end

  -- Bindings recommended by the plugin README, moved from `<leader>p*` to
  -- `<leader>o*` because `<leader>p` is bound to paste the last yank.
  -- `q` inside a popup closes it (built in, see above).
  local overlook = require 'overlook.api'
  -- `od` falls back to a cached telescope word search when LSP has no definition.
  -- `ow`/`oW` are the manual equivalents (cached vs. forced fresh search).
  local word_peek = require 'custom.overlook_word_peek'
  vim.keymap.set('n', '<leader>od', word_peek.definition_with_fallback, { desc = '[O]verlook: peek [d]efinition (word-search fallback)' })
  vim.keymap.set('n', '<leader>ow', word_peek.peek_cached, { desc = '[O]verlook: [w]ord peek (cached)' })
  vim.keymap.set('n', '<leader>oW', word_peek.peek_fresh, { desc = '[O]verlook: [W]ord peek (fresh search)' })
  vim.keymap.set('n', '<leader>op', overlook.peek_cursor, { desc = '[O]verlook: peek [p]osition' })
  vim.keymap.set('n', '<leader>om', overlook.peek_mark, { desc = '[O]verlook: peek [m]ark' })
  vim.keymap.set('n', '<leader>ou', overlook.restore_popup, { desc = '[O]verlook: [u]ndo last popup close' })
  vim.keymap.set('n', '<leader>oU', overlook.restore_all_popups, { desc = '[O]verlook: [U]ndo all popup closes' })
  vim.keymap.set('n', '<leader>oc', overlook.close_all, { desc = '[O]verlook: [c]lose all popups' })
  vim.keymap.set('n', '<leader>of', overlook.switch_focus, { desc = '[O]verlook: switch [f]ocus' })
  vim.keymap.set('n', '<leader>os', overlook.open_in_split, { desc = '[O]verlook: open in [s]plit' })
  vim.keymap.set('n', '<leader>ov', overlook.open_in_vsplit, { desc = '[O]verlook: open in [v]split' })
  vim.keymap.set('n', '<leader>ot', overlook.open_in_tab, { desc = '[O]verlook: open in [t]ab' })
  vim.keymap.set('n', '<leader>oo', overlook.open_in_original_window, { desc = '[O]verlook: open in original window' })
end

-- ============================================================
-- SECTION 6: LSP
-- LSP keymaps, server configuration, Mason tools installations
-- ============================================================
do
  -- [[ LSP Configuration ]]
  -- Brief aside: **What is LSP?**
  --
  -- LSP is an initialism you've probably heard, but might not understand what it is.
  --
  -- LSP stands for Language Server Protocol. It's a protocol that helps editors
  -- and language tooling communicate in a standardized fashion.
  --
  -- In general, you have a "server" which is some tool built to understand a particular
  -- language (such as `gopls`, `lua_ls`, `rust_analyzer`, etc.). These Language Servers
  -- (sometimes called LSP servers, but that's kind of like ATM Machine) are standalone
  -- processes that communicate with some "client" - in this case, Neovim!
  --
  -- LSP provides Neovim with features like:
  --  - Go to definition
  --  - Find references
  --  - Autocompletion
  --  - Symbol Search
  --  - and more!
  --
  -- Thus, Language Servers are external tools that must be installed separately from
  -- Neovim. This is where `mason` and related plugins come into play.
  --
  -- If you're wondering about lsp vs treesitter, you can check out the wonderfully
  -- and elegantly composed help section, `:help lsp-vs-treesitter`

  -- Useful status updates for LSP.
  vim.pack.add { gh 'j-hui/fidget.nvim' }
  require('fidget').setup {}

  --  This function gets run when an LSP attaches to a particular buffer.
  --    That is to say, every time a new file is opened that is associated with
  --    an lsp (for example, opening `main.rs` is associated with `rust_analyzer`) this
  --    function will be executed to configure the current buffer
  vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
    callback = function(event)
      -- NOTE: Remember that Lua is a real programming language, and as such it is possible
      -- to define small helper and utility functions so you don't have to repeat yourself.
      --
      -- In this case, we create a function that lets us more easily define mappings specific
      -- for LSP related items. It sets the mode, buffer and description for us each time.
      local map = function(keys, func, desc, mode)
        mode = mode or 'n'
        vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
      end

      -- Rename the variable under your cursor.
      --  Most Language Servers support renaming across files, etc.
      map('grn', vim.lsp.buf.rename, '[R]e[n]ame')

      -- Execute a code action, usually your cursor needs to be on top of an error
      -- or a suggestion from your LSP for this to activate.
      map('gra', vim.lsp.buf.code_action, '[G]oto Code [A]ction', { 'n', 'x' })

      -- WARN: This is not Goto Definition, this is Goto Declaration.
      --  For example, in C this would take you to the header.
      map('grD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

      -- The following two autocommands are used to highlight references of the
      -- word under your cursor when your cursor rests there for a little while.
      --    See `:help CursorHold` for information about when this is executed
      --
      -- When you move your cursor, the highlights will be cleared (the second autocommand).
      local client = vim.lsp.get_client_by_id(event.data.client_id)
      if client and client:supports_method('textDocument/documentHighlight', event.buf) then
        local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
        vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
          buffer = event.buf,
          group = highlight_augroup,
          callback = vim.lsp.buf.document_highlight,
        })

        vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
          buffer = event.buf,
          group = highlight_augroup,
          callback = vim.lsp.buf.clear_references,
        })

        vim.api.nvim_create_autocmd('LspDetach', {
          group = vim.api.nvim_create_augroup('kickstart-lsp-detach', { clear = true }),
          callback = function(event2)
            vim.lsp.buf.clear_references()
            vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-highlight', buffer = event2.buf }
          end,
        })
      end

      -- The following code creates a keymap to toggle inlay hints in your
      -- code, if the language server you are using supports them
      --
      -- This may be unwanted, since they displace some of your code
      if client and client:supports_method('textDocument/inlayHint', event.buf) then
        map('<leader>th', function() vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf }) end, '[T]oggle Inlay [H]ints')
      end
    end,
  })

  -- Enable the following language servers
  --  Feel free to add/remove any LSPs that you want here. They will automatically be installed.
  --  See `:help lsp-config` for information about keys and how to configure
  ---@type table<string, vim.lsp.Config>
  local servers = {
    clangd = {},
    -- gopls = {},
    -- pyright = {},
    --
    -- Some languages (like rust) have entire language plugins that can be useful:
    --    https://github.com/mrcjkb/rustaceanvim
    --
    -- But for many setups, the LSP (`rust_analyzer`) will work just fine
    -- rust_analyzer = {},

    stylua = {}, -- Used to format Lua code

    -- TypeScript/JavaScript language server (installed + managed by mason).
    -- Deliberately listed in `servers` rather than installed globally, so it
    -- is available on machines where only mason has npm/git access.
    ts_ls = {},

    -- Special Lua Config, as recommended by neovim help docs
    lua_ls = {
      on_init = function(client)
        client.server_capabilities.documentFormattingProvider = false -- Disable formatting (formatting is done by stylua)

        if client.workspace_folders then
          local path = client.workspace_folders[1].name
          if path ~= vim.fn.stdpath 'config' and (vim.uv.fs_stat(path .. '/.luarc.json') or vim.uv.fs_stat(path .. '/.luarc.jsonc')) then return end
        end

        local current_settings = client.config.settings --[[@as lspconfig.settings.lua_ls]]
        client.config.settings.Lua = vim.tbl_deep_extend('force', current_settings.Lua, {
          runtime = {
            version = 'LuaJIT',
            path = { 'lua/?.lua', 'lua/?/init.lua' },
          },
          workspace = {
            checkThirdParty = false,
            -- NOTE: this is a lot slower and will cause issues when working on your own configuration.
            --  See https://github.com/neovim/nvim-lspconfig/issues/3189
            library = vim.api.nvim_get_runtime_file('', true),
          },
        })
      end,
      ---@type lspconfig.settings.lua_ls
      settings = {
        Lua = {
          format = { enable = false }, -- Disable formatting (formatting is done by stylua)
        },
      },
    },
  }

  vim.pack.add {
    gh 'neovim/nvim-lspconfig',
    gh 'mason-org/mason.nvim',
    gh 'mason-org/mason-lspconfig.nvim',
    gh 'WhoIsSethDaniel/mason-tool-installer.nvim',
  }

  -- Automatically install LSPs and related tools to stdpath for Neovim
  require('mason').setup {}

  -- Translates between nvim-lspconfig server names and mason.nvim package names (e.g. lua_ls <-> lua-language-server)
  require('mason-lspconfig').setup {
    automatic_enable = true, -- Change this to true if you want to automatically enable servers that are installed manually (e.g. via :Mason / :MasonInstall)
  }

  -- Ensure the servers and tools above are installed
  --
  -- To check the current status of installed tools and/or manually install
  -- other tools, you can run
  --    :Mason
  --
  -- You can press `g?` for help in this menu.
  local ensure_installed = vim.tbl_keys(servers or {})
  vim.list_extend(ensure_installed, {
    -- You can add other tools here that you want Mason to install
  })

  require('mason-tool-installer').setup { ensure_installed = ensure_installed }

  for name, server in pairs(servers) do
    vim.lsp.config(name, server)
    vim.lsp.enable(name)
  end

  -- 2. Extend tailwindcss config only if it's actually installed. Register the
  -- extension through vim.lsp.config() rather than mutating the resolved
  -- config: blink.cmp (Section 8) calls vim.lsp.config('*', ...) at load time,
  -- which invalidates cached resolved configs and would discard mutations.
  local tw = vim.lsp.config.tailwindcss
  if tw then
    vim.lsp.config('tailwindcss', {
      filetypes = vim.list_extend(vim.deepcopy(tw.filetypes) or {}, { 'eta' }),
      settings = vim.tbl_deep_extend('force', tw.settings or {}, {
        tailwindCSS = {
          includeLanguages = { eta = 'html' },
        },
      }),
    })
  end

  -- Toggle .luacheckrc auto-loading for the current workspace. setup() runs at
  -- startup so workspaces enabled by a previous :LoadLuacheck are restored.
  local useluacheck = dofile(vim.fn.stdpath 'config' .. '/useluacheck.lua')
  useluacheck.setup()
  vim.api.nvim_create_user_command(
    'LoadLuacheck',
    function() useluacheck.toggle() end,
    { desc = 'Toggle .luacheckrc auto-loading for the current workspace' }
  )
end

-- ============================================================
-- SECTION 7: FORMATTING
-- conform.nvim setup and keymap
-- ============================================================
do
  -- [[ Formatting ]]
  vim.pack.add { gh 'stevearc/conform.nvim' }

  -- prettier formats JS/TS/web filetypes; .eta files (https://eta.js.org/)
  -- are formatted through prettier-plugin-eta
  -- (https://www.npmjs.com/package/prettier-plugin-eta), which must be
  -- installed per project (`npm install --save-dev prettier-plugin-eta`).
  -- Everything prettier-related is silently skipped (and recorded for
  -- `:MissingTools`) when the pieces are not installed.
  local prettier_available = missing_tools.has 'prettier'

  -- Find a project-local `prettier-plugin-eta` install for `start_dir` by
  -- walking up the directory tree, returning the absolute path of its entry
  -- point (or nil).
  ---@param start_dir string
  ---@return string|nil
  local function find_eta_plugin(start_dir)
    local pkg_dir = vim.fs.find('node_modules/prettier-plugin-eta', {
      upward = true,
      path = start_dir,
      type = 'directory',
    })[1]
    if not pkg_dir then return nil end

    -- Read package.json to locate the entry point ("exports['.'].import" or "main")
    local ok, pkg = pcall(function() return vim.json.decode(table.concat(vim.fn.readfile(vim.fs.joinpath(pkg_dir, 'package.json')), '\n')) end)
    if not ok or type(pkg) ~= 'table' then return nil end
    local dot = type(pkg.exports) == 'table' and pkg.exports['.'] or nil
    local entry
    if type(dot) == 'table' then
      entry = dot.import or dot.require
    elseif type(dot) == 'string' then
      entry = dot
    end
    entry = entry or pkg.main or 'index.js'
    local path = vim.fs.normalize(vim.fs.joinpath(pkg_dir, entry))
    if vim.uv.fs_stat(path) then return path end
    return nil
  end

  local formatters_by_ft = {}
  local formatters = {}

  if prettier_available then
    for _, ft in ipairs {
      'javascript',
      'javascriptreact',
      'typescript',
      'typescriptreact',
      'css',
      'html',
      'json',
      'yaml',
      'markdown',
    } do
      formatters_by_ft[ft] = { 'prettier' }
    end

    -- eta formatting: stock prettier + the project-local prettier-plugin-eta.
    -- The plugin does not support range formatting, so this formatter only
    -- handles whole buffers. The per-buffer condition keeps a buffer whose
    -- project lacks the plugin from being formatted with a half-working setup;
    -- the plugin is recorded as missing instead (see :MissingTools).
    formatters.prettier_eta = {
      command = require('conform.util').from_node_modules 'prettier',
      condition = function(_, ctx)
        local plugin = find_eta_plugin(vim.fs.dirname(ctx.filename))
        if not plugin then missing_tools.record 'prettier-plugin-eta' end
        return plugin ~= nil
      end,
      args = function(_, ctx)
        local plugin = assert(find_eta_plugin(vim.fs.dirname(ctx.filename)))
        return { '--plugin', plugin, '--stdin-filepath', '$FILENAME' }
      end,
      cwd = require('conform.formatters.prettierd').cwd,
    }

    -- Eta buffers get the formatter; the per-buffer condition keeps a buffer
    -- whose project lacks the plugin from being half-formatted. The plugin is
    -- recorded as missing instead (see :MissingTools), the request to format
    -- is silently skipped, and conform's "no formatters available" notice is
    -- disabled below.
    formatters_by_ft.eta = { 'prettier_eta' }
  end

  -- Lua in Luanti projects is formatted by Flint; `{}` leaves other Lua to the
  -- stylua LSP server through `lsp_format = 'fallback'`.
  local has_luanti, luanti_flint = pcall(require, 'luanti-tools.flint')
  if has_luanti then
    formatters.flint = luanti_flint.conform
    formatters_by_ft.lua = function(bufnr) return luanti_flint.can_format(bufnr) and { 'flint' } or {} end
  end

  require('conform').setup {
    notify_on_error = false,
    -- Silence the "no formatters available for <filetype>" notice. Tools that
    -- are missing are skipped silently and recorded for `:MissingTools`
    -- instead (silently skipping missing optional tools is the desired
    -- behavior here; see the missing_tools module).
    notify_no_formatters = false,
    format_on_save = function(bufnr)
      -- You can specify filetypes to autoformat on save here:
      local enabled_filetypes = {
        -- lua = true,
        -- python = true,
      }
      if enabled_filetypes[vim.bo[bufnr].filetype] then
        return { timeout_ms = 500 }
      else
        return nil
      end
    end,
    default_format_opts = {
      lsp_format = 'fallback', -- Use external formatters if configured below, otherwise use LSP formatting. Set to `false` to disable LSP formatting entirely.
    },
    -- External formatters, see the `if prettier_available then ... end` block above.
    formatters = formatters,
    formatters_by_ft = formatters_by_ft,
  }

  vim.keymap.set({ 'n', 'v' }, '<leader>f', function() require('conform').format { async = true } end, { desc = '[F]ormat buffer' })
end

-- ============================================================
-- SECTION 8: AUTOCOMPLETE & SNIPPETS
-- blink.cmp and luasnip setup
-- ============================================================
do
  -- [[ Snippet Engine ]]

  -- NOTE: You can also specify plugin using a version range for its git tag.
  --  See `:help vim.version.range()` for more info
  vim.pack.add { { src = gh 'L3MON4D3/LuaSnip', version = vim.version.range '2.*' } }
  require('luasnip').setup {}

  -- Maintained HTML/JS snippets from friendly-snippets are shared with aspvbs
  -- buffers; only VBScript builtins, objects and statements are kept locally
  -- (no language server exists for classic ASP).
  vim.pack.add { gh 'rafamadriz/friendly-snippets' }
  require('luasnip.loaders.from_vscode').lazy_load()
  require('luasnip').filetype_extend('aspvbs', { 'html', 'javascript' })
  require 'custom.snippets.aspvbs'

  -- [[ Autocomplete Engine ]]
  vim.pack.add { { src = gh 'saghen/blink.cmp', version = vim.version.range '1.*' } }
  require('blink.cmp').setup {
    keymap = {
      -- 'default' (recommended) for mappings similar to built-in completions
      --   <c-y> to accept ([y]es) the completion.
      --    This will auto-import if your LSP supports it.
      --    This will expand snippets if the LSP sent a snippet.
      -- 'super-tab' for tab to accept
      -- 'enter' for enter to accept
      -- 'none' for no mappings
      --
      -- For an understanding of why the 'default' preset is recommended,
      -- you will need to read `:help ins-completion`
      --
      -- No, but seriously. Please read `:help ins-completion`, it is really good!
      --
      -- All presets have the following mappings:
      -- <tab>/<s-tab>: move to right/left of your snippet expansion
      -- <c-space>: Open menu or open docs if already open
      -- <c-n>/<c-p> or <up>/<down>: Select next/previous item
      -- <c-e>: Hide menu
      -- <c-k>: Toggle signature help
      --
      -- See `:help blink-cmp-config-keymap` for defining your own keymap
      preset = 'default',

      -- For more advanced Luasnip keymaps (e.g. selecting choice nodes, expansion) see:
      --    https://github.com/L3MON4D3/LuaSnip?tab=readme-ov-file#keymaps
    },

    appearance = {
      -- 'mono' (default) for 'Nerd Font Mono' or 'normal' for 'Nerd Font'
      -- Adjusts spacing to ensure icons are aligned
      nerd_font_variant = 'mono',
    },

    completion = {
      -- By default, you may press `<c-space>` to show the documentation.
      -- Optionally, set `auto_show = true` to show the documentation after a delay.
      documentation = { auto_show = false, auto_show_delay_ms = 500 },
    },

    sources = {
      default = { 'lsp', 'path', 'snippets' },
    },

    snippets = { preset = 'luasnip' },

    -- Blink.cmp includes an optional, recommended rust fuzzy matcher,
    -- which automatically downloads a prebuilt binary when enabled.
    --
    -- Use the Rust matcher (frizbee): better sorting, typo resistance,
    -- proximity/frecency, and Unicode support. A prebuilt binary is
    -- downloaded once on startup; failures fall back to Lua with a warning.
    --
    -- See `:help blink-cmp-config-fuzzy` for more information
    fuzzy = { implementation = 'prefer_rust_with_warning' },

    -- Shows a signature help window while you type arguments for a function
    signature = { enabled = true },
  }
end

-- ============================================================
-- SECTION 9: TREESITTER
-- Parser installation, syntax highlighting, folds, indentation
-- ============================================================
do
  -- Eta templates have their own tree-sitter grammar: embedded_template
  -- (https://github.com/tree-sitter/tree-sitter-embedded-template). It is
  -- also used for ERB/EJS templates; the `eta` filetype maps to it, and the
  -- javascript injection for template code is configured under
  -- queries/embedded_template/injections.scm (nvim-treesitter's stock query
  -- injects ruby, correct for ERB but not for eta). Registering before the
  -- FileType autocmd below makes `vim.treesitter.language.get_lang 'eta'`
  -- resolve to 'embedded_template'.
  vim.treesitter.language.register('embedded_template', 'eta')

  -- The installed zsh grammar rejects the "<>" node still used by
  -- nvim-treesitter's zsh highlights query, which errors on any zsh buffer
  -- (including Telescope previews). Use the bash grammar/queries for zsh;
  -- they cover zsh scripts fine. Registering here also fixes other callers of
  -- vim.treesitter.language.get_lang('zsh'), not just the FileType hook below.
  vim.treesitter.language.register('bash', 'zsh')

  -- ASP/VBScript has no tree-sitter grammar. Use the html grammar so <script>
  -- contents get the same injected JavaScript highlighting as .html files.
  -- The legacy aspvbs syntax is re-enabled in treesitter_try_attach() below so
  -- <% ... %> VBScript blocks keep their highlighting.
  vim.treesitter.language.register('html', 'aspvbs')

  -- [[ Configure Treesitter ]]
  --  Used to highlight, edit, and navigate code
  --
  --  See `:help nvim-treesitter-intro`

  -- NOTE: You can also specify a branch or a specific commit
  vim.pack.add { { src = gh 'nvim-treesitter/nvim-treesitter', version = 'main' } }

  -- Ensure basic parsers are installed
  local parsers = {
    'bash',
    'c',
    'diff',
    'html',
    'javascript',
    'lua',
    'luadoc',
    'markdown',
    'markdown_inline',
    'query',
    'tsx',
    'typescript',
    'vim',
    'vimdoc',
    'embedded_template',
  }
  require('nvim-treesitter').install(parsers)

  -- Programmatic HTML tag closing/renaming from tree-sitter nodes rather than
  -- a hand-maintained tag list. aspvbs borrows the html parser registered
  -- above, so it needs an alias to the html tag config.
  vim.pack.add { gh 'windwp/nvim-ts-autotag' }
  require('nvim-ts-autotag').setup {
    aliases = { aspvbs = 'html' },
    per_filetype = {
      -- The html parser sees <% ... %> as broken markup, so let the guarded
      -- mapping below handle closing and skip the rename side effect.
      aspvbs = { enable_close = false, enable_rename = false },
    },
  }

  -- Guard autotag's closing in ASP buffers: <% ... %> and <!-- ... --> are
  -- parsed as broken html, so a bare "<x>" inside them would get a bogus
  -- closer. The tag name itself still comes from autotag's tree-sitter nodes.
  vim.api.nvim_create_autocmd('FileType', {
    pattern = 'aspvbs',
    callback = function(ev)
      vim.keymap.set('i', '>', function()
        if vim.bo.buftype ~= '' or not vim.bo.modifiable or vim.bo.readonly then
          vim.api.nvim_feedkeys('>', 'n', false)
          return
        end
        local row, col = unpack(vim.api.nvim_win_get_cursor(0))
        local before = vim.api.nvim_get_current_line():sub(1, col)
        vim.api.nvim_buf_set_text(0, row - 1, col, row - 1, col, { '>' })

        local in_asp = (before:find('<%', 1, true) or 0) > (before:find('%>', 1, true) or 0)
        local in_comment = (before:find('<!--', 1, true) or 0) > (before:find('-->', 1, true) or 0)
        local line = before .. '>'
        local tag_start = line:find('<[%a][%w%-]*[^>]*>$')
        local prev = tag_start and line:sub(tag_start - 1, tag_start - 1) or ''
        if not in_asp and not in_comment and tag_start and not prev:match('%w') then
          pcall(function() require('nvim-ts-autotag.internal').close_tag() end)
        end
        vim.api.nvim_win_set_cursor(0, { row, col + 1 })
      end, { buffer = ev.buf, noremap = true, silent = true })
    end,
  })

  ---@param buf integer
  ---@param language string
  local function treesitter_try_attach(buf, language)
    -- Check if the buffer is valid (might not be after install completes)
    if not vim.api.nvim_buf_is_valid(buf) then return end

    -- Check if a parser exists and load it
    if not vim.treesitter.language.add(language) then return end

    -- Enable syntax highlighting and other treesitter features
    vim.treesitter.start(buf, language)

    -- start() clears the legacy regex syntax. ASP files have no VBScript
    -- grammar, so keep the aspvbs syntax alongside the html parser: it covers
    -- the <% ... %> blocks that tree-sitter does not understand.
    if vim.bo[buf].filetype == 'aspvbs' then vim.bo[buf].syntax = 'ON' end

    -- Enable treesitter based folds
    -- For more info on folds see `:help folds`
    -- vim.wo.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
    -- vim.wo.foldmethod = 'expr'

    -- Check if treesitter indentation is available for this language, and if so enable it
    -- in case there is no indent query, the indentexpr will fallback to the vim's built in one
    local has_indent_query = vim.treesitter.query.get(language, 'indents') ~= nil

    -- HTML uses the runtime indenter; it handles nested <script> correctly.
    if language == 'html' and vim.bo[buf].filetype ~= 'aspvbs' then
      vim.api.nvim_buf_call(buf, function() vim.cmd.runtime 'indent/html.vim' end)
      vim.bo[buf].indentexpr = 'HtmlIndent()'
      return
    end

    -- C-family and JS-family use the Whitesmiths helper; aspvbs keeps its own.
    if has_indent_query and vim.bo[buf].filetype ~= 'aspvbs' then
      local white_expr = {
        c = 'expr',
        cpp = 'expr',
        javascript = 'js_expr',
        javascriptreact = 'js_expr',
        typescript = 'js_expr',
        tsx = 'js_expr',
      }
      local fn = white_expr[language]
      vim.bo[buf].indentexpr = fn
        and ("v:lua.require'custom.whitesmiths_indent'." .. fn .. "()")
        or "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end

  local available_parsers = require('nvim-treesitter').get_available()
  vim.api.nvim_create_autocmd('FileType', {
    callback = function(args)
      local buf, filetype = args.buf, args.match

      local language = vim.treesitter.language.get_lang(filetype)
      if not language then return end

      local installed_parsers = require('nvim-treesitter').get_installed 'parsers'

      if vim.tbl_contains(installed_parsers, language) then
        -- Enable the parser if it is already installed
        treesitter_try_attach(buf, language)
      elseif vim.tbl_contains(available_parsers, language) then
        -- If a parser is available in `nvim-treesitter`, auto-install it and enable it after the installation is done
        require('nvim-treesitter').install(language):await(function() treesitter_try_attach(buf, language) end)
      else
        -- Try to enable treesitter features in case the parser exists but is not available from `nvim-treesitter`
        treesitter_try_attach(buf, language)
      end
    end,
  })

  -- Block-aware indent fallback for aspvbs/eta.
  require('custom.indent').setup()

  -- Show the enclosing function/class/etc. pinned above the viewport. With
  -- `mode = 'topline'` the context follows the first visible line rather than
  -- the cursor, so it stays steady while moving around inside a block.
  -- `multiwindow` keeps context visible in Overlook's popups, which are never
  -- focused after a peek; cap theirs at two lines so it doesn't eat the peek.
  vim.pack.add { gh 'nvim-treesitter/nvim-treesitter-context' }
  local tscontext = require 'treesitter-context'
  tscontext.setup { mode = 'topline', multiwindow = true }

  local context_get = require('treesitter-context.context').get
  require('treesitter-context.context').get = function(winid)
    local win = winid or vim.api.nvim_get_current_win()
    local config = tscontext.config
    local prev = rawget(config, 'max_lines')
    if vim.api.nvim_win_is_valid(win) and vim.w[win].is_overlook_popup then config.max_lines = 2 end
    local ok, ranges, lines = pcall(context_get, winid)
    if prev == nil then rawset(config, 'max_lines', nil) else config.max_lines = prev end
    if not ok then error(ranges, 0) end
    return ranges, lines
  end
end

-- ============================================================
-- SECTION 10: OPTIONAL EXAMPLES / NEXT STEPS
-- kickstart.plugins.* examples
-- ============================================================
do
  -- The following comments only work if you have downloaded the kickstart repo, not just copy pasted the
  -- init.lua. If you want these files, they are in the repository, so you can just download them and
  -- place them in the correct locations.

  -- NOTE: Next step on your Neovim journey: Add/Configure additional plugins for Kickstart
  --
  --  Here are some example plugins that I've included in the Kickstart repository.
  --  Uncomment any of the lines below to enable them (you will need to restart nvim).
  --
  -- require 'kickstart.plugins.debug'
  -- require 'kickstart.plugins.indent_line'
  require 'kickstart.plugins.autopairs'
  require('custom.autotag_backspace').setup()

  -- NOTE: You can add your own plugins, configuration, etc. in `lua/custom/plugins/*.lua`.
  --
  -- For independent modules, uncomment the convenience loader:
  require 'custom.plugins'
  --
  -- `custom.plugins` automatically loads files from that directory, but their
  -- order is unspecified. If plugins depend on each other, keep them in the same
  -- file and put their `vim.pack.add()` and `setup()` calls in the required order.
  --
  -- If separate modules need a specific order, require them explicitly instead:
  -- require 'custom.plugins.colorscheme'
  -- require 'custom.plugins.ui'
  -- require 'custom.plugins.git'
end

-- The line beneath this is called `modeline`. See `:help modeline`
-- vim: ts=2 sts=2 sw=2 et
