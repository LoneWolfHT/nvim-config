-- t3courier.nvim is a local git submodule at pack/local/start/t3courier.nvim.
-- This config owns enable/disable: flip `enabled` to false to stop loading it.
-- Credentials come from ~/.config/nvim/.env (gitignored) or exported T3_* vars.
local enabled = true
if not enabled then return end

require('t3courier').setup()
