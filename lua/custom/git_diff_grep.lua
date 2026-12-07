-- by LandarVargan (AI-written), MIT
-- Telescope picker for lines that are added or removed in uncommitted changes.
-- `<leader>sG` opens the picker; `<CR>` replaces open Diffviews with the selected
-- file's diff, `<S-CR>` opens another one without closing the existing views.

local actions = require 'telescope.actions'
local action_state = require 'telescope.actions.state'
local conf = require('telescope.config').values
local finders = require 'telescope.finders'
local pickers = require 'telescope.pickers'
local previewers = require 'telescope.previewers'

local M = {}

---@param root string
---@param args string[]
---@return string[] output
---@return integer code
local function git(root, args)
  local cmd = { 'git', '-C', root }
  vim.list_extend(cmd, args)
  local out = vim.fn.systemlist(cmd)
  return out, vim.v.shell_error
end

---@return string?
local function repo_root()
  local name = vim.api.nvim_buf_get_name(0)
  local dir = name ~= '' and vim.fs.dirname(name) or vim.uv.cwd()
  if not dir then return nil end

  local out, code = git(dir, { 'rev-parse', '--show-toplevel' })
  if code ~= 0 then
    local cwd = vim.uv.cwd()
    if cwd and cwd ~= dir then
      out, code = git(cwd, { 'rev-parse', '--show-toplevel' })
    end
  end
  if code ~= 0 or #out == 0 then return nil end
  return out[1]
end

---@param abs string
---@return boolean
local function is_binary(abs)
  local fd = vim.uv.fs_open(abs, 'r', 438)
  if not fd then return true end
  local data = vim.uv.fs_read(fd, 8192, 0)
  vim.uv.fs_close(fd)
  return data == nil or data:find('\0', 1, true) ~= nil
end

---@param root string
---@param entries table[]
local function add_untracked(root, entries)
  local out = git(root, { '-c', 'core.quotepath=false', 'ls-files', '--others', '--exclude-standard' })
  for _, rel in ipairs(out) do
    local abs = root .. '/' .. rel
    if not is_binary(abs) then
      local ok, lines = pcall(vim.fn.readfile, abs)
      if ok then
        for lnum, line in ipairs(lines) do
          entries[#entries + 1] = {
            kind = '+',
            lnum = lnum,
            text = line,
            new_path = rel,
            untracked = true,
          }
        end
      end
    end
  end
end

---@param root string
---@return table[]?
---@return string? err
local function collect_entries(root)
  local out, code = git(root, { '-c', 'core.quotepath=false', 'diff', 'HEAD', '--unified=0', '--no-color', '--no-ext-diff' })
  if code ~= 0 then
    -- Unborn branch: there is no HEAD to compare against.
    out, code = git(root, { '-c', 'core.quotepath=false', 'diff', '--cached', '--unified=0', '--no-color', '--no-ext-diff' })
  end
  if code ~= 0 then return nil, 'git diff failed' end

  local entries = {}
  local old_path, new_path, deleted
  local old_line, new_line = 0, 0
  local in_hunk = false

  for _, line in ipairs(out) do
    if line:match '^diff %-%-git ' then
      old_path, new_path, deleted = nil, nil, false
      old_line, new_line = 0, 0
      in_hunk = false
    elseif not in_hunk and line:match '^%-%-%- ' then
      old_path = line:match '^%-%-%- a/(.*)$'
    elseif not in_hunk and line:match '^%+%+%+ ' then
      new_path = line:match '^%+%+%+ b/(.*)$'
      -- A deleted file has `/dev/null` on the new side; keep the old path so the
      -- removed lines are still usable and can be previewed from HEAD.
      if not new_path then
        deleted = true
        new_path = old_path
      end
    elseif line:match '^@@' then
      in_hunk = true
      local os, ns = line:match '^@@ %-(%d+)[^ ]* %+(%d+)[^ ]* @@'
      old_line = tonumber(os) or 1
      new_line = tonumber(ns) or 1
    elseif in_hunk then
      local sign = line:sub(1, 1)
      if sign == '-' then
        entries[#entries + 1] = {
          kind = '-',
          lnum = old_line,
          text = line:sub(2),
          old_path = old_path,
          new_path = new_path,
          deleted = deleted,
        }
        old_line = old_line + 1
      elseif sign == '+' then
        entries[#entries + 1] = {
          kind = '+',
          lnum = new_line,
          text = line:sub(2),
          old_path = old_path,
          new_path = new_path,
          deleted = deleted,
        }
        new_line = new_line + 1
      elseif sign == ' ' then
        old_line = old_line + 1
        new_line = new_line + 1
      end
    end
  end

  add_untracked(root, entries)
  return entries
end

---@param root string
---@param rel string?
---@param cache table<string, string[]>
---@return string[]
local function head_lines(root, rel, cache)
  if not rel then return {} end
  if cache[rel] then return cache[rel] end
  local out, code = git(root, { 'show', 'HEAD:' .. rel })
  if code ~= 0 then out = {} end
  cache[rel] = out
  return out
