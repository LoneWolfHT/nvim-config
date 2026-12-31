-- by LandarVargan (AI-written), MIT
-- quilt.nvim: code from several files in one editable buffer, `:w` saves them all.
-- https://github.com/rashedInt32/quilt.nvim
-- Pinned: the wrappers below replace functions the plugin doesn't document.
vim.pack.add { { src = 'https://github.com/rashedInt32/quilt.nvim', version = '3911e48' } }

-- Quilt's own actions are under <leader>e, so which-key lists them. The LSP keys (K, gd, gr*) stay
-- quilt's defaults: the usual ones don't work in a quilt, which has no language server attached.
require('quilt').setup {
  keys = {
    open = '<leader>eo',
    next = '<leader>ej',
    prev = '<leader>ek',
    expand = '<leader>e+',
    shrink = '<leader>e-',
    drop = '<leader>ex',
  },
}

-- Lines that matched a grep get a faint wash, halfway between the Normal and CursorLine
-- backgrounds (CursorLine alone would be full-width and indistinguishable under the cursor).
local function set_grep_hl()
  local normal = vim.api.nvim_get_hl(0, { name = 'Normal', link = false })
  local cursor = vim.api.nvim_get_hl(0, { name = 'CursorLine', link = false })
  if normal.bg and cursor.bg then
    local bg, place = 0, 65536
    for _, shift in ipairs { 65536, 256, 1 } do
      local a, b = math.floor(normal.bg / shift) % 256, math.floor(cursor.bg / shift) % 256
      bg = bg + math.floor((a + b) / 2 + 0.5) * place
      place = place / 256
    end
    vim.api.nvim_set_hl(0, 'QuiltGrepMatch', { bg = bg })
  else
    vim.api.nvim_set_hl(0, 'QuiltGrepMatch', { link = 'CursorLine' })
  end
end
set_grep_hl()
vim.api.nvim_create_autocmd('ColorScheme', {
  group = vim.api.nvim_create_augroup('custom_quilt_grep_hl', { clear = true }),
  callback = set_grep_hl,
})
-- These work anywhere and open a new quilt.
vim.keymap.set('n', '<leader>er', '<cmd>Quilt refs<CR>', { desc = 'Quilt: [R]eferences' })
vim.keymap.set('n', '<leader>eq', '<cmd>Quilt<CR>', { desc = 'Quilt: [Q]uickfix list' })
vim.keymap.set('n', '<leader>ee', '<cmd>Quilt diagnostics<CR>', { desc = 'Quilt: [E]rrors and other diagnostics' })
vim.keymap.set('n', '<leader>eh', '<cmd>Quilt git<CR>', { desc = 'Quilt: unstaged git [H]unks' })
vim.keymap.set('n', '<leader>eg', function()
  vim.ui.input({ prompt = 'Quilt grep: ', default = vim.fn.expand '<cword>' }, function(pattern)
    if pattern and pattern ~= '' then require('quilt').command { 'grep', pattern } end
  end)
end, { desc = 'Quilt: [G]rep' })
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('custom_quilt_keys', { clear = true }),
  pattern = 'quilt',
  callback = function(args)
    vim.keymap.set('n', '<leader>eu', '<cmd>Quilt refresh<CR>', { buffer = args.buf, desc = 'quilt: refresh ([U]pdate)' })
    -- Definitions are on `grd` in other buffers (Section 6 of init.lua).
    vim.keymap.set('n', 'grd', 'gd', { buffer = args.buf, remap = true, desc = 'quilt: definition' })
    require('custom.quilt_keys').attach(args.buf)
  end,
})

local FUNCTIONS = {}
-- stylua: ignore
for _, node_type in ipairs {
  'function_declaration', 'function_definition', 'function_expression', 'function_item', 'function_statement',
  'generator_function', 'generator_function_declaration', 'arrow_function', 'func_literal',
  'closure_expression', 'lambda_expression', 'local_function_statement',
  'method', 'singleton_method', 'method_declaration', 'method_definition',
  'constructor_declaration', 'init_declaration',
} do
  FUNCTIONS[node_type] = true
end

