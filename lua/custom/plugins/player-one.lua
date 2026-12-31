-- by LandarVargan (AI-written), MIT
-- player-one.nvim is our fork, installed as a native package in pack/local/start.
-- Without `--recurse-submodules` that directory is empty; skip with a warning
-- instead of breaking startup (see README).
-- Not in tests: they would play sounds. The empty module is for the plugin's own
-- plugin/player-one.lua, which Neovim runs later and which requires the real one.
if (vim.env.NVIM_TEST or '') ~= '' then
  package.preload['player-one'] = function() return {} end
  return
end
local ok, player_one = pcall(require, 'player-one')
if not ok then
  vim.notify('player-one.nvim missing: clone with --recurse-submodules (see README)', vim.log.levels.WARN)
  return
end
-- The `click` theme lives in the config (lua/player-one/themes/click.lua);
-- register its name since upstream's Config.themes does not list it.
do
  local Config = require 'player-one.config'
  if not vim.tbl_contains(Config.themes, 'click') then table.insert(Config.themes, 'click') end
end
player_one.setup {
  is_enabled = true,
  min_interval = 0.05,
  theme = 'click',
  master_volume = 0.1,
  theme_config = {
    -- The leave jingle plays with 'play_and_wait', so it also stalls exit until
    -- it finishes. Disable it only; other events (writes, mode changes) stay on.
    click = { VimLeavePre = false },
  },
  debug = false,
}