end

---@param root string
---@param cache table<string, string[]>
local function make_previewer(root, cache)
  return previewers.new_buffer_previewer {
    title = 'Diff line',
    define_preview = function(self, entry, status)
      local e = entry.value
      local path = e.kind == '-' and e.old_path or e.new_path
      local lines
      if e.kind == '-' then
        lines = head_lines(root, e.old_path, cache)
      else
        local ok, read = pcall(vim.fn.readfile, root .. '/' .. e.new_path)
        lines = ok and read or {}
      end

      local buf = self.state.bufnr
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

      if path then
        local ft = vim.filetype.match { filename = root .. '/' .. path } or vim.filetype.match { contents = lines }
        if ft then vim.bo[buf].filetype = ft end
      end

      local lnum = math.max(1, math.min(e.lnum, #lines))
      -- The previewer switches the window to this buffer on a schedule, so wait
      -- for that before moving the cursor.
      local winid = status.winid or self.state.winid
      vim.schedule(function()
        if winid and vim.api.nvim_win_is_valid(winid) then pcall(vim.api.nvim_win_set_cursor, winid, { lnum, 0 }) end
      end)
    end,
  }
end

---@param root string
local function close_all_diffviews()
  local ok, lib = pcall(require, 'diffview.lib')
  if not ok then return end

  local tabs = {}
  for _, view in ipairs(lib.views) do
    if view.tabpage and vim.api.nvim_tabpage_is_valid(view.tabpage) then tabs[#tabs + 1] = view.tabpage end
  end

  local diffview = require 'diffview'
  for _, tab in ipairs(tabs) do
    if vim.api.nvim_tabpage_is_valid(tab) then
      pcall(vim.api.nvim_set_current_tabpage, tab)
      pcall(diffview.close)
    end
  end
end

---@param root string
---@param entry table
local function open_diff(root, entry)
  local rel = entry.new_path or entry.old_path
  if not rel then return end

  local ok, diffview = pcall(require, 'diffview')
  if not ok then
    vim.notify('Git diff picker: diffview.nvim is unavailable', vim.log.levels.ERROR)
    return
  end

  -- HEAD diffs do not include untracked files; show those as new files in the
  -- index view instead. `--selected-file` matters most there because the index
  -- view may list other untracked files despite the path filter.
  local abs = root .. '/' .. rel
  local args = { '-C' .. root }
  if not entry.untracked then args[#args + 1] = 'HEAD' end
  args[#args + 1] = '--selected-file=' .. abs
  vim.list_extend(args, { '--', rel })

  local opened, err = pcall(diffview.open, args)
  if not opened then vim.notify('Git diff picker: ' .. tostring(err), vim.log.levels.ERROR) end
end

---@param root string
---@param entries table[]
local function show(root, entries)
  local cache = {}

  pickers
    .new({}, {
      prompt_title = 'Uncommitted diff lines',
      finder = finders.new_table {
        results = entries,
        entry_maker = function(e)
          local path = e.kind == '-' and e.old_path or e.new_path
          local display = string.format('%s %s:%d  %s', e.kind, path or '?', e.lnum, e.text)
          if e.deleted then display = display .. '  [deleted]' end

          -- `filename` is only used by Telescope's secondary select actions. `<CR>`
          -- is overridden below and opens a Diffview instead.
          local filename
          if e.kind == '-' then
            if not e.deleted and e.old_path then filename = root .. '/' .. e.old_path end
          elseif e.new_path then
            filename = root .. '/' .. e.new_path
          end

          return {
            value = e,
            display = display,
            ordinal = (path or '') .. ' ' .. e.text,
            filename = filename,
            lnum = e.lnum,
            col = 1,
          }
        end,
      },
      previewer = make_previewer(root, cache),
      sorter = conf.generic_sorter {},
      attach_mappings = function(_, map)
        local function select(keep_existing)
          return function(prompt_bufnr)
            local entry = action_state.get_selected_entry()
            actions.close(prompt_bufnr)
            if not entry then return end
            vim.schedule(function()
              if not keep_existing then close_all_diffviews() end
              open_diff(root, entry.value)
            end)
          end
        end

        map('i', '<CR>', select(false))
        map('n', '<CR>', select(false))
        map('i', '<S-CR>', select(true))
        map('n', '<S-CR>', select(true))
        return true
      end,
    })
    :find()
end

function M.pick()
  -- git is a system program; silently skip (and record) when it is missing
  if not require('custom.missing_tools').has 'git' then return end
  local root = repo_root()
  if not root then
    vim.notify('Git diff picker: not inside a git repository', vim.log.levels.WARN)
    return
  end

  local entries, err = collect_entries(root)
  if not entries then
    vim.notify('Git diff picker: ' .. (err or 'failed to read diff'), vim.log.levels.ERROR)
    return
  end
  if #entries == 0 then
    vim.notify('Git diff picker: no uncommitted lines', vim.log.levels.INFO)
    return
  end

  show(root, entries)
end

return M
