#!/bin/sh
# Fast gates + headless Lua specs, including insert-mode key paths.
set -eu
export NVIM_TEST=1
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
NVIM=${NVIM:-nvim}
MEM_LIMIT_KB=${T3_TEST_MEM_LIMIT_KB:-4194304}
MAX_RSS_KB=${T3_TEST_MAX_RSS_KB:-1500000}
PIDFILE="$ROOT/tests/.pids.$$"
trap 'rm -f "$PIDFILE"' EXIT
ps -eo pid=,args= | awk -v root="$ROOT" 'index($0, root "/init.lua") {print $1}' > "$PIDFILE"

# Catch runaway/leaked test processes. Compare against the PIDs present when
# the runner started, so unrelated user Neovim instances are ignored.
check_leaks() {
  report=$(ps -eo pid=,rss=,args= | awk -v base="$PIDFILE" -v root="$ROOT" -v max="$MAX_RSS_KB" '
    FILENAME == ARGV[1] { baseline[$1] = 1; next }
    index($0, root "/init.lua") && !baseline[$1] {
      n++
      if ($2 + 0 > max) big++
    }
    END { print n + 0, big + 0 }' "$PIDFILE" -)
  set -- $report
  if [ "$1" -gt 0 ] || [ "$2" -gt 0 ]; then
    printf 'MEMORY GUARD: leftover test processes=%s over-rss=%s\n' "$1" "$2"
    ps -eo pid,rss,args | awk -v base="$PIDFILE" -v root="$ROOT" '
      FILENAME == ARGV[1] { baseline[$1] = 1; next }
      index($0, root "/init.lua") && !baseline[$1]' "$PIDFILE" - | head -20
    return 1
  fi
}

run_nvim() {
  label=$1
  shift
  err="$ROOT/tests/.stderr.$$"
  if ! ( ulimit -v "$MEM_LIMIT_KB" 2>/dev/null || true; timeout 90 "$NVIM" "$@" ) 2>"$err"; then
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
check_leaks
printf 'tests OK\n'
