#!/bin/sh
# Runs the spec in a Neovim of its own, with its own directories.
set -eu
LIVEMERGE_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export LIVEMERGE_ROOT XDG_STATE_HOME="$work/state" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data"
timeout 90 "${NVIM:-nvim}" --headless -u NONE --cmd "set rtp^=$LIVEMERGE_ROOT" \
  -c "lua local ok, err = pcall(dofile, '$LIVEMERGE_ROOT/tests/spec.lua'); if not ok then io.stderr:write('SPEC ERROR: ' .. tostring(err) .. '\n'); vim.cmd 'cq' end" \
  -c 'qa!'
printf '\ntests OK\n'
