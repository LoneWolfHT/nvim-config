-- by LandarVargan (AI-written), MIT
--- Manual Overlook peek fallback: telescope word search with cached selections.
---
--- Provides three entry points used by the `<leader>o*` bindings in init.lua:
--- - `peek_cached`   reuse a previous selection for the current word, or search
--- - `peek_fresh`    always search (overwriting any cached selection)
--- - `definition_with_fallback`  the `<leader>od` handler: try LSP definition,
---   then fall back to `peek_cached` when there is nothing to open.

local M = {}

--- [cwd .. NUL .. word] = { filename, lnum, col }. Session-only, never persisted.
local cache = {}

local function cache_key(word)
  return vim.fn.getcwd() .. '\0' .. word
end

local function current_word()
  return vim.fn.expand '<cword>'
end

local function entry_item(entry)
  -- `entry.path` is telescope's absolute path (resolved against the picker's
  -- cwd). Falling back to `filename` keeps this working for other entry makers.
  return {
    filename = entry.path or vim.fn.fnamemodify(entry.filename, ':p'),
    lnum = tonumber(entry.lnum) or 1,
    col = tonumber(entry.col) or 1,
  }
end

--- Return a cached item, dropping it if its file is no longer readable.
local function cached_item(key)
  local item = cache[key]
  if not item then
    return nil
  end
  if vim.fn.filereadable(item.filename) ~= 1 then
    cache[key] = nil
    return nil
  end
  return item
end

local function peek(item)
  return require('overlook.api').peek {
    filename = item.filename,
    lnum = item.lnum,
    col = item.col,
    title = string.format('%s:%d', vim.fn.fnamemodify(item.filename, ':~:.'), item.lnum),
  }
end

--- Run a telescope word search and peek the manually selected entry.
local function search(word, key)
  local actions = require 'telescope.actions'
  local action_state = require 'telescope.actions.state'
  require('telescope.builtin').grep_string {
    search = word,
    attach_mappings = function(prompt_bufnr)
      actions.select_default:replace(function()
        local entry = action_state.get_selected_entry()
        actions.close(prompt_bufnr)
        if not entry or not entry.filename then
          return -- cancelled / empty selection: leave the cache untouched
        end
        local item = entry_item(entry)
        cache[key] = item
        peek(item)
      end)
      return true
    end,
  }
end

local function run(force, word, key)
  word = (word ~= nil and word ~= '') and word or current_word()
  if not word or word == '' then
    vim.notify('Overlook: no word under cursor', vim.log.levels.WARN)
    return
  end
  key = key or cache_key(word)

  if not force then
    local item = cached_item(key)
    if item then
      peek(item)
      return
    end
  end
  search(word, key)
end

--- `<leader>ow`: reuse the cached definition for this word, or search if none.
function M.peek_cached(word)
  run(false, word)
end

--- `<leader>oW`: force a fresh search and overwrite the cached selection.
function M.peek_fresh(word)
  run(true, word)
end

--- `<leader>od`: LSP definition peek, falling back to a cached word search.
---
--- Overlook's own `peek_definition` force-overrides `on_list`, so it cannot be
--- given a fallback. Own the request instead and hand successful results back
--- to `overlook.peek.location.open`, preserving `on_multiple` behavior.
function M.definition_with_fallback()
  local word = current_word()
  if not word or word == '' then
    -- Nothing to search for; keep the original behavior (LSP may still resolve
    -- the bare cursor position).
    require('overlook.api').peek_definition()
    return
  end

  -- Capture the word/key at request time: an async LSP reply may arrive after
  -- the cursor has moved, but the fallback should peek what was asked about.
  local key = cache_key(word)
  local done = false
  local fallback = function()
    if done then
      return
    end
    done = true
    run(false, word, key)
  end

  -- Filter by method rather than `server_capabilities.definitionProvider`, so
  -- clients that register definition dynamically are still treated as capable.
  local definition_clients = vim.lsp.get_clients { bufnr = 0, method = 'textDocument/definition' }
  if #definition_clients == 0 then
    fallback()
    return
  end

  local ok = pcall(vim.lsp.buf.definition, {
    on_list = function(result)
      local items = result and result.items or {}
      if #items == 0 then
        fallback()
        return
      end
      require('overlook.peek.location').open(items, {
        empty_message = 'Overlook: No definition found.',
        no_uri_message = 'Overlook: No URI found in LSP definition item.',
        prompt = 'Overlook: Select definition',
        kind = 'overlook.definition',
      })
    end,
  })
  if not ok then
    fallback()
  end
end

return M
