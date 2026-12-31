-- by LandarVargan (AI-written), MIT
local M = {}

--- Where lines `s` to `e` of one text are in another; nil when all of them are gone.
function M.follow_lines(old, new, s, e)
  if vim.deep_equal(old, new) then return s, e end
  local function join(lines) return table.concat(lines, '\n') .. '\n' end
  local hunks = vim.text.diff(join(old), join(new), { result_type = 'indices', linematch = 60 })
  local function place(line, is_end)
    local shift = 0
    for _, hunk in ipairs(hunks) do
      local from, count, to, now = unpack(hunk)
      -- Without lines on one side, the number there is that of the line before.
      if count == 0 then from = from + 1 end
      if now == 0 then to = to + 1 end
      if line < from then break end
      if line < from + count then
        if now == 0 then return is_end and to - 1 or to end
        if is_end and line == from + count - 1 then return to + now - 1 end
        return to + math.min(line - from, now - 1)
      end
      shift = shift + now - count
    end
    return line + shift
  end
  local first, last = place(s), place(e, true)
  if first <= last then return first, last end
end

local function channels(color)
  return { math.floor(color / 65536) % 256, math.floor(color / 256) % 256, color % 256 }
end

local function mix(a, b, amount)
  local from, to, out = channels(a), channels(b), 0
  for i = 1, 3 do out = out * 256 + math.floor(from[i] + (to[i] - from[i]) * amount + 0.5) end
  return out
end

--- The background of one group moved toward the text color of another; nil with
--- terminal colors or a transparent theme.
---@param amount number 0..1
function M.tint(back, text, amount)
  local function color(group, key)
    return vim.api.nvim_get_hl(0, { name = group, link = false })[key]
      or vim.api.nvim_get_hl(0, { name = 'Normal', link = false })[key]
  end
  local bg, fg = color(back, 'bg'), color(text, 'fg')
  if not vim.o.termguicolors or not bg or not fg then return end
  return mix(bg, fg, amount)
end

local computed = {} -- highlight group -> what was last put there

--- Set a group whose colors depend on the theme, unless the user or the theme
--- defines it. Not every theme clears the groups of the one before.
function M.set_computed_hl(name, value)
  local now = vim.api.nvim_get_hl(0, { name = name })
  if next(now) and not vim.deep_equal(now, computed[name]) then return end
  vim.api.nvim_set_hl(0, name, value)
  computed[name] = vim.api.nvim_get_hl(0, { name = name })
end

function M.debounce(ms, fn)
  local timer = vim.uv.new_timer()
  return function(...)
    local args = { ... }
    timer:start(ms, 0, vim.schedule_wrap(function() fn(unpack(args)) end))
  end
end

return M
