; A cryptographic random generator seeded with a constant (Sonar S4347, CWE-336 / CWE-337). A
; literal seed makes the "random" keys, IVs, salts and tokens the generator produces reproducible.
; fixed-random-seed covers System.Random's RandSeed; this rule takes the explicit seeders:
; (a) OpenSSL RAND_seed / RAND_add and DEC's RandomSeed(Buffer, Size) with a literal buffer
;     (a string literal, or one cast through PAnsiChar / PChar / Pointer). The no-argument
;     RandomSeed (seeds from the system) and a buffer variable stay silent.
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (literalString))) @warn
  (#match? @fn "(?i)^(RAND_seed|RAND_add|RandomSeed)$"))
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (exprCall args: (exprArgs . (literalString) .)))) @warn
  (#match? @fn "(?i)^(RAND_seed|RAND_add|RandomSeed)$"))
; (b) a generator object given a literal seed: lRng.Seed := 12345 (LockBox TRandomStream) or
;     lGen.SetSeed(42) / lGen.Seed(42).
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: [(literalNumber) (literalString)]) @warn
  (#match? @prop "(?i)^seed$"))
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . [(literalNumber) (literalString)] .)) @warn
  (#match? @m "(?i)^(setseed|seed|addseed|reseed)$"))
