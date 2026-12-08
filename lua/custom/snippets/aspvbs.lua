-- Static completion snippets for classic ASP/VBScript. There is no LSP for
-- VBScript, so the builtins, ASP objects and statements live here. HTML and
-- JavaScript snippets come from rafamadriz/friendly-snippets via LuaSnip's
-- filetype_extend('aspvbs', ...), so they are not duplicated here.

local ls = require 'luasnip'
local s = ls.snippet
local t = ls.text_node
local i = ls.insert_node
local fmt = require('luasnip.extras.fmt').fmt
local rep = require('luasnip.extras').rep

local snippets = {}

--- Add a `name(...)` call snippet.
---@param name string
---@param desc string
local function call(name, desc)
  snippets[#snippets + 1] = s({ trig = name, desc = desc }, {
    t(name .. '('),
    i(1),
    t ')',
  })
end

--- Add a plain text snippet (optionally with a cursor stop).
---@param name string
---@param body string
---@param desc string
local function text(name, body, desc)
  snippets[#snippets + 1] = s({ trig = name, desc = desc }, {
    t(body),
    i(0),
  })
end

-- VBScript builtins ----------------------------------------------------------
for _, entry in ipairs {
  { 'ABS', 'Absolute value' },
  { 'ASC', 'Character code of first letter' },
  { 'ATN', 'Arctangent' },
  { 'CBool', 'Convert to Boolean' },
  { 'CByte', 'Convert to Byte' },
  { 'CCur', 'Convert to Currency' },
  { 'CDate', 'Convert to Date' },
  { 'CDbl', 'Convert to Double' },
  { 'Chr', 'Character for a character code' },
  { 'CInt', 'Convert to Integer' },
  { 'CLng', 'Convert to Long' },
  { 'Cos', 'Cosine' },
  { 'CreateObject', 'Create an automation object' },
  { 'CSng', 'Convert to Single' },
  { 'CStr', 'Convert to String' },
  { 'DateAdd', 'Add a date/time interval' },
  { 'DateDiff', 'Difference between two dates' },
  { 'DatePart', 'Part of a date' },
  { 'DateSerial', 'Date from year/month/day' },
  { 'DateValue', 'Date from a string' },
  { 'Day', 'Day of the month' },
  { 'Eval', 'Evaluate an expression' },
  { 'Exp', 'Exponential (e ^ n)' },
  { 'Filter', 'Filter a one-dimensional array' },
  { 'Fix', 'Truncate toward zero' },
  { 'FormatCurrency', 'Format as currency' },
  { 'FormatDateTime', 'Format a date/time' },
  { 'FormatNumber', 'Format a number' },
  { 'FormatPercent', 'Format as a percentage' },
  { 'GetObject', 'Get an existing automation object' },
  { 'Hex', 'Hexadecimal representation' },
  { 'Hour', 'Hour of a time' },
  { 'InStr', 'Find a substring' },
  { 'InStrRev', 'Find a substring from the right' },
  { 'Int', 'Round down' },
  { 'IsArray', 'Check for an array' },
  { 'IsDate', 'Check for a valid date' },
  { 'IsEmpty', 'Check for an uninitialised value' },
  { 'IsNull', 'Check for Null' },
  { 'IsNumeric', 'Check for a number' },
  { 'IsObject', 'Check for an object' },
  { 'Join', 'Join an array into a string' },
  { 'LBound', 'Lower bound of an array' },
  { 'LCase', 'Convert to lowercase' },
  { 'Left', 'Leftmost characters' },
  { 'Len', 'Length of a string' },
  { 'Log', 'Natural logarithm' },
  { 'LTrim', 'Trim leading spaces' },
  { 'Mid', 'Substring' },
  { 'Minute', 'Minute of a time' },
  { 'Month', 'Month of a date' },
  { 'MonthName', 'Name of a month' },
  { 'MsgBox', 'Show a message box' },
  { 'Now', 'Current date and time' },
  { 'Oct', 'Octal representation' },
  { 'Replace', 'Replace a substring' },
  { 'Right', 'Rightmost characters' },
  { 'RGB', 'RGB colour value' },
  { 'Round', 'Round to a number of digits' },
  { 'RTrim', 'Trim trailing spaces' },
  { 'ScriptEngine', 'Name of the scripting engine' },
  { 'Second', 'Second of a time' },
  { 'Sin', 'Sine' },
  { 'Space', 'String of spaces' },
  { 'Split', 'Split a string into an array' },
  { 'Sqr', 'Square root' },
  { 'StrComp', 'Compare two strings' },
  { 'String', 'Repeated-character string' },
  { 'StrReverse', 'Reverse a string' },
  { 'Tan', 'Tangent' },
  { 'Time', 'Current time' },
  { 'TimeSerial', 'Time from hour/minute/second' },
  { 'TimeValue', 'Time from a string' },
  { 'Timer', 'Seconds since midnight' },
  { 'Trim', 'Trim leading and trailing spaces' },
  { 'TypeName', 'Name of a variable subtype' },
  { 'UBound', 'Upper bound of an array' },
  { 'UCase', 'Convert to uppercase' },
  { 'VarType', 'Subtype of a variable' },
  { 'Weekday', 'Day of the week' },
  { 'WeekdayName', 'Name of a weekday' },
  { 'Year', 'Year of a date' },
} do
  call(entry[1], 'VBScript ' .. entry[2])
