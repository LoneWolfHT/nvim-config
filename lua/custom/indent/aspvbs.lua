-- VBScript/ASP indent fallback.
local common = require 'custom.indent.common'

local openers = {
  'if%s+.+%sthen$',
  'elseif%s+.+%sthen$',
  '^else$',
  '^for%s+',
  '^foreach%s+',
  '^while%s+',
  '^do$',
  '^select%s+case',
  '^case%s+',
  '^function%s+',
  '^sub%s+',
  '^class%s+',
  '^with%s+',
  '^begin$',
  '^loop$',
  '^<%a[^>]*>$',
}

local closers = {
  '^}',
  '^end%s*$',
  '^end%s+if',
  '^end%s+sub',
  '^end%s+function',
  '^end%s+class',
  '^end%s+with',
  '^end%s+select',
  '^next%s*$',
  '^loop%s*$',
  '^wend%s*$',
  '^else$',
  '^elseif%s+',
  '^</',
}

return { fallback = function(lnum) return common.fallback(lnum, openers, closers) end }
