-- by LandarVargan (AI-written), MIT
-- Whitesmiths style: standalone braces one level in; the query handles the rest.
-- C++ class/namespace braces are not styled (documented in AGENTS.md).
local M = {}

local function get_line(lnum) return vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or '' end

local function query_indent(lnum) return require('nvim-treesitter.indent').get_indent(lnum) end

--- Standalone C compound_statement brace.
---@param lnum integer
---@return boolean
local function is_block_brace(lnum)
  local line = get_line(lnum)
  local col = line:find '%S'
  if not col then return false end
  col = col - 1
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

  for child in node:iter_children() do
    if child:type() == '{' then
      local row, open_col = child:start()
      return get_line(row + 1):sub(1, open_col):match '^%s*$' ~= nil
    end
  end
  return false
end

local js_langs = { javascript = true, typescript = true, tsx = true }

--- JS-family tree covering lnum.
local function js_tree_for(lnum)
  local parser = vim.treesitter.get_parser(0)
  if not parser then return end
  parser:parse()
  local found
  parser:for_each_tree(function(tstree, tree)
    if not js_langs[tree:lang()] or not tstree then return end
    local root = tstree:root()
    local start_row, _, end_row = root:range()
    if lnum - 1 >= start_row and lnum - 1 < end_row then
      if not found or root:byte_length() < found:root():byte_length() then found = tstree end
    end
  end)
  return found
end

--- A brace token whose block opens on its own line.
local function standalone_owner(node)
  if node:type() ~= '{' and node:type() ~= '}' then return end
  local block = node:parent()
  if not block then return end
  local open_row
  for child in block:iter_children() do
    if child:type() == '{' then
      open_row = child:start()
      break
    end
  end
  local owner = block:parent()
  if open_row and owner and owner:start() ~= open_row then return owner:start() + 1 end
end

---@param lnum integer
---@return integer
local function js_indent(lnum)
  local query = query_indent(lnum)
  local tree = js_tree_for(lnum)
  if not tree then return query end

  local line = get_line(lnum)
  local col = (line:find '%S' or 1) - 1
  local node = tree:root():descendant_for_range(lnum - 1, col, lnum - 1, col + 1)
  local owner_lnum = standalone_owner(node)
  if not owner_lnum then return query end

  return math.max(0, query_indent(owner_lnum)) + vim.fn.shiftwidth()
end

--- C-family indentexpr.
---@return integer
function M.expr()
  local indent = query_indent(vim.v.lnum)
  if indent < 0 or not is_block_brace(vim.v.lnum) then return indent end
  return indent + vim.fn.shiftwidth()
end

--- JS/TS/TSX indentexpr.
---@return integer
function M.js_expr() return js_indent(vim.v.lnum) end

return M
