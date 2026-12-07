; Derived from nvim-treesitter stock query; changes by LandarVargan (AI-written), MIT
; Eta templates embed JavaScript (unlike Ruby-based ERB, which the stock
; nvim-treesitter query injects ruby for). This file shadows
; `nvim-treesitter`'s embedded_template/injections.scm (config directories come
; first in 'runtimepath', and without `; extends` the earlier file wins).
; HTML attributes, tags and text in eta are also handled via the html
; injection below.

((content) @injection.content
  (#set! injection.language "html")
  (#set! injection.combined))

((code) @injection.content
  (#set! injection.language "javascript")
  (#set! injection.combined))
