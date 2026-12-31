-- by LandarVargan (AI-written), MIT
-- t3courier.nvim is a local git submodule at pack/local/start/t3courier.nvim.
-- setup() installs the commands and <leader>c keymaps even before credentials
-- exist; they work as soon as the plugin is paired (see :T3CourierPair).
-- The token is read from stdpath('data')/t3courier/credentials.json, never .env.
local ok, courier = pcall(require, 't3courier')
if not ok then
  -- Only worth telling when T3 Code started Neovim.
  if (vim.env.T3CODE_THREAD_ID or '') ~= '' then
    vim.notify('t3courier.nvim missing: clone with --recurse-submodules (see README)', vim.log.levels.WARN)
  end
  return
end
courier.setup {
  -- The window keys of Section 2, so they move between the overlay's panes too.
  pane_keys = { left = '<C-h>', down = '<C-j>', up = '<C-k>', right = '<C-l>' },
}
