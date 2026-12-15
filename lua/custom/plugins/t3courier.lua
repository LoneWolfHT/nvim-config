-- t3courier.nvim is a local git submodule at pack/local/start/t3courier.nvim.
-- This config enables it only when T3 MCP credentials are present.
-- Credentials come from ~/.config/nvim/.env (gitignored) or exported T3_* vars.
local MCP = require('t3courier.mcp')
MCP.load_env()
if not MCP.configured() then return end

require('t3courier').setup()