-- Rows (0-based, end-exclusive) of the innermost function around these rows.
-- One that fits on the rows themselves doesn't count: it would show less than the context does.
local function function_around(buf, first, stop)
  local ok, parser = pcall(vim.treesitter.get_parser, buf, nil, { error = false })
  if not ok or not parser or not pcall(parser.parse, parser, { first, stop }) then return end

  local line = vim.api.nvim_buf_get_lines(buf, first, first + 1, false)[1]
  local last = vim.api.nvim_buf_get_lines(buf, stop - 1, stop, false)[1]
  local eol = math.max(#line - 1, 0)
  for _, range in ipairs {
    { first, #line:match '^%s*', stop - 1, #last },
    { first, eol, first, eol }, -- `local f = function()` is only inside the function at its end
  } do
    local tree = parser:language_for_range(range)
    while tree do
      local node = tree:named_node_for_range(range)
      while node do
        local start_row, _, end_row, end_col = node:range()
        if end_col > 0 then end_row = end_row + 1 end
        if FUNCTIONS[node:type()] and end_row >= stop and end_row - start_row > stop - first then return start_row, end_row end
        node = node:parent()
      end
      tree = tree:parent() -- out of an injected language, such as a comment
    end
  end
end

local sources = require 'quilt.sources'

-- Grep hits are tagged as they come back, and to_ranges records each tagged hit's rows
-- against its source buffer. The first decor.render of the new quilt claims the set, so
-- later renders (refresh, expand, edits) keep drawing the same matches.
local pending_matches = {} ---@type table<integer, boolean>[][]
local matches_by_qbuf = {} ---@type table<integer, table<integer, boolean>[]>
local grep = sources.grep
sources.grep = function(pattern, opts, cb)
  grep(pattern, opts, function(hits, err)
    if hits then
      for _, hit in ipairs(hits) do
        hit.quilt_grep = true
      end
    end
    cb(hits, err)
  end)
end

local to_ranges = sources.to_ranges
sources.to_ranges = function(hits, context)
  local ranges, created = to_ranges(hits, 0)
  local matches ---@type table<integer, boolean>[]?
  local by_name
  for _, hit in ipairs(hits) do
    if hit.quilt_grep then
      hit.quilt_grep = nil
      by_name = by_name or {}
      if not by_name[hit.path or ''] then
        for _, b in ipairs(vim.api.nvim_list_bufs()) do
          by_name[vim.api.nvim_buf_get_name(b)] = b
        end
      end
      local src = hit.bufnr and vim.api.nvim_buf_is_valid(hit.bufnr) and hit.bufnr or by_name[hit.path or '']
      if src and vim.api.nvim_buf_is_loaded(src) then
        local n = vim.api.nvim_buf_line_count(src)
        local first = math.min(math.max(hit.row, 0), n - 1)
        local stop = math.min(math.max(hit.end_row or hit.row + 1, first + 1), n)
        matches = matches or {}
        matches[src] = matches[src] or {}
        for row = first, stop - 1 do
          matches[src][row] = true
        end
      end
    end
  end
  if matches and #ranges > 0 then pending_matches[#pending_matches + 1] = matches end
  for _, range in ipairs(ranges) do
    local first, stop = range.start, range.start + range.count
    local start, end_row = function_around(range.src, first, stop)
    if not start then
      start = math.max(first - context, 0)
      end_row = math.min(stop + context, vim.api.nvim_buf_line_count(range.src))
    end
    range.start, range.count = start, end_row - start
  end
  return ranges, created
end

-- Draw quilt's headers as divider lines. They stay in its namespace, where show_top() looks for them.
local decor = require 'quilt.decor'
local render = decor.render
local ns = vim.api.nvim_create_namespace 'quilt.decor.headers'
local grep_ns = vim.api.nvim_create_namespace 'quilt.decor.grep_matches'
decor.render = function(qbuf, spans)
  render(qbuf, spans)
  if not vim.api.nvim_buf_is_valid(qbuf) then return end
  vim.api.nvim_buf_clear_namespace(qbuf, ns, 0, -1)
  for _, span in ipairs(spans) do
    if span.count > 0 then
      local name = vim.api.nvim_buf_is_valid(span.src) and vim.api.nvim_buf_get_name(span.src) or ''
      local path = name == '' and '[No Name]' or vim.fn.fnamemodify(name, ':~:.')
      local lines = span.q_start > 0 and { { { '' } } } or {}
      lines[#lines + 1] = {
        { '---- ', 'QuiltHeader' },
        { path, 'QuiltHeaderPath' },
        { (':%d-%d '):format(span.src_start + 1, span.src_start + span.count), 'QuiltHeader' },
        { ('-'):rep(vim.o.columns), 'QuiltHeader' }, -- cut off at the window's edge
      }
      vim.api.nvim_buf_set_extmark(qbuf, ns, span.q_start, 0, {
        virt_lines = lines,
        virt_lines_above = true,
        virt_lines_leftcol = true,
      })
    end
  end
  -- Wash the lines that matched the grep. end_col stops at the last character, so the
  -- wash doesn't run off into the empty space past the text like 'cursorline' does.
  -- Priority below treesitter (125) keeps its foregrounds; only the background is ours.
  if not matches_by_qbuf[qbuf] and pending_matches[1] then
    matches_by_qbuf[qbuf] = table.remove(pending_matches, 1)
    vim.api.nvim_create_autocmd('BufWipeout', {
      buffer = qbuf,
      once = true,
      callback = function() matches_by_qbuf[qbuf] = nil end,
    })
  end
  vim.api.nvim_buf_clear_namespace(qbuf, grep_ns, 0, -1)
  local matched = matches_by_qbuf[qbuf]
  if matched then
    for _, span in ipairs(spans) do
      local rows = span.count > 0 and matched[span.src]
      if rows then
        local lines = vim.api.nvim_buf_get_lines(qbuf, span.q_start, span.q_start + span.count, false)
        for i, line in ipairs(lines) do
          if rows[span.src_start + i - 1] and #line > 0 then
            vim.api.nvim_buf_set_extmark(qbuf, grep_ns, span.q_start + i - 1, 0, {
              end_row = span.q_start + i - 1,
              end_col = #line,
              hl_group = 'QuiltGrepMatch',
              priority = 100,
            })
          end
        end
      end
    end
  end
end

-- Neovim leaves lines drawn above line 1 off-screen after `gg` and the like, which hides the first divider.
local function show_first_divider()
  if not vim.startswith(vim.api.nvim_buf_get_name(0), 'quilt://') or vim.fn.line 'w0' ~= 1 then return end
  -- With the cursor low in the window, there may be no room to push the text down a line.
  if vim.fn.winline() <= vim.api.nvim_win_get_height(0) / 2 then decor.show_top(0) end
end
local group = vim.api.nvim_create_augroup('custom_quilt_top', { clear = true })
vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, { group = group, pattern = 'quilt://*', callback = show_first_divider })
vim.api.nvim_create_autocmd('User', { group = group, pattern = 'NeoscrollPost', callback = show_first_divider })
