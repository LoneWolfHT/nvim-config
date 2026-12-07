-- by LandarVargan (AI-written), MIT
-- mini.pick picker for LSP document symbols.
-- Unlike telescope's lsp_document_symbols, this opens with the symbol under (or
-- nearest to) the cursor selected, so `gO` starts at your rough location.

local MiniPick = require 'mini.pick'

local M = {}

local SOURCE_NAME = 'LSP Symbols'

-- `<C-y>` is an alias for `<CR>`: choose the current item and jump to it.
local function choose_current()
  local matches = MiniPick.get_picker_matches()
  local item = matches and matches.current
  if item == nil then return true end

  local choose = MiniPick.get_picker_opts().source.choose
  local ok, res = pcall(choose, item)
  if not ok then vim.schedule(function() vim.notify('Symbol jump failed: ' .. tostring(res), vim.log.levels.ERROR) end) end
  return not (ok and res)
end

---@param range table LSP Range (0-based line/character)
---@param row integer 0-based row
---@param col integer 0-based column
---@return boolean
local function contains(range, row, col)
  local start, finish = range.start, range['end']
  if row < start.line or row > finish.line then return false end
  if row == start.line and col < start.character then return false end
  if row == finish.line and col >= finish.character then return false end
  return true
end

--- Line-based containment: the start of a symbol's body is often indented, so a
--- cursor at column 1 on that line should still count as being inside it.
---@param range table LSP Range
---@param row integer 0-based row
local function line_in_range(range, row) return row >= range.start.line and row <= range['end'].line end

---@param row integer 0-based row
---@param range table LSP Range
local function line_distance(row, range)
  if row < range.start.line then return range.start.line - row end
  if row > range['end'].line then return row - range['end'].line end
  return 0
end

---@param range table LSP Range
local function span(range)
  local lines = range['end'].line - range.start.line
  return lines * 1000 + (range['end'].character - range.start.character)
end

---@param kind integer? LSP SymbolKind number
local function icon_for(kind)
  if not kind or not vim.g.have_nerd_font then return '' end
  local name = (vim.lsp.protocol.SymbolKind[kind] or ''):lower():gsub('%s', '')
  local ok, glyph = pcall(function() return require('mini.icons').get('lsp', name) end)
  return ok and glyph or ''
end

---@param items table[]
---@param symbol table DocumentSymbol or SymbolInformation
---@param depth integer
---@param bufnr integer
local function add_symbol(items, symbol, depth, bufnr)
  if type(symbol) ~= 'table' then return end
  local range = symbol.range or (symbol.location and symbol.location.range)
  if not range or not range.start or not range['end'] then return end

  local selection = symbol.selectionRange or range
  local name = symbol.name or '(unnamed)'
  local icon = icon_for(symbol.kind)
  local item_bufnr = bufnr
  if symbol.location and symbol.location.uri then
    local ok, uri_bufnr = pcall(vim.uri_to_bufnr, symbol.location.uri)
    if ok and uri_bufnr ~= 0 then item_bufnr = uri_bufnr end
  end

  items[#items + 1] = {
    text = string.rep('  ', depth) .. (icon == '' and '' or icon .. ' ') .. name,
    bufnr = item_bufnr,
    lnum = selection.start.line + 1,
    col = selection.start.character + 1,
    end_lnum = selection['end'].line + 1,
    end_col = selection['end'].character + 1,
    name = name,
    kind = symbol.kind,
    depth = depth,
    range = range,
    selection_range = selection,
  }

  for _, child in ipairs(symbol.children or {}) do
    add_symbol(items, child, depth + 1, item_bufnr)
  end
end

