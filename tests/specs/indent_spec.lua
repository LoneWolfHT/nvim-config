-- Indentexpr and `=` round-trip checks; pin indent options.
local function setup(ft, lines)
  vim.cmd 'enew!'
  vim.bo.filetype = ft
  vim.bo.expandtab = true
  vim.bo.shiftwidth = 4
  vim.bo.tabstop = 4
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.cmd 'doautoall FileType'
end

local function indents(ft, lines, done)
  setup(ft, lines)
  vim.defer_fn(function()
    local ok, err = pcall(function()
      local got = {}
      for i = 1, #lines do
        vim.v.lnum = i
        local good, value = pcall(function() return vim.fn.eval(vim.bo.indentexpr) end)
        assert(good, ft .. ' line ' .. i .. ': ' .. tostring(value))
        assert(value >= 0, ft .. ' line ' .. i .. ': negative indent')
        got[i] = value
      end
      done(got)
    end)
    if not ok then
      print('FAIL: ' .. tostring(err))
      vim.cmd 'cq'
    end
  end, 600)
end

local function reindent(name, ft, input, expected, done)
  setup(ft, input)
  vim.defer_fn(function()
    local ok, err = pcall(function()
      vim.cmd 'normal! gg=G'
      local got = vim.api.nvim_buf_get_lines(0, 0, -1, false)
      assert(vim.deep_equal(expected, got), name .. ': ' .. vim.inspect(got))
      vim.cmd 'normal! gg=G'
      assert(vim.deep_equal(expected, vim.api.nvim_buf_get_lines(0, 0, -1, false)), name .. ' not idempotent')
      done()
    end)
    if not ok then
      print('FAIL: ' .. tostring(err))
      vim.cmd 'cq'
    end
  end, 600)
end

local cases = {
  function(done)
    indents('javascript', { 'const o = {', '    a: 1,', '};', 'const a = [', '    1,', '];' }, function(got)
      assert(vim.deep_equal({ 0, 4, 0, 0, 4, 0 }, got), 'object/array: ' .. vim.inspect(got))
      done()
    end)
  end,
  function(done)
    indents('javascript', { 'class A {', '    m() {', '        x();', '    }', '}' }, function(got)
      assert(vim.deep_equal({ 0, 4, 8, 4, 0 }, got), 'class: ' .. vim.inspect(got))
      done()
    end)
  end,
  function(done)
    indents('javascript', { 'switch (x) {', '    case 1:', '        break;', '}' }, function(got)
      assert(vim.deep_equal({ 0, 4, 8, 0 }, got), 'switch: ' .. vim.inspect(got))
      done()
    end)
  end,
  function(done)
    indents('typescript', { 'function f(): void {', '    return;', '}' }, function(got)
      assert(vim.deep_equal({ 0, 4, 0 }, got), 'typescript: ' .. vim.inspect(got))
      done()
    end)
  end,
  function(done)
    indents('typescriptreact', { 'function f() {', '    return 1;', '}' }, function(got)
      assert(vim.deep_equal({ 0, 4, 0 }, got), 'tsx: ' .. vim.inspect(got))
      done()
    end)
  end,
  function(done)
    indents('c', { 'void f()', '{', 'if (x)', '{', 'g();', '}', '}' }, function(got)
      assert(vim.deep_equal({ 0, 4, 4, 8, 8, 8, 4 }, got), 'C: ' .. vim.inspect(got))
      done()
    end)
  end,
  function(done)
    reindent('js standalone', 'javascript', { 'function f()', '{', 'const o = {', 'a: 1,', '};', 'switch (x)', '{', 'case 1:', 'break;', '}', '}' }, {
      'function f()',
      '    {',
      '    const o = {',
      '        a: 1,',
      '    };',
      '    switch (x)',
      '        {',
      '        case 1:',
      '            break;',
      '        }',
      '    }',
    }, done)
  end,
  function(done)
    reindent('html script', 'html', { '<html>', '<head>', '<script>', 'function f() {', 'return 1;', '}', '</script>', '</head>', '</html>' }, {
      '<html>',
      '    <head>',
      '        <script>',
      '            function f() {',
      '                return 1;',
      '            }',
      '        </script>',
      '    </head>',
      '</html>',
    }, done)
  end,
}

local function run()
  local ok, err = pcall(function()
    local case = table.remove(cases, 1)
    if not case then
      local asp = require 'custom.indent.aspvbs'
      local eta = require 'custom.indent.eta'
      setup('text', { 'if x then', '', 'next' })
      assert(asp.fallback(2) == 4, 'fallback after opener')
      setup('text', { 'If x Then', '    body', 'End If' })
      assert(asp.fallback(2) == 4, 'body after opener')
      assert(asp.fallback(3) == 0, 'closer dedent')
      setup('text', { 'If x Then', '    body', 'Else', '    other', 'End If' })
      assert(asp.fallback(3) == 0, 'Else dedent')
      assert(asp.fallback(4) == 4, 'after Else')
      setup('text', { '<% If x Then %>', '    body', '<% End If %>' })
      assert(asp.fallback(3) == 0, 'ASP closer')
      setup('text', { '<div>', '    text', '</div>' })
      assert(eta.fallback(3) == 0, 'eta closer')
      vim.bo.filetype = 'aspvbs'
      vim.cmd 'doautoall FileType'
      assert(vim.bo.indentexpr == "v:lua.require'custom.indent'.fallback(v:lnum)", 'allowlisted ft')
      vim.bo.filetype = 'text'
      vim.cmd 'doautoall FileType'
      assert(vim.bo.indentexpr == '', 'fallback cleared on ft change')
      print 'indent_spec OK'
      vim.cmd 'qa!'
      return
    end
    case(run)
  end)
  if not ok then
    print('FAIL: ' .. tostring(err))
    vim.cmd 'cq'
  end
end

vim.schedule(run)
