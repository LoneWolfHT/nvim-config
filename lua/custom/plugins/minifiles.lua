-- by LandarVargan (AI-written), MIT
-- mini.files: on-demand floating file explorer (replaces neo-tree).
-- No sidebar: `nvim .` replaces netrw with the explorer at startup, and `\`
-- toggles it elsewhere, rooted at the current file. Dotfiles and
-- gitignored entries stay visible but are dimmed with `MiniFilesIgnored`.
-- `.git` is hidden outright (the explorer can delete/rename entries).
local MiniFiles = require 'mini.files'

vim.api.nvim_set_hl(0, 'MiniFilesIgnored', { default = true, link = 'Comment' })
-- The file currently open in the target window (mini.files has no built-in
-- highlight for it; applied through `content.highlight` below).
vim.api.nvim_set_hl(0, 'MiniFilesCurrent', { default = true, bold = true, underline = true })

local function stat_mtime(path)
  local st = vim.uv.fs_stat(path)
  return st and (st.mtime.sec * 1e9 + st.mtime.nsec) or -1
end

-- All ignore files affecting `dir`: its own and every ancestor `.gitignore`
-- up to the repo toplevel, plus the repo exclude file, index, and the global
-- excludes file. Their mtimes (ns precision) form the cache key, so ignore
-- edits, staging, and file churn all invalidate — including from ancestor
-- directories and tracked-status changes (`git add -f`), which a bare dir
-- mtime would miss.
local function ignore_key(dir, ctx)
  local parts = { stat_mtime(dir) }
  local d = dir
  while true do
    table.insert(parts, stat_mtime(d .. '/.gitignore'))
    if d == ctx.top or d == '/' or d == '' then break end
    local parent = vim.fn.fnamemodify(d, ':h')
    -- `fnamemodify('.', ':h')` is '.', so a relative path would loop forever
    -- and peg the CPU. Bail out instead of hanging the explorer.
    if parent == d or parent == '' then break end
    d = parent
  end
  table.insert(parts, stat_mtime(ctx.gitdir .. '/info/exclude'))
  table.insert(parts, stat_mtime(ctx.gitdir .. '/index'))
  table.insert(parts, ctx.excludes and stat_mtime(ctx.excludes) or -1)
  return table.concat(parts, ':')
end

local ignored_cache = {} -- [dir] = { key, gen, names = { [basename] = true } }
local context_cache = {} -- [dir] = ctx | false (`false` means "not a git repo")

-- mini.files calls `content.highlight` once per entry, but a directory's
-- ignore fingerprint cannot change during a single buffer update. Cache it per
-- render generation (bumped by mini.files after each buffer update) so the
-- mtime stats run once per directory instead of once per entry. Refreshes and
-- freshly opened explorers get a new generation, so ignore edits are still
-- picked up exactly as before.
local render_gen = 0
vim.api.nvim_create_autocmd('User', {
  pattern = 'MiniFilesBufferUpdate',
  callback = function() render_gen = render_gen + 1 end,
})

-- Window files are opened in. mini.files registers the explorer only after its
-- first render, so `get_explorer_state()` is nil during that render; remember
-- the target window from the `\` toggle and refresh it once the explorer opens.
local target_win = nil
local function target_path()
  local state = MiniFiles.get_explorer_state()
  local win = state and state.target_window or target_win
  if not win or not vim.api.nvim_win_is_valid(win) then return nil end
  local name = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win))
  if name == '' then return nil end
  return vim.fs.normalize(name)
end

local function is_open_in_target(path)
  local cur = target_path()
  return cur ~= nil and vim.fs.normalize(path) == cur
end

-- Highlight runs once per entry, so share the target path within a render.
local target_path_cache = { gen = -1, path = nil }
local function rendered_target_path()
  if target_path_cache.gen == render_gen then return target_path_cache.path end
  target_path_cache = { gen = render_gen, path = target_path() }
  return target_path_cache.path
end

-- Memoized: the two `git` calls here used to run for *every rendered entry*,
-- which made opening a directory with many files take seconds.
local function repo_context(dir)
  local cached = context_cache[dir]
  if cached ~= nil then
    if cached == false then return nil end
    return cached
  end
  if vim.fn.executable 'git' == 0 then
    context_cache[dir] = false
    return nil
  end
  local out = vim.fn.systemlist { 'git', '-C', dir, 'rev-parse', '--show-toplevel', '--absolute-git-dir' }
  if vim.v.shell_error ~= 0 or #out < 2 or out[1] == '' then
    context_cache[dir] = false
    return nil
  end
  local excludes = vim.fn.systemlist({ 'git', '-C', dir, 'config', '--get', 'core.excludesFile' })[1]
  if vim.v.shell_error ~= 0 or not excludes or excludes == '' then
    excludes = nil
  else
    excludes = vim.fn.expand(excludes)
  end
  local ctx = { top = out[1], gitdir = out[2], excludes = excludes }
  context_cache[dir] = ctx
  return ctx
end

local function git_ignored_names(dir)
  local ctx = repo_context(dir)
  if not ctx then return {} end
  local hit = ignored_cache[dir]
  if hit and hit.gen == render_gen then return hit.names end
  local key = ignore_key(dir, ctx)
  if hit and hit.key == key then
    hit.gen = render_gen
    return hit.names
  end
  local names = {}
  local ok, entries = pcall(vim.fn.readdir, dir)
  if ok and #entries > 0 then
    -- NUL framing: basenames can contain newlines. `vim.system` (unlike
    -- `vim.fn.system`) passes NUL bytes through stdin untouched.
    -- Exit 1 just means nothing matched; anything else nonzero (e.g. 128
    -- outside a repo) means the output is not a match list (git writes
    -- errors to stdout here) and must be discarded.
    local sys = vim.system({ 'git', '-C', dir, 'check-ignore', '-z', '--stdin' }, { stdin = table.concat(entries, '\0') }):wait()
    if sys.code == 0 or sys.code == 1 then
      for _, path in ipairs(vim.split(sys.stdout, '\0', { plain = true })) do
        if path ~= '' then names[path] = true end
      end
    end
  end
  ignored_cache[dir] = { key = key, gen = render_gen, names = names }
  return names
end

local function is_dimmed(fs_entry)
  if fs_entry.name:sub(1, 1) == '.' then return true end
  local dir = vim.fn.fnamemodify(fs_entry.path, ':h')
  return git_ignored_names(dir)[fs_entry.name] == true
end

MiniFiles.setup {
  -- Do not replace netrw generally; `nvim .` is handled by the VimEnter hook below.
  options = { use_as_default_explorer = false },
  content = {
    -- `.git` stays hidden (old neo-tree `never_show`); everything else
    -- shows, with dotfiles/gitignored entries dimmed, not removed.
    filter = function(fs_entry) return fs_entry.name ~= '.git' end,
    highlight = function(fs_entry)
      local cur = rendered_target_path()
      if cur and fs_entry.path == cur then return 'MiniFilesCurrent' end
      if is_dimmed(fs_entry) then return 'MiniFilesIgnored' end
      return MiniFiles.default_highlight(fs_entry)
    end,
  },
}

-- Buffer-local keys for every directory window. mini.files creates a fresh
-- buffer per directory, so install them as buffers are created (after its own
-- mappings, which these intentionally override).
vim.api.nvim_create_autocmd('User', {
  pattern = 'MiniFilesExplorerOpen',
  callback = function()
    local state = MiniFiles.get_explorer_state()
    if state and state.target_window then target_win = state.target_window end
  end,
})

vim.api.nvim_create_autocmd('User', {
  pattern = 'MiniFilesBufferCreate',
  callback = function(ev)
    local buf = ev.data.buf_id
    -- Escape closes the explorer from any of its windows (including the
    -- preview), like `q`, without needing to toggle `\` again.
    vim.keymap.set('n', '<Esc>', MiniFiles.close, { buffer = buf, desc = 'Close explorer' })

    -- Buffer names are `minifiles://<id>/<path>`, not plain paths. Directory
    -- windows are the ones mini.files gave its `l` mapping to (preview/file
    -- buffers are not navigated).
    local is_dir_window = false
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(buf, 'n')) do
      if m.lhs == 'l' then is_dir_window = true; break end
    end
    if not is_dir_window then return end

    -- Select: open a file and close the picker; expand a folder like `l`.
    vim.keymap.set('n', '<CR>', function()
      for _ = 1, vim.v.count1 do MiniFiles.go_in { close_on_file = true } end
    end, { buffer = buf, desc = 'Select entry (open file and close / expand folder)' })

    -- Go in: a file opens without closing; a second `l` on that same, now-open
    -- file closes the picker. Folders and counts keep the default behavior.
    vim.keymap.set('n', 'l', function()
      local count = vim.v.count1
      local entry = MiniFiles.get_fs_entry()
      if not entry or entry.fs_type ~= 'file' or count > 1 then
        for _ = 1, count do MiniFiles.go_in() end
        return
      end
      if is_open_in_target(entry.path) then
        MiniFiles.close()
      else
        MiniFiles.go_in()
      end
    end, { buffer = buf, desc = 'Go in (second l on an open file closes)' })
  end,
})

