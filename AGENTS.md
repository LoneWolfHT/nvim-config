# AGENTS.md

> **AI-written.**

Personal Neovim config (kickstart.nvim fork). Requires Neovim >= 0.12 (`vim.pack`, `vim.lsp.config`). `README.md` and `doc/` are stock kickstart docs; the live config is `init.lua` + `lua/`.

- Responses should be concise and easy to understand: get to the point quickly, no filler.
- The user interacts exclusively via T3 Code: ignore all user-facing OpenCode tooling (e.g. its browser) in favor of T3 Code tooling.

## Structure

- `init.lua` holds almost all config in numbered `do ... end` sections (options, keymaps, plugins, LSP, formatting, treesitter). Put changes in the matching section.
- `lua/kickstart/plugins/*.lua` are opt-in kickstart examples, loaded only when required in Section 10. Currently only `autopairs` is enabled; `debug` and `indent_line` are commented out. File exploring is via mini.files (see `lua/custom/plugins/minifiles.lua`).
- `lua/custom/plugins/*.lua` is the place for personal plugins. `lua/custom/plugins/init.lua` requires them in unspecified order, so keep plugins that must be set up in a specific order in the same file.
- `lua/custom/indent/` holds one fallback file per language (`aspvbs.lua`, `eta.lua`), a shared `common.lua`, and an `init.lua` dispatcher/setup. Indent conversion is exposed as `:IndentConvert` / `:IndentToggle`, not statusline clicks.
- `pack/local/start/livemerge.nvim` is our own plugin, tracked in this repo: it merges files that change on disk with unsaved changes. Run its specs with `sh pack/local/start/livemerge.nvim/tests/run.sh`.
- `pack/local/start/luanti-tools.nvim` is our own plugin (a submodule, a repo of its own) for Luanti projects, set up in `lua/custom/plugins/luanti.lua`. Run its specs with `sh pack/local/start/luanti-tools.nvim/tests/run.sh`. Check Flint's issues (`luanti-org/flint`) before adding features there: Flint may get them itself.
- `useluacheck.lua` is dofiled at startup by Section 6, which calls its `setup()`; the `:LoadLuacheck` command calls its `toggle()`. Running the command once from a buffer inside a workspace (the root comes from the buffer, not cwd) enables auto-loading of that workspace's `.luacheckrc`; running it again disables it. The enabled roots are persisted in `~/.local/state/nvim/luacheck.json`, so later sessions apply them automatically without running the command. Per-session overrides and the wrapper `on_init` live in `_G.__useluacheck_state`. Check the applied settings with `:lua =vim.lsp.get_clients({ name = 'lua_ls' })[1].settings.Lua`.

## Toolchain and gotchas

- Plugin manager is built-in `vim.pack`, not lazy.nvim: call `vim.pack.add { gh 'owner/repo' }` next to the plugin's `setup()`. The `gh()` helper is local to `init.lua`; files under `lua/` must use full GitHub URLs. Plugins live in `~/.local/share/nvim/site/pack/core/opt`.
- Just because a plugin's files are present in `~/.local/share/nvim/site/pack/core/opt` doesn't mean it is set up or enabled — only plugins added via `vim.pack.add` and required in the config are actually loaded. Files can also remain in that directory after the plugin was removed via `vim.pack`.
- Adding an LSP server means adding an entry to the `servers` table in Section 6. `mason-tool-installer` installs it and the loop calls `vim.lsp.config` + `vim.lsp.enable`. Do not introduce `require('lspconfig')` setup.
- `lua_ls`'s `on_init` force-sets `runtime.version = 'LuaJIT'` and disables its formatter. A project `.luarc.json` short-circuits those defaults; `:LoadLuacheck` applies `.luacheckrc` after `on_init` and skips projects that have `.luarc.json`.
- Formatting: lua_ls formatting is off and no filetype auto-formats on save. Lua is formatted by the `stylua` LSP server (it is listed in `servers`); `<leader>f` runs conform with `lsp_format = 'fallback'`. Exception: Lua in Luanti projects is formatted by Flint (Section 7), when it is installed.
- Linting: none — nvim-lint was removed. It had only ever run `jsonlint` on JSON buffers (when installed); nothing else was registered. Lua diagnostics come from `lua_ls`; `.luacheckrc` handling for the language server lives in `useluacheck.lua`.
- Section 9 auto-installs available treesitter parsers per filetype; the `parsers` list there is the pre-installed base set.
- `nvim-pack-lock.json` is intentionally gitignored in this fork (see `.gitignore`) even though it exists locally.
- Only terminals implementing the Kitty keyboard protocol are supported (Kitty, Windows Terminal). Do not add legacy/fallback key sequences for terminals that cannot distinguish modifier combinations (e.g. Ctrl+Shift+P from Ctrl+P); Neovim canonicalizes protocol sequences to `<S-Tab>`, `<C-S-p>`, etc. before mapping lookup.
- Whitesmiths indentation covers C compound_statement braces and JS-family standalone blocks. C++ classes/namespaces/lambdas are not styled.
- `<C-s>` (i/n/v) trims trailing whitespace via `mini.trailspace.trim()` and then `:update`s; trimming is skipped for unnamed/special/readonly/unmodifiable buffers, and the write is `pcall`-guarded. Keep trim-before-write order so the write persists the trimmed content. Note `:update` is a no-op when unmodified and save hooks (`BufWritePre`/`BufWritePost`, conform) also run on `<C-s>` saves.

