# livemerge.nvim

> **AI-written**, like the code it describes.

Files that change on disk while you have them open, such as when a coding agent edits them, are read again right away. What you have not saved is merged with the changes instead of Neovim asking which version to keep.

- **Nothing unsaved:** the changed lines light up for a few seconds, your cursor stays on its line of text, and `u` brings the old text back.
- **Unsaved changes:** those on disk are merged into them, in one undo step. While you type or select this waits until you are back in normal mode. Saving merges first, so it never overwrites changes Neovim had not noticed yet.
- **The same lines changed on both sides:** yours stay, with the version on disk shown below them. `use_disk()` takes that one, saving keeps yours.
- **Deleted files:** you are told, and the text stays open.

Files over 10,000 lines with unsaved changes get Neovim's own question instead. Neovim without a UI is left alone.

## Setup

Needs a Neovim with `vim.text.diff` (tested with 0.13), and no other plugins.

```lua
require('livemerge').setup {
  use_disk_key = '<leader>cu', -- at a conflict: use the lines on disk; no key by default
  fade_ms = 4000,              -- how long changed lines stay lit
}
```

Without `use_disk_key`, map `require('livemerge').use_disk` yourself.

Highlight groups: `LiveMergeChanged`, `LiveMergeConflict`, `LiveMergeConflictText`, `LiveMergeConflictHint`, `LiveMergeKey`.

## Tests

`sh tests/run.sh`
