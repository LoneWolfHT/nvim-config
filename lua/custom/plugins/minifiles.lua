-- by LandarVargan (AI-written), MIT
-- mini.files: on-demand floating file explorer (replaces neo-tree).
-- No sidebar and no directory hijacking (`nvim .` stays a plain netrw
-- buffer): it opens via `\`, rooted at the current file. Dotfiles and
-- gitignored entries stay visible but are dimmed with `MiniFilesIgnored`.
-- `.git` is hidden outright (the explorer can delete/rename entries).
local MiniFiles = require 'mini.files'

vim.api.nvim_set_hl(0, 'MiniFilesIgnored', { default = true, link = 'Comment' })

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
  -- Never hijack directory buffers; netrw keeps handling `nvim <dir>`.
  options = { use_as_default_explorer = false },
  content = {
    -- `.git` stays hidden (old neo-tree `never_show`); everything else
    -- shows, with dotfiles/gitignored entries dimmed, not removed.
    filter = function(fs_entry) return fs_entry.name ~= '.git' end,
    highlight = function(fs_entry)
      if is_dimmed(fs_entry) then return 'MiniFilesIgnored' end
      return MiniFiles.default_highlight(fs_entry)
    end,
  },
}

-- `\` toggles: close an open explorer, else reveal the current file
-- (or cwd for unnamed, terminal, deleted-file, and other non-path buffers).
vim.keymap.set('n', '\\', function()
  if MiniFiles.get_explorer_state() ~= nil then
    MiniFiles.close()
    return
  end
  local path = vim.api.nvim_buf_get_name(0)
  if path == '' or (vim.fn.filereadable(path) == 0 and vim.fn.isdirectory(path) == 0) then
    MiniFiles.open(nil, false)
  else
    MiniFiles.open(path, false)
  end
end, { desc = 'MiniFiles toggle at current file' })