---@param results table<integer, table>
---@param bufnr integer
---@return table[]
local function collect_items(results, bufnr)
  local items, seen = {}, {}
  for _, response in pairs(results) do
    local symbols = response and not response.err and response.result
    if type(symbols) == 'table' then
      local flattened = {}
      for _, symbol in ipairs(symbols) do
        add_symbol(flattened, symbol, 0, bufnr)
      end
      for _, item in ipairs(flattened) do
        local pos = ('%d:%d:%d:%d'):format(item.lnum, item.col, item.end_lnum, item.end_col)
        local key = pos .. ':' .. tostring(item.kind) .. ':' .. item.name
        if not seen[key] then
          seen[key] = true
          items[#items + 1] = item
        end
      end
    end
  end

  -- Keep the outline in document order; a parent starts before its children.
  table.sort(items, function(a, b)
    if a.lnum ~= b.lnum then return a.lnum < b.lnum end
    if a.col ~= b.col then return a.col < b.col end
    return a.depth < b.depth
  end)
  return items
end

---@param a table
---@param b table
local function better_score(a, b)
  if a[1] ~= b[1] then return a[1] > b[1] end
  if a[2] ~= b[2] then return a[2] > b[2] end
  if a[3] ~= b[3] then return a[3] < b[3] end
  if a[4] ~= b[4] then return a[4] < b[4] end
  return a[5] > b[5]
end

---@param items table[]
---@param row integer 0-based cursor row
---@param col integer 0-based cursor column
---@return integer index of the item closest to the cursor
local function nearest_index(items, row, col)
  local best, best_score
  for i, item in ipairs(items) do
    local in_selection = contains(item.selection_range, row, col) and 1 or 0
    local in_range = line_in_range(item.range, row) and 1 or 0
    local distance = in_range == 1 and 0 or line_distance(row, item.range)
    local score = { in_selection, in_range, distance, span(item.range), item.depth }
    if best_score == nil or better_score(score, best_score) then
      best, best_score = i, score
    end
  end
  return best or 1
end

---@param items table[]
---@param current integer index of the item to select on open
function M.start(items, current)
  local positioned = false

  MiniPick.start {
    mappings = {
      choose_cy = { char = '<C-y>', func = choose_current },
    },
    source = {
      items = items,
      name = SOURCE_NAME,
      -- MiniPick sets items (and matches) asynchronously and resets its
      -- current index to the first match along the way. Position on the
      -- requested symbol after that initial matching, keeping the outline in
      -- document order instead of moving the item to the top of the list.
      match = function(stritems, inds, query)
        if not positioned and #query == 0 and #inds > 0 then
          positioned = true
          vim.schedule(function()
            local opts = MiniPick.is_picker_active() and MiniPick.get_picker_opts()
            if not opts or opts.source.name ~= SOURCE_NAME then return end
            if #(MiniPick.get_picker_query() or {}) ~= 0 then return end
            MiniPick.set_picker_match_inds({ current }, 'current')
          end)
        end
        return MiniPick.default_match(stritems, inds, query)
      end,
      preview = function(buf_id, item)
        MiniPick.default_preview(buf_id, item, {
          n_context_lines = 2 * vim.o.lines,
          line_position = 'center',
        })
      end,
    },
  }
end

--- Query the LSP and open the symbol picker. Mapped to `gO`.
function M.pick()
  local bufnr = vim.api.nvim_get_current_buf()
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1] - 1, cursor[2]

  local clients = vim.lsp.get_clients { bufnr = bufnr, method = 'textDocument/documentSymbol' }
  if #clients == 0 then
    vim.notify('No LSP client with document symbols attached to this buffer', vim.log.levels.WARN)
    return
  end

  vim.lsp.buf_request_all(bufnr, 'textDocument/documentSymbol', {
    textDocument = { uri = vim.uri_from_bufnr(bufnr) },
  }, function(results)
    local items = collect_items(results, bufnr)
    if #items == 0 then
      vim.notify('No document symbols found', vim.log.levels.WARN)
      return
    end

    local current = nearest_index(items, row, col)
    -- Start from the window that held the cursor when the request was made.
    vim.schedule(function()
      local win = vim.api.nvim_get_current_win()
      if vim.api.nvim_win_get_buf(win) ~= bufnr then
        for _, candidate in ipairs(vim.api.nvim_list_wins()) do
          if vim.api.nvim_win_get_buf(candidate) == bufnr then
            win = candidate
            break
          end
        end
      end
      vim.api.nvim_win_call(win, function() M.start(items, current) end)
    end)
  end)
end

MiniPick.registry.lsp_symbols = M.pick

return M
