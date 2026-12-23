; PBKDF2 with a literal iteration count below 10000 (CWE-916; the CA5387 floor). Default OFF.
; TdxPBKDF2.DeriveKey(APassword, ASalt, AIterationCount, AKeyLength): count = argument 3.
; BuildForPbkdf2(ASalt, AIterationCount): count = argument 2. A non-literal count is silent.
((exprCall entity: (exprDot lhs: (_) @t rhs: (identifier) @m) args: (exprArgs . (_) . (_) . (literalNumber) @n)) @warn
 (#match? @t "(?i)(^|\\.)TdxPBKDF2$") (#match? @m "^(?i)DeriveKey$") (#match? @n "^([0-9]{1,3}|[1-9][0-9]{3})$"))
((exprCall entity: (exprDot rhs: (identifier) @m) args: (exprArgs . (_) . (literalNumber) @n .)) @warn
 (#match? @m "^(?i)BuildForPbkdf2$") (#match? @n "^([0-9]{1,3}|[1-9][0-9]{3})$"))
