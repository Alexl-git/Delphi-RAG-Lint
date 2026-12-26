; 2.8: silent when the case is folded in the comparison, and when a name is compared with a part of itself (ExtractFileName(F) = F).
; File and path names compared with = or <>. Windows file names are case-insensitive and a path may
; differ by delimiter or relative parts, so `ExtractFileName(F) = 'Config.ini'` misses 'CONFIG.INI'.
; One operand is the result of a file-name routine (ExtractFileName/-Path/-Dir/-Ext/-Drive,
; ExpandFileName, TPath.GetFileName/GetDirectoryName/GetExtension/GetFullPath ...). Comparison with
; the empty string is a presence test, not a name comparison, and is not reported.
((exprBinary
   lhs: (exprCall entity: (_) @fn)
   operator: [(kEq) (kNeq)]
   rhs: (_) @other) @warn
  (#match? @fn "(?i)^((System[.]SysUtils[.])?(ExtractFileName|ExtractFilePath|ExtractFileDir|ExtractFileExt|ExtractFileDrive|ExpandFileName|ExpandUNCFileName)|(System[.]IOUtils[.])?TPath[.](GetFileName|GetFileNameWithoutExtension|GetDirectoryName|GetExtension|GetFullPath))$")
  (#not-match? @other "^''$")
  (#not-match? @warn "(?is)(\\b(Ansi)?(Upper|Lower)Case\\s*\\(|\\.To(Upper|Lower)(Invariant)?\\b).*(=|<>).*(\\b(Ansi)?(Upper|Lower)Case\\s*\\(|\\.To(Upper|Lower)(Invariant)?\\b)|^[^=<>]*(\\b(Ansi)?(Upper|Lower)Case\\s*\\(|\\.To(Upper|Lower)(Invariant)?\\b)[^=<>]*(=|<>)[^(]*$|^\\w+\\s*\\(\\s*([\\w.]+)\\s*\\)\\s*(=|<>)\\s*\\w+\\s*\\(\\s*\\18\\s*\\)$|^[^(=<>]*(=|<>)[^=<>]*(\\b(Ansi)?(Upper|Lower)Case\\s*\\(|\\.To(Upper|Lower)(Invariant)?\\b)")
  (#not-match? @warn "(?is)^[\\w.]+\\s*\\(\\s*([\\w.]+)\\s*\\)\\s*(=|<>)\\s*\\1$|^([\\w.]+)\\s*(=|<>)\\s*[\\w.]+\\s*\\(\\s*\\3\\s*\\)$"))
((exprBinary
   lhs: (_) @other2
   operator: [(kEq) (kNeq)]
   rhs: (exprCall entity: (_) @fn2)) @warn
  (#match? @fn2 "(?i)^((System[.]SysUtils[.])?(ExtractFileName|ExtractFilePath|ExtractFileDir|ExtractFileExt|ExtractFileDrive|ExpandFileName|ExpandUNCFileName)|(System[.]IOUtils[.])?TPath[.](GetFileName|GetFileNameWithoutExtension|GetDirectoryName|GetExtension|GetFullPath))$")
  (#not-match? @other2 "^''$")
  (#not-match? @warn "(?is)(\\b(Ansi)?(Upper|Lower)Case\\s*\\(|\\.To(Upper|Lower)(Invariant)?\\b).*(=|<>).*(\\b(Ansi)?(Upper|Lower)Case\\s*\\(|\\.To(Upper|Lower)(Invariant)?\\b)|^[^=<>]*(\\b(Ansi)?(Upper|Lower)Case\\s*\\(|\\.To(Upper|Lower)(Invariant)?\\b)[^=<>]*(=|<>)[^(]*$|^\\w+\\s*\\(\\s*([\\w.]+)\\s*\\)\\s*(=|<>)\\s*\\w+\\s*\\(\\s*\\18\\s*\\)$|^[^(=<>]*(=|<>)[^=<>]*(\\b(Ansi)?(Upper|Lower)Case\\s*\\(|\\.To(Upper|Lower)(Invariant)?\\b)")
  (#not-match? @warn "(?is)^[\\w.]+\\s*\\(\\s*([\\w.]+)\\s*\\)\\s*(=|<>)\\s*\\1$|^([\\w.]+)\\s*(=|<>)\\s*[\\w.]+\\s*\\(\\s*\\3\\s*\\)$"))
