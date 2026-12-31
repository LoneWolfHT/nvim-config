-- by LandarVargan (AI-written), MIT
-- render-markdown.nvim: draws tables, code blocks, headings and lists as such.
-- https://github.com/MeanderingProgrammer/render-markdown.nvim
-- Off for Markdown files (`:RenderMarkdown toggle` turns it on); t3courier uses it
-- for the messages in its overlay.
vim.pack.add { 'https://github.com/MeanderingProgrammer/render-markdown.nvim' }

require('render-markdown').setup { enabled = false }
