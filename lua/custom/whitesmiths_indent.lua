-- by LandarVargan (AI-written), MIT
-- Whitesmiths-style indentation for C-family buffers: a block's braces sit one
-- level in from the statement that owns them, and the statements inside share
-- that level. Treesitter already computes the statement indents; standalone
-- `{`/`}` lines just need one extra shiftwidth added back.
local M = {}

local function get_line(lnum) return vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or '' end

--- Is `lnum` a standalone brace of a treesitter compound_statement?
---@param lnum integer
---@return boolean
local function is_block_brace(lnum)
  local line = get_line(lnum)
  local col = line:find '%S'
  if not col then return false end
  col = col - 1 -- treesitter columns are 0-indexed
  local char = line:sub(col + 1, col + 1)
  if char ~= '{' and char ~= '}' then return false end

  local parser = vim.treesitter.get_parser(0)
  if not parser then return false end
  local tree = parser:parse()[1]
  if not tree then return false end

  local node = tree:root():descendant_for_range(lnum - 1, col, lnum - 1, col + 1)
  while node and node:type() ~= 'compound_statement' do
    node = node:parent()
  end
  if not node then return false end

  -- A brace on the same line as its statement is K&R; leave that alone.
  for child in node:iter_children() do
    if child:type() == '{' then
      local row, open_col = child:start()
      return get_line(row + 1):sub(1, open_col):match '^%s*$' ~= nil
    end
  end
  return false
end

--- indentexpr for C-family buffers.
---@return integer
function M.expr()
  local indent = require('nvim-treesitter.indent').get_indent(vim.v.lnum)
  if indent < 0 or not is_block_brace(vim.v.lnum) then return indent end
  return indent + vim.fn.shiftwidth()
end

return M
