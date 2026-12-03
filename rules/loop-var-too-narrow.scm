; A for-loop counter declared as a small ordinal (Byte, Word, SmallInt, ShortInt, AnsiChar ...) whose bound is a
; runtime count (X.Count, X.RecordCount, X.Size, Length(X), X.Length, High(<dynamic>)): the counter wraps or the
; range check fires once the collection grows past 255 / 65535 (CWE-197).
; Silent: literal and const bounds, an Integer counter, High(X) of a static array X (bounded at compile time).
; @warn is the whole for statement. Autofix: coded (widens the declaration to Integer) -- see Fix.V165.RCA.
((for
   start: (assignment lhs: (identifier) @i)
   end: (_) @e) @warn
 (#declared-type? @i "^(System\\.)?(Byte|ShortInt|SmallInt|Word|UInt8|Int8|Int16|UInt16|AnsiChar)$")
 (#match? @e "(?i)(\\.Count(?![A-Za-z0-9_])|\\.RecordCount(?![A-Za-z0-9_])|\\.Size(?![A-Za-z0-9_])|\\bLength\\s*\\(|\\.Length(?![A-Za-z0-9_]))"))

((for
   start: (assignment lhs: (identifier) @i)
   end: (exprCall entity: (identifier) @hf args: (exprArgs (identifier) @x))) @warn
 (#declared-type? @i "^(System\\.)?(Byte|ShortInt|SmallInt|Word|UInt8|Int8|Int16|UInt16|AnsiChar)$")
 (#match? @hf "(?i)^High$")
 (#not-declared-type? @x "(?i)^array\\s*\\["))

((for
   start: (assignment lhs: (identifier) @i rhs: (_) @e)
   (kDownto)) @warn
 (#declared-type? @i "^(System\\.)?(Byte|ShortInt|SmallInt|Word|UInt8|Int8|Int16|UInt16|AnsiChar)$")
 (#match? @e "(?i)(\\.Count(?![A-Za-z0-9_])|\\.RecordCount(?![A-Za-z0-9_])|\\.Size(?![A-Za-z0-9_])|\\bLength\\s*\\(|\\.Length(?![A-Za-z0-9_]))"))

((for
   start: (assignment lhs: (identifier) @i rhs: (exprCall entity: (identifier) @hf args: (exprArgs (identifier) @x)))
   (kDownto)) @warn
 (#declared-type? @i "^(System\\.)?(Byte|ShortInt|SmallInt|Word|UInt8|Int8|Int16|UInt16|AnsiChar)$")
 (#match? @hf "(?i)^High$")
 (#not-declared-type? @x "(?i)^array\\s*\\["))
