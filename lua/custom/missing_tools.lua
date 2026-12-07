-- by LandarVargan (AI-written), MIT
-- Tracks optional system tools that were expected but not found.
--
-- Any config code that wants to use an external program should call
-- `missing_tools.has('name')` first and silently skip the related feature
-- when it returns false. Tools registered with `missing_tools.record` are
-- recorded as well. Either way, nothing errors and nothing is installed;
-- the missing names are collected here and can be listed at any time with
-- `:MissingTools`.
--
-- The user command is created when this module is first required, so make
-- sure the module is loaded early (init.lua requires it).

local M = {}

---@type table<string, true>
M.missing = {}

--- Check whether `cmd` is executable. Returns true and records nothing when
--- it is; otherwise records `cmd` as missing and returns false.
---@param cmd string
---@return boolean
function M.has(cmd)
  if vim.fn.executable(cmd) == 1 then return true end
  M.missing[cmd] = true
  return false
end

--- Record `name` as missing. Use this for tools that are not executables
--- (e.g. an npm package), so they show up in `:MissingTools` too.
--- Repeated calls with the same name are de-duplicated.
---@param name string
function M.record(name) M.missing[name] = true end

vim.api.nvim_create_user_command('MissingTools', function()
  local names = vim.tbl_keys(M.missing)
  if #names == 0 then
    vim.notify('MissingTools: all checked tools are available', vim.log.levels.INFO)
    return
  end
  table.sort(names)
  vim.notify(
    'MissingTools: the following are missing, features using them were silently skipped:\n- '
      .. table.concat(names, '\n- '),
    vim.log.levels.WARN
  )
end, { desc = 'List optional system tools that are missing (features using them were skipped)' })

return M
