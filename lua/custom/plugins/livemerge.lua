-- by LandarVargan (AI-written), MIT
-- livemerge.nvim is our own plugin, at pack/local/start: files that change on disk are
-- read again and merged with unsaved changes.
require('livemerge').setup { use_disk_key = '<leader>cu' }
