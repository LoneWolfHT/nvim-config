-- t3courier.nvim is a local git submodule at pack/local/start/t3courier.nvim.
-- setup() installs the pairing commands even before credentials exist; the
-- send keymaps activate as soon as the plugin is paired (see :T3CourierPair).
-- The token is read from stdpath('data')/t3courier/credentials.json, never .env.
require('t3courier').setup()
