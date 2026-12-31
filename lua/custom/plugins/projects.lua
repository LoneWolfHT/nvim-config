-- by LandarVargan (AI-written), MIT
-- telescope-project.nvim: pick a project, get a tab for it.
-- https://github.com/nvim-telescope/telescope-project.nvim
vim.pack.add { 'https://github.com/nvim-telescope/telescope-project.nvim' }

-- telescope.setup() already ran in init.lua and a second call would reset its
-- options, so hand this extension its config the way setup() stores it.
require('telescope._extensions')._config.project = {
  on_project_selected = function(prompt_bufnr)
    local project = require('telescope.actions.state').get_selected_entry()
    require('telescope.actions').close(prompt_bufnr)
    if not project then return end
    -- The plugin's own actions do this; it is what sorts the list by recency.
    require('telescope._extensions.project.utils').update_last_accessed_project_time(project.path)
    require('t3courier.project_context').jump { root = project.path, name = project.title }
  end,
}
require('telescope').load_extension 'project'

vim.keymap.set('n', '<leader>sp', function()
  require('telescope').extensions.project.project { display_type = 'full' }
end, { desc = '[S]earch [P]rojects' })
