-- Per-language indent fallbacks; blank-line maps and buffer installation.
local M = {}

local common = require 'custom.indent.common'
local languages = {
  aspvbs = require 'custom.indent.aspvbs',
  eta = require 'custom.indent.eta',
}

function M.fallback(lnum)
  local lang = languages[vim.bo.filetype]
  return lang and lang.fallback(lnum) or 0
end

function M.setup()
  -- Runs after treesitter's FileType hook.
  vim.api.nvim_create_autocmd('FileType', {
    callback = function(args)
      if not languages[vim.bo[args.buf].filetype] then
        if vim.bo[args.buf].indentexpr == common.FALLBACK_EXPR then vim.bo[args.buf].indentexpr = '' end
        return
      end
      common.install(args.buf)
    end,
  })
  vim.api.nvim_create_autocmd({ 'BufNewFile', 'BufEnter' }, {
    callback = function(args)
      if vim.bo[args.buf].filetype == '' and vim.bo[args.buf].buftype == '' then common.install(args.buf) end
    end,
  })

  -- Blank lines: S starts at indentexpr. Counts pass through.
  for _, key in ipairs { 'i', 'I', 'a', 'A' } do
    vim.keymap.set('n', key, function()
      if vim.v.count > 0 then return key end
      if
        vim.bo.indentexpr ~= ''
        and common.trimmed(vim.api.nvim_get_current_line()) == ''
        and vim.bo.buftype == ''
        and vim.bo.modifiable
        and not vim.bo.readonly
      then
        return 'S'
      end
      return key
    end, { expr = true, desc = 'Enter insert at the computed indent on blank lines' })
  end
end

return M
