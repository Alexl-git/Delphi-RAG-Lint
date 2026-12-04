; `X shl N` / `X shr N` with a literal count N that is not smaller than the operand width (CWE-1335): the x86 shift
; masks the count to 5 bits (32-bit operand) / 6 bits (64-bit), so `V shl 32` is V, not 0 -- almost never what was meant.
; (a) identifier of a declared 32-bit-or-narrower integer type and N >= 32; (b) declared Int64 / UInt64 and N >= 64;
; (c) an integer literal below 2^31 (a 32-bit constant) and N >= 32.
; (c) is not a false positive: dcc64 (Delphi 13) folds `1 shl 40` to 256 and `1 shl 32` to 1 (REVFIX-165 check) -- the literal is a 32-bit operand, the count is masked.
; Silent: Int64(X) / UInt64(X) casts (not an identifier or literal), a count that is not a literal, an operand of
; unknown type (declared-type? answers False = silent), a literal count below the width.
((exprBinary
   lhs: (identifier) @x
   operator: [(kShl) (kShr)]
   rhs: (literalNumber) @n) @warn
 (#declared-type? @x "(?i)^(System\\.)?(Integer|Cardinal|LongInt|LongWord|Int32|UInt32|Word|Byte|SmallInt|ShortInt)$")
 (#match? @n "^(3[2-9]|[4-9][0-9]|[0-9]{3,})$"))

((exprBinary
   lhs: (identifier) @x
   operator: [(kShl) (kShr)]
   rhs: (literalNumber) @n) @warn
 (#declared-type? @x "(?i)^(System\\.)?(Int64|UInt64)$")
 (#match? @n "^(6[4-9]|[7-9][0-9]|[0-9]{3,})$"))

((exprBinary
   lhs: (literalNumber) @x
   operator: [(kShl) (kShr)]
   rhs: (literalNumber) @n) @warn
 (#match? @x "^[0-9]{1,9}$")
 (#match? @n "^(3[2-9]|[4-9][0-9]|[0-9]{3,})$"))
