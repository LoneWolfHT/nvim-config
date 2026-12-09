-- Shared helpers for the per-language indent fallbacks.
local M = {}

local FALLBACK_EXPR = "v:lua.require'custom.indent'.fallback(v:lnum)"

function M.line_at(lnum) return vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or '' end

function M.trimmed(line) return line:match '^%s*(.-)%s*$' end

-- Strip ASP delimiters so the same patterns match <% If x Then %>.
function M.code(line) return M.trimmed(line):lower():gsub('^<%%%s*', ''):gsub('%s*%%>$', '') end

function M.matches_any(s, patterns)
  for _, pattern in ipairs(patterns) do
    if s:match(pattern) then return true end
  end
  return false
end

function M.opens_block(line, openers)
  local s = M.code(line)
  if s == '' or s:match '^//' or s:match '^%-%-' or s:match "^'" then return false end
  if s:match '^<%a[^>]-%s*/>$' then return false end
  local last = s:sub(-1)
  if last == '{' or last == '(' or last == '[' then return true end
  return M.matches_any(s, openers)
end

---@param lnum integer
---@param openers string[]
---@param closers string[]
---@return integer
function M.fallback(lnum, openers, closers)
  if lnum < 1 then return 0 end

  local prev = lnum - 1
  while prev >= 1 and M.trimmed(M.line_at(prev)) == '' do
    prev = prev - 1
  end
  if prev < 1 then return 0 end

  local shift = vim.fn.shiftwidth()
  local base = vim.fn.indent(prev)
  if M.opens_block(M.line_at(prev), openers) then base = base + shift end
  if M.matches_any(M.code(M.line_at(lnum)), closers) then base = base - shift end
  return math.max(0, base)
end

function M.install(buf)
  if vim.bo[buf].indentexpr ~= '' or vim.bo[buf].cindent or vim.bo[buf].smartindent then return end
  vim.bo[buf].indentexpr = FALLBACK_EXPR
end

M.FALLBACK_EXPR = FALLBACK_EXPR
return M
