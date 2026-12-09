#!/bin/sh
# Fast gates + headless Lua specs, including insert-mode key paths.
set -eu
export NVIM_TEST=1
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
NVIM=${NVIM:-nvim}

run_nvim() {
  label=$1
  shift
  err="$ROOT/tests/.stderr.$$"
  if ! timeout 90 "$NVIM" "$@" 2>"$err"; then
    printf '%s FAILED\n' "$label"
    cat "$err"
    rm -f "$err"
    exit 1
  fi
  if grep -qE 'E[0-9]{3}|Error detected while processing' "$err"; then
    printf '%s STDERR\n' "$label"
    cat "$err"
    rm -f "$err"
    exit 1
  fi
  rm -f "$err"
}

run_nvim startup --headless -u "$ROOT/init.lua" -c 'qa!'
for file in init.lua lua/custom/indent/init.lua lua/custom/indent/common.lua \
  lua/custom/indent/aspvbs.lua lua/custom/indent/eta.lua \
  lua/custom/autotag_backspace.lua lua/custom/whitesmiths_indent.lua \
  lua/custom/indent_status.lua; do
  run_nvim "syntax:$file" --headless -u NONE -c "lua assert(loadfile('$ROOT/$file'))" -c 'qa!'
done
for spec in "$ROOT"/tests/specs/*_spec.lua; do
  run_nvim "$(basename "$spec")" --headless -u "$ROOT/init.lua" --cmd 'set et sw=4 ts=4' -S "$spec"
done
printf 'tests OK\n'