## Verifying changes

There is no CI gate. Local specs live in `tests/`; run `sh tests/run.sh` (startup/syntax gates + headless specs, no external dependencies). Also useful:

- Set `NVIM_TEST=1` whenever you start this config for a test or a script: it keeps player-one.nvim from loading, which would play sounds.
- Full startup: `NVIM_TEST=1 nvim --headless -u "$HOME/.config/nvim/init.lua" -c 'qa!'` (check exit code and stderr).
- Syntax only: `nvim --headless -u NONE -c 'lua assert(loadfile("init.lua"))' -c 'qa!'`.
- `:checkhealth kickstart` checks Neovim >= 0.12 and required executables (`git`, `make`, `unzip`, `rg`).
- Headless `-c` commands run before `VimEnter`, so `vim.lsp.enable()` does not re-trigger `FileType` and LSP-dependent behavior can silently no-op. Verify LSP changes interactively, or force `vim.cmd.doautoall('nvim.lsp.enable FileType')` in the test.
- `stylua` and `lua-language-server` are installed by mason under `~/.local/share/nvim/mason/bin` and are not on `PATH`.
- The repo is not stylua-clean: `stylua --check` fails on `init.lua`, `lua/custom/plugins/init.lua`, and `lua/custom/missing_tools.lua`. Match surrounding style; do not reformat untouched files. The stylua CI workflow only runs on the upstream kickstart repo, not this fork.

## Lessons learned

- Reproduce before fixing: build a minimal, repeatable repro first. If it passes, the bug isn't where you think it is — don't land a workaround on a passing test. Verify in an environment as close to interactive use as possible, not just headless/unit tests.
- Fix the root cause, not the symptom: debug why the event/flow failed instead of adding a parallel side-channel (extra write, extra hook). Enforce invariants at the correct layer.
- Don't bypass existing guards: before adding a side-effect (save, delete, send, mutate), inventory the guards on the existing path (buftype/name, modifiable/readonly, mtime/staleness, no-op-on-unmodified) and mirror them. `:update` is not `:w` — `:update` is a no-op when unmodified; `:w` errors/prompts on unnamed, special, readonly, or externally-changed buffers.
- Keep behavior consistent across paths/modes: if you change one trigger (key sequence, event, route, mode), check sibling triggers for the same inconsistency, and prefer one shared implementation.
- Minimize behavior change: distinguish bug fixes from intentional behavior changes and flag the latter explicitly; prefer the smallest diff that restores intended behavior.
- Verify, don't just write: a comment describing intent is not verification. Run the checks above, re-run the original repro, and confirm the failure is gone — not just that the new code path works.
- Self-review: is the change redundant with existing logic? Are edge cases (empty, null, already-modified, externally-changed, readonly, unnamed, concurrent) guarded? Is error handling preserved? Is it consistent with surrounding patterns?