-- The help window is a separate buffer (no MiniFilesBufferCreate event); give
-- it the same Escape behaviour as its `q` mapping.
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'minifiles-help',
  callback = function(ev)
    vim.keymap.set('n', '<Esc>', '<cmd>close<CR>', { buffer = ev.buf, desc = 'Close help window' })
  end,
})

-- `\` toggles: close an open explorer, else reveal the current file
-- (or cwd for unnamed, terminal, deleted-file, and other non-path buffers).
vim.keymap.set('n', '\\', function()
  if MiniFiles.get_explorer_state() ~= nil then
    MiniFiles.close()
    return
  end
  target_win = vim.api.nvim_get_current_win()
  local path = vim.api.nvim_buf_get_name(0)
  if path == '' or (vim.fn.filereadable(path) == 0 and vim.fn.isdirectory(path) == 0) then
    MiniFiles.open(nil, false)
  else
    MiniFiles.open(path, false)
  end
end, { desc = 'MiniFiles toggle at current file' })

-- `nvim .` normally opens a netrw directory buffer. Replace it with mini.files
-- at startup: the netrw buffer is dropped and the target window behind the
-- floating explorer is left empty, so only the explorer is visible.
vim.api.nvim_create_autocmd('VimEnter', {
  once = true,
  callback = function()
    if vim.fn.has('ttyin') ~= 1 then return end
    local args = vim.fn.argv()
    if #args ~= 1 or args[1] ~= '.' then return end
    local dir = vim.fn.fnamemodify('.', ':p')
    local explorer_tab = vim.api.nvim_get_current_tabpage()
    local netrw_win = vim.api.nvim_get_current_win()
    local netrw_buf = vim.api.nvim_win_get_buf(netrw_win)
    -- Only replace the directory buffer; `-c 'edit file'` may already have
    -- changed it (netrw on 0.12, built-in dir.lua on 0.13).
    if vim.fn.isdirectory(vim.api.nvim_buf_get_name(netrw_buf)) ~= 1 then return end

    -- A screen too small for the float (e.g. a huge cmdheight) must not
    -- abort VimEnter with an uncaught error.
    if not pcall(MiniFiles.open, dir, false) then return end
    vim.schedule(function()
      local state = MiniFiles.get_explorer_state()
      if not state or #state.windows == 0 then return end
      local explorer_win = state.windows[1].win_id
      if not vim.api.nvim_win_is_valid(explorer_win)
          or not vim.api.nvim_win_is_valid(netrw_win) then return end

      -- Keep the normal window (mini.files' target) but drop the netrw buffer:
      -- the floating explorer covers it, and opened files land here. Closing it
      -- would make Neovim create an empty window and mini.files close on focus
      -- loss, which is why the explorer only flashed at startup.
      local empty = vim.api.nvim_create_buf(false, false)
      vim.api.nvim_win_set_buf(netrw_win, empty)
      if vim.api.nvim_buf_is_valid(netrw_buf) then
        pcall(vim.api.nvim_buf_delete, netrw_buf, { force = true })
      end
      if vim.api.nvim_get_current_tabpage() == explorer_tab
          and vim.api.nvim_get_current_win() == netrw_win then
        vim.api.nvim_set_current_win(explorer_win)
      end
    end)
  end,
})

-- After the startup explorer closes, later `\` toggles use the normal target.
vim.api.nvim_create_autocmd('User', {
  pattern = 'MiniFilesExplorerClose',
  callback = function() target_win = nil end,
})
