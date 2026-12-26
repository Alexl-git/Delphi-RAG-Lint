; Process started by a bare executable name (Sonar S4036, CWE-426): WinExec / ShellExecute /
; CreateProcess calls whose program is a literal with no directory part are resolved through
; the PATH and the current directory, so a planted executable runs instead. A rooted path
; (contains \ / or a drive colon) is safe. Sibling of loadlibrary-relative-name (DLLs only);
; cmd.exe / powershell.exe launched by ShellExecute is covered by unsafe-shellexecute.
; (a) WinExec('tool.exe', ...)
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (literalString) @exe)) @warn
  (#eq? @fn "WinExec")
  (#not-match? @exe "[\\/:]")
  (#match? @exe "(?i)\\.(exe|com|bat|cmd)'|^'[A-Za-z0-9_-]+ "))
; (b) ShellExecute(h, 'open', 'tool.exe', ...) -- the third argument
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (_) . (literalString) . (literalString) @exe)) @warn
  (#any-of? @fn "ShellExecute" "ShellExecuteA" "ShellExecuteW")
  (#not-match? @exe "[\\/:]")
  (#match? @exe "(?i)\\.(exe|com|bat)'")
  (#not-match? @exe "(?i)^'(cmd|powershell|pwsh|command)\\.exe'"))
; (c) CreateProcess(nil, 'tool.exe args', ...) -- the command line is the second argument; it names the program only while the first is nil
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (_) @app . (literalString) @exe)) @warn
  (#any-of? @fn "CreateProcess" "CreateProcessA" "CreateProcessW")
  (#match? @app "(?i)^nil$")
  (#not-match? @exe "^'[^ ']*[\\/:]")
  (#match? @exe "(?i)^'[A-Za-z0-9_.-]+(\\.exe)?( |')"))
; (d) CreateProcess('tool.exe', ...) -- the application name is the first argument
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (literalString) @exe)) @warn
  (#any-of? @fn "CreateProcess" "CreateProcessA" "CreateProcessW")
  (#not-match? @exe "[\\/:]")
  (#match? @exe "(?i)\\.exe'$"))