end

-- ASP built-in objects and common methods ------------------------------------
for _, entry in ipairs {
  { 'Response.Write', 'Write to the response' },
  { 'Response.Redirect', 'Redirect the browser' },
  { 'Response.End', 'Stop processing the page' },
  { 'Response.AddHeader', 'Add an HTTP header' },
  { 'Response.Flush', 'Send buffered output' },
  { 'Request.QueryString', 'Query-string values' },
  { 'Request.Form', 'Form values' },
  { 'Request.Cookies', 'Request cookies' },
  { 'Request.ServerVariables', 'Server environment variables' },
  { 'Server.CreateObject', 'Create a server object' },
  { 'Server.MapPath', 'Map a virtual path to a physical one' },
  { 'Server.HTMLEncode', 'HTML-encode a string' },
  { 'Server.URLEncode', 'URL-encode a string' },
  { 'Server.Transfer', 'Transfer to another page' },
  { 'Session.Abandon', 'End the session' },
  { 'Application.Lock', 'Lock the Application object' },
  { 'Application.Unlock', 'Unlock the Application object' },
} do
  call(entry[1], 'ASP ' .. entry[2])
end

for _, entry in ipairs {
  { 'Response.Buffer', 'Enable/disable response buffering' },
  { 'Response.ContentType', 'Set the content type' },
  { 'Session.SessionID', 'Current session id' },
  { 'Session.Timeout', 'Session timeout in minutes' },
  { 'Request.TotalBytes', 'Size of the request body' },
} do
  text(entry[1], entry[1], 'ASP ' .. entry[2])
end

-- VBScript statements --------------------------------------------------------
local blocks = {
  { 'if', 'If ... Then ... End If', 'If {} Then\n\t{}\nEnd If', { i(1, 'condition'), i(2) } },
  { 'ifelse', 'If ... Then ... Else ... End If', 'If {} Then\n\t{}\nElse\n\t{}\nEnd If', { i(1, 'condition'), i(2), i(3) } },
  { 'for', 'For ... Next', 'For {} = {} To {}\n\t{}\nNext', { i(1, 'i'), i(2, '1'), i(3, '10'), i(4) } },
  { 'foreach', 'For Each ... Next', 'For Each {} In {}\n\t{}\nNext', { i(1, 'item'), i(2, 'collection'), i(3) } },
  { 'dowhile', 'Do While ... Loop', 'Do While {}\n\t{}\nLoop', { i(1, 'condition'), i(2) } },
  { 'dountil', 'Do Until ... Loop', 'Do Until {}\n\t{}\nLoop', { i(1, 'condition'), i(2) } },
  { 'function', 'Function ... End Function', 'Function {}({})\n\t{}\n\t{} = {}\nEnd Function', { i(1, 'name'), i(2), i(3), rep(1), i(4) } },
  { 'sub', 'Sub ... End Sub', 'Sub {}({})\n\t{}\nEnd Sub', { i(1, 'name'), i(2), i(3) } },
  { 'class', 'Class ... End Class', 'Class {}\n\t{}\nEnd Class', { i(1, 'name'), i(2) } },
  { 'select', 'Select Case', 'Select Case {}\n\tCase {}\n\t\t{}\n\tCase Else\n\t\t{}\nEnd Select', { i(1, 'expression'), i(2), i(3), i(4) } },
  { 'with', 'With ... End With', 'With {}\n\t{}\nEnd With', { i(1, 'object'), i(2) } },
  { 'onerror', 'On Error Resume Next', 'On Error Resume Next', {} },
}
for _, b in ipairs(blocks) do
  snippets[#snippets + 1] = s({ trig = b[1], desc = b[2] }, fmt(b[3], b[4]))
end

for _, entry in ipairs {
  { 'dim', 'Dim', 'Declare a variable' },
  { 'const', 'Const', 'Declare a constant' },
  { 'set', 'Set', 'Assign an object reference' },
  { 'redim', 'ReDim', 'Resize an array' },
  { 'exitfor', 'Exit For', 'Leave a For loop' },
  { 'exitdo', 'Exit Do', 'Leave a Do loop' },
} do
  text(entry[1], entry[2], 'VBScript ' .. entry[3])
end

ls.add_snippets('aspvbs', snippets)
