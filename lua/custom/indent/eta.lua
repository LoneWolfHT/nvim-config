-- Eta template indent fallback (HTML tags plus embedded JS blocks).
local common = require 'custom.indent.common'

local openers = {
  'if%s+.+%sthen$',
  '^for%s+',
  '^while%s+',
  '^function%s+',
  '^foreach%s+',
  '^<%a[^>]*>$',
}

local closers = {
  '^}',
  '^end%s*$',
  '^else$',
  '^</',
}

return { fallback = function(lnum) return common.fallback(lnum, openers, closers) end }
