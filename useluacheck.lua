-- by LandarVargan (AI-written), MIT
-- useluacheck.lua
-- Usage:
--   :LoadLuacheck (see init.lua) toggles auto-loading of .luacheckrc for the
--   workspace containing the current buffer. The choice is persisted per
--   workspace, so the command only needs running once; setup() restores it on
--   the next startup.
--   Section 6 dofiles this file and calls setup() at startup; the command calls
--   toggle().

local M = {}

-- Map luacheck std -> lua_ls runtime.version
local std_map = {
  luajit = 'LuaJIT',
  lua51 = 'Lua 5.1',
  lua52 = 'Lua 5.2',
  lua53 = 'Lua 5.3',
  lua54 = 'Lua 5.4',
  max = 'LuaJIT',
}

-- Per-session state, keyed by project root so projects never share overrides.
local state = _G.__useluacheck_state or { projects = {}, enabled = {} }
_G.__useluacheck_state = state
state.projects = state.projects or {}
state.enabled = state.enabled or {}

-- Persisted set of roots where auto-loading is enabled.
local state_file = vim.fs.joinpath(vim.fn.stdpath 'state', 'luacheck.json')

local function is_under(path, base) return path == base or path:sub(1, #base + 1) == base .. '/' end

-- Return the `.luarc.json(c)` path that lua_ls uses in preference to this loader.
local function workspace_luarc(dir)
  for _, name in ipairs { '.luarc.json', '.luarc.jsonc' } do
    local path = dir .. '/' .. name
    if vim.uv.fs_stat(path) then return path end
  end
end

-- Most specific cached project containing `path`.
local function project_for(path)
  if not path then return nil end
  local best_root, best
  for root, entry in pairs(state.projects) do
    if is_under(path, root) and (not best_root or #root > #best_root) then
      best_root, best = root, entry
    end
  end
  return best
end

-- Most specific enabled root containing `path`.
local function enabled_root_for(path)
  if not path then return nil end
  local best
  for root in pairs(state.enabled) do
    if is_under(path, root) and (not best or #root > #best) then best = root end
  end
  return best
end

-- Read persisted roots. A missing file simply means nothing is enabled yet.
local function read_enabled()
  local file = io.open(state_file, 'r')
  if not file then return {} end
  local content = file:read '*a'
  file:close()

  local ok, data = pcall(vim.json.decode, content)
  if not ok or type(data) ~= 'table' then
    vim.notify('LoadLuacheck: ignoring invalid ' .. state_file, vim.log.levels.WARN)
    return {}
  end

  local roots = {}
  if type(data.roots) == 'table' then
    for _, root in ipairs(data.roots) do
      if type(root) == 'string' and root ~= '' then roots[root] = true end
    end
  end
  return roots
end

local function persist_enabled()
  local roots = vim.tbl_keys(state.enabled)
  table.sort(roots)
  vim.fn.mkdir(vim.fn.fnamemodify(state_file, ':h'), 'p')
  local file, err = io.open(state_file, 'w')
  if not file then
    vim.notify('LoadLuacheck: failed to write ' .. state_file .. ': ' .. tostring(err), vim.log.levels.WARN)
    return
  end
  file:write(vim.json.encode { roots = roots })
  file:close()
end

-- `.luacheckrc` uses assignments, not a return value, so execute it in its own
-- environment and read the assignments back. (nvim's LuaJIT provides setfenv.)
local function load_rc(path)
  local env = setmetatable({}, { __index = _G })
  local chunk = assert(loadfile(path))
  setfenv(chunk, env)
  local ret = chunk()
  return type(ret) == 'table' and ret or env
end

-- Render a luacheck `fields` entry as a Lua assignment path. Field names are
-- normally identifiers, but fall back to bracket syntax for odd names.
local function field_path(base, field)
  local lhs = base:match '^[%a_][%w_]*$' and base or ('_G[' .. string.format('%q', base) .. ']')
  if field:match '^[%a_][%w_]*$' then return lhs .. '.' .. field end
  return lhs .. '[' .. string.format('%q', field) .. ']'
end

-- luacheck's `fields` extend a table; lua_ls learns about them from a generated
-- `---@meta` library. Keep one file per project in the cache directory.
local function write_meta(root, fields)
  if #fields == 0 then return nil end

  local dir = vim.fs.joinpath(vim.fn.stdpath 'cache', 'luacheck', vim.fn.sha256(root):sub(1, 16))
  vim.fn.mkdir(dir, 'p')

  local path = vim.fs.joinpath(dir, 'meta.lua')
  local file, err = io.open(path, 'w')
  if not file then
    vim.notify('LoadLuacheck: failed to write ' .. path .. ': ' .. tostring(err), vim.log.levels.WARN)
    return nil
  end

  file:write '---@meta\n'
  for _, field in ipairs(fields) do
    file:write('---@type any\n' .. field .. ' = nil\n')
  end
  file:close()

  return dir
end

-- Read `.luacheckrc` for `root` into the overrides lua_ls needs.
local function load_entry(root)
  local rc_path = root .. '/.luacheckrc'
  if not vim.uv.fs_stat(rc_path) then return nil, 'no .luacheckrc at ' .. root end

  local ok, rc = pcall(load_rc, rc_path)
  if not ok then return nil, 'failed to load ' .. rc_path .. ': ' .. tostring(rc) end

  -- std -> lua_ls runtime.version (missing/unknown std leaves lua_ls untouched)
  local version = nil
  if type(rc.std) == 'string' and std_map[rc.std] then
    version = std_map[rc.std]
  elseif type(rc.std) == 'table' then
    for _, s in ipairs(rc.std) do
      if std_map[s] then
        version = std_map[s]
        break
      end
    end
  end

  -- globals/read_globals: array form { 'foo' } and map form
  -- { foo = { fields = { 'bar' } } }. The map form's `fields` extend the
  -- table, so they become entries in the generated lua_ls meta library.
  local globals, seen, seen_fields, fields = {}, {}, {}, {}
  local function add_globals(list)
    if type(list) ~= 'table' then return end
    for key, value in pairs(list) do
      local name = type(key) == 'number' and value or key
      if type(name) == 'string' and not seen[name] then
        seen[name] = true
        globals[#globals + 1] = name
      end

      if type(name) == 'string' and type(value) == 'table' and type(value.fields) == 'table' then
        for _, field in ipairs(value.fields) do
          if type(field) == 'string' then
            local path = field_path(name, field)
            if not seen_fields[path] then
              seen_fields[path] = true
              fields[#fields + 1] = path
            end
          end
        end
      end
    end
  end
  add_globals(rc.globals)
  add_globals(rc.read_globals)

  return {
    version = version,
    globals = globals,
    fields = fields,
    library = write_meta(root, fields),
  }
end

local function apply_entry(client, entry)
  client.config.settings = client.config.settings or {}
  local lua = client.config.settings.Lua or {}

  if entry.version then lua.runtime = vim.tbl_deep_extend('force', lua.runtime or {}, { version = entry.version }) end

  if #entry.globals > 0 then
    lua.diagnostics = lua.diagnostics or {}
    local merged = lua.diagnostics.globals or {}
    for _, name in ipairs(entry.globals) do
      if not vim.tbl_contains(merged, name) then table.insert(merged, name) end
    end
    lua.diagnostics.globals = merged
  end

  -- `fields` are supplied through a generated `---@meta` library.
  if entry.library then
    lua.workspace = lua.workspace or {}
    local library = lua.workspace.library or {}
    if not vim.tbl_contains(library, entry.library) then table.insert(library, entry.library) end
    lua.workspace.library = library
  end

  client.config.settings.Lua = lua
end

-- Install the wrapper once. It reads state at call time, so new sessions pick
-- up persisted roots and re-runs only replace the entry for their own root.
local function install_on_init()
  local existing = vim.lsp.config['lua_ls'] or {}

  if not state.on_init then
    state.on_init = function(client)
      if state.base_on_init then state.base_on_init(client) end

      local root = client.root_dir
      if not root and client.workspace_folders and client.workspace_folders[1] then root = client.workspace_folders[1].name end
      if not root then return end
      if workspace_luarc(root) then return end -- .luarc.json(c) wins

      local entry = project_for(root)
      if not entry then
        -- A fresh session has no cached entries: load the rc for the nearest
        -- enabled workspace containing this client's root.
        local enabled_root = enabled_root_for(root)
        if enabled_root then
          local loaded, err = load_entry(enabled_root)
          if loaded then
            state.projects[enabled_root] = loaded
            entry = loaded
          elseif err then
            vim.notify('LoadLuacheck: ' .. err, vim.log.levels.WARN)
          end
        end
      end
      if not entry then return end

      apply_entry(client, entry)
    end
  end

  if existing.on_init == state.on_init then return end

  state.base_on_init = existing.on_init
  vim.lsp.config('lua_ls', vim.tbl_deep_extend('force', existing, { on_init = state.on_init }))
end

-- Resolve the project from the current buffer, not from cwd.
local function current_root()
  local root = vim.fs.root(0, { '.luacheckrc', '.git' })

  -- If the markers are gone (e.g. .luacheckrc was deleted), fall back to a
  -- known project containing this buffer so its overrides can clear.
  if not root then
    local name = vim.api.nvim_buf_get_name(0)
    local dir = name ~= '' and vim.fs.dirname(name) or vim.uv.cwd()
    for _, roots in ipairs { state.projects, state.enabled } do
      for cached_root in pairs(roots) do
        if is_under(dir, cached_root) and (not root or #cached_root > #root) then root = cached_root end
      end
    end
  end
  return root
end

local function restart_clients(root)
  -- Restart only the lua_ls clients this project owns. Include clients that are
  -- still initializing (e.g. started just before this command ran) so they are
  -- not left on an older config.
  local restarted = false
  for _, client in ipairs(vim.lsp.get_clients { name = 'lua_ls', _uninitialized = true }) do
    if client.root_dir and is_under(client.root_dir, root) then
      client:stop()
      restarted = true
    end
  end
  if restarted then
    vim.lsp.enable 'lua_ls'
    -- `vim.lsp.enable()` only re-triggers FileType autocmds after VimEnter. Force
    -- it when the command runs from a startup script, otherwise the stopped
    -- client is never replaced.
    if vim.v.vim_did_enter == 0 then pcall(vim.cmd.doautoall, 'nvim.lsp.enable FileType') end
  end
end

-- Called at startup: restore enabled workspaces and install the on_init hook.
function M.setup()
  state.enabled = read_enabled()
  install_on_init()
end

-- Called by :LoadLuacheck: flip auto-loading for the current workspace.
function M.toggle()
  M.setup()

  local root = current_root()
  if not root then
    vim.notify('LoadLuacheck: no .luacheckrc or .git found', vim.log.levels.WARN)
    return
  end

  local rc_path = root .. '/.luacheckrc'
  local has_rc = vim.uv.fs_stat(rc_path) ~= nil

  if state.enabled[root] then
    state.enabled[root] = nil
    state.projects[root] = nil
    persist_enabled()
    vim.notify('LoadLuacheck: auto-load disabled for ' .. root .. ' (overrides cleared)', vim.log.levels.INFO)
    restart_clients(root)
    return
  end

  if not has_rc then
    state.projects[root] = nil
    vim.notify('LoadLuacheck: no .luacheckrc at ' .. root .. ' (nothing enabled)', vim.log.levels.WARN)
    return
  end

  local entry, err = load_entry(root)
  if not entry then
    vim.notify('LoadLuacheck: ' .. err, vim.log.levels.ERROR)
    return
  end

  state.projects[root] = entry
  state.enabled[root] = true
  persist_enabled()

  local luarc = workspace_luarc(root)
  if luarc then
    vim.notify(string.format('LoadLuacheck: auto-load enabled for %s, but %s wins; no settings applied', root, luarc), vim.log.levels.WARN)
    return
  end

  vim.notify(
    string.format(
      'LoadLuacheck: auto-load enabled for %s (%s, %d globals, %d fields)',
      root,
      entry.version or 'version unchanged',
      #entry.globals,
      #entry.fields
    ),
    vim.log.levels.INFO
  )
  restart_clients(root)
end

return M
