-- Statusline indent indicator; conversion delegated to tabs-vs-spaces.nvim.
-- MIT, by LandarVargan (AI-written).
local M = {}

local function level_width(buf) return vim.bo[buf].shiftwidth > 0 and vim.bo[buf].shiftwidth or vim.bo[buf].tabstop end

---@param args table?
---@return string
function M.section(args)
  local mini = require 'mini.statusline'
  local winid = vim.g.statusline_winid
  local buf = winid and vim.api.nvim_win_is_valid(winid) and vim.api.nvim_win_get_buf(winid) or vim.api.nvim_get_current_buf()
  local kind = vim.bo[buf].expandtab and 'spaces' or 'tabs'
  local width = level_width(buf)
  if args and mini.is_truncated(args.trunc_width) then kind = vim.bo[buf].expandtab and 's' or 't' end
  return ('%s[%d] '):format(kind, width)
end

---@param buf integer
---@param opts {expandtab: boolean, width: integer}
function M.convert(buf, opts)
  local plugin = require 'tabs-vs-spaces'
  local source = opts.expandtab and 'tabs' or 'spaces'
  vim.api.nvim_buf_call(buf, function() plugin.convert(source, 0, opts.width > 0 and opts.width or nil) end)
  vim.cmd.redrawstatus()
end

local modes = {
  spaces = function(width) return { expandtab = true, width = width or 0 } end,
  tabs = function(width) return { expandtab = false, width = width or 0 } end,
}

function M.toggle(buf) M.convert(buf, modes[vim.bo[buf].expandtab and 'tabs' or 'spaces'](level_width(buf))) end

function M.setup()
  vim.api.nvim_create_user_command('IndentConvert', function(opts)
    local mode = opts.fargs[1]
    local build = mode and modes[mode] or nil
    if not build then
      vim.notify('IndentConvert: expected spaces [width] or tabs [width]', vim.log.levels.WARN)
      return
    end
    M.convert(vim.api.nvim_get_current_buf(), build(tonumber(opts.fargs[2])))
  end, {
    nargs = '+',
    complete = function() return vim.tbl_keys(modes) end,
    desc = 'Set indent style/width and convert the buffer',
  })

  vim.api.nvim_create_user_command(
    'IndentToggle',
    function() M.toggle(vim.api.nvim_get_current_buf()) end,
    { desc = 'Toggle tabs/spaces at the current level width' }
  )
end

return M
