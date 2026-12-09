-- by LandarVargan (AI-written), MIT
-- Local submodule in pack/local/start; :IndentConvert wraps its API.
local ok, plugin = pcall(require, 'tabs-vs-spaces')
if not ok then
  vim.notify('tabs-vs-spaces.nvim missing: git submodule update --init', vim.log.levels.WARN)
  return
end

plugin.setup {
  indentation = 'auto',
  standartize_on_save = false,
  user_commands = true,
}
