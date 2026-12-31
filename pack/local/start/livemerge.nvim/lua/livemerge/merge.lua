-- by LandarVargan (AI-written), MIT
-- Two changed versions of a text put together, by line.
local M = {}

local function join(lines)
  return table.concat(lines, '\n') .. '\n'
end

--- What changed, as { lo, hi, from, to }: lines lo to hi of `old` became from to `to` of
--- `new`. Counted from 0, the end is not included.
---@return integer[][]
function M.hunks(old, new)
  return vim.tbl_map(function(hunk)
    local lo, count, from, now = unpack(hunk)
    -- Without lines on one side, the number there is that of the line before.
    lo, from = count == 0 and lo or lo - 1, now == 0 and from or from - 1
    return { lo, lo + count, from, from + now }
  end, vim.text.diff(join(old), join(new), { result_type = 'indices' }))
end

--- `mine` with what `theirs` changed since `base`. Where both changed the same lines, mine
--- stay and are in `conflicts`, with the lines of theirs.
---@return { lines: string[], changed: integer[][], conflicts: { from: integer, to: integer, theirs: string[] }[] }
---   `changed` are { from, to } of what came from theirs, counted like the hunks
function M.merge(base, mine, theirs)
  local all = {}
  for side, lines in ipairs { mine, theirs } do
    for _, hunk in ipairs(M.hunks(base, lines)) do
      all[#all + 1] = { lo = hunk[1], hi = hunk[2], grows = hunk[4] - hunk[3] - (hunk[2] - hunk[1]), side = side }
    end
  end
  table.sort(all, function(a, b)
    if a.lo ~= b.lo then return a.lo < b.lo end
    if a.hi ~= b.hi then return a.hi < b.hi end
    return a.side < b.side
  end)
  -- Hunks that touch the same lines, or both insert in the same place, go together.
  local groups = {}
  for _, hunk in ipairs(all) do
    local group = groups[#groups]
    if not group or not (hunk.lo < group.hi or hunk.lo == hunk.hi and group.lo == group.hi and hunk.lo == group.lo) then
      group = { lo = hunk.lo, hi = hunk.hi, grows = {} }
      groups[#groups + 1] = group
    end
    group.hi = math.max(group.hi, hunk.hi)
    group.grows[hunk.side] = (group.grows[hunk.side] or 0) + hunk.grows
  end

  local out, at, shift = { lines = {}, changed = {}, conflicts = {} }, 0, { 0, 0 }
  for _, group in ipairs(groups) do
    vim.list_extend(out.lines, base, at + 1, group.lo)
    at = group.hi
    local text = {}
    for side, lines in ipairs { mine, theirs } do
      local from = group.lo + shift[side]
      shift[side] = shift[side] + (group.grows[side] or 0)
      text[side] = vim.list_slice(lines, from + 1, group.hi + shift[side])
    end
    local from = #out.lines
    vim.list_extend(out.lines, text[group.grows[1] and 1 or 2])
    if not group.grows[1] then
      out.changed[#out.changed + 1] = { from, #out.lines }
    elseif group.grows[2] and not vim.deep_equal(text[1], text[2]) then
      out.conflicts[#out.conflicts + 1] = { from = from, to = #out.lines, theirs = text[2] }
    end
  end
  vim.list_extend(out.lines, base, at + 1)
  return out
end

return M
