-- autopairs
-- https://github.com/windwp/nvim-autopairs

vim.pack.add { 'https://github.com/windwp/nvim-autopairs' }
-- lua/custom/autotag_backspace.lua owns <BS>.
require('nvim-autopairs').setup { map_bs = false }
