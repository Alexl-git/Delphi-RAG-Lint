; Move / CopyMemory / MoveMemory / FillChar / Stream.Write(Buffer) / Read(Buffer) whose BYTE COUNT is SizeOf(S) with S a
; string, dynamic array (TBytes, TArray<T>, array of T) or interface variable (CWE-467). SizeOf of such a variable is the
; size of the pointer (4 / 8), not of the payload, so the call moves, fills or streams the wrong number of bytes.
; Count position: Move / CopyMemory / MoveMemory argument 3, FillChar argument 2, Write / Read / WriteBuffer /
; ReadBuffer argument 2.
; Silent: SizeOf of a static array, record or scalar (the declared-type? regex), the buffer being the variable itself
; or @variable -- a deliberate copy of the pointer (wrong-size-memory-op / managed-type-raw-memory own those shapes).
((exprCall
   entity: (identifier) @f
   args: (exprArgs
           . (_) @a1
           . (_) @a2
           . (exprCall entity: (identifier) @sz args: (exprArgs (identifier) @s)) .)) @warn
 (#match? @f "(?i)^(Move|CopyMemory|MoveMemory)$")
 (#match? @sz "(?i)^SizeOf$")
 (#declared-type? @s "^(System\\.)?((?i:string|UnicodeString|AnsiString|WideString|RawByteString|TBytes)|TArray<.*>|arrayof.+|(?-i:I[A-Z]\\w*))$")
 (#not-match? @a1 "^@")
 (#not-match? @a2 "^@")
 (#not-eq? @a1 @s)
 (#not-eq? @a2 @s))

((exprCall
   entity: (identifier) @f
   args: (exprArgs
           . (_) @a1
           . (exprCall entity: (identifier) @sz args: (exprArgs (identifier) @s)))) @warn
 (#match? @f "(?i)^FillChar$")
 (#match? @sz "(?i)^SizeOf$")
 (#declared-type? @s "^(System\\.)?((?i:string|UnicodeString|AnsiString|WideString|RawByteString|TBytes)|TArray<.*>|arrayof.+|(?-i:I[A-Z]\\w*))$")
 (#not-match? @a1 "^@")
 (#not-eq? @a1 @s))

((exprCall
   entity: (exprDot rhs: (identifier) @f)
   args: (exprArgs
           . (_) @a1
           . (exprCall entity: (identifier) @sz args: (exprArgs (identifier) @s)) .)) @warn
 (#match? @f "(?i)^(Write|Read|WriteBuffer|ReadBuffer)$")
 (#match? @sz "(?i)^SizeOf$")
 (#declared-type? @s "^(System\\.)?((?i:string|UnicodeString|AnsiString|WideString|RawByteString|TBytes)|TArray<.*>|arrayof.+|(?-i:I[A-Z]\\w*))$")
 (#not-match? @a1 "^@")
 (#not-eq? @a1 @s))
