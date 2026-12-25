; PChar(C) / PWideChar(W) / PAnsiChar(A) on a variable DECLARED Char, WideChar or AnsiChar.
; The cast turns the character code into an address (#65 -> $00000041), so the API reads from
; a wild pointer; a one-character string was meant: PChar(string(C)).
; dcc32 / dcc64 report nothing for this cast (checked with -W+ -H+, wave v151 lane MEM).
; Decides on the DECLARED type of the operand; a field, a with-member or a function result stays SILENT.
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (identifier) @c .)) @warn
 (#match? @fn "^(?i)(System\\.)?(PChar|PWideChar|PAnsiChar)$")
 (#declared-type? @c "^(?i)(System\\.)?(Char|WideChar|AnsiChar)$"))
; 2.7: one character of a string, PChar(S[1]): the same wild pointer. PChar(@S[1]) is another node and stays silent.
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (exprSubscript entity: (identifier) @s args: (exprArgs . (_) .)) .)) @warn
 (#match? @fn "^(?i)(System\\.)?(PChar|PWideChar|PAnsiChar)$")
 (#declared-type? @s "^(?i)(System\\.)?(string|UnicodeString|AnsiString|WideString|RawByteString|UTF8String)$"))
