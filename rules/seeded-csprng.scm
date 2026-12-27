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
;     lGen.SetSeed(42) / lGen.Seed(42). The Seed PROPERTY of an options holder (Opts, pOptions, FSettings,
;     Self.FConfig, Args, Params) is a reproducible sampling seed, not a CSPRNG: Opts.Seed := VERIFY_DEFAULT_SEED.
((assignment
   lhs: (exprDot lhs: (_) @recv rhs: (identifier) @prop)
   rhs: [(literalNumber) (literalString)]) @warn
  (#match? @prop "(?i)^seed$")
  ; 2.10: the seed of a hash is part of its definition (HashMetro, xxHash, Murmur), not a random source
  (#not-match? @recv "(?i)hash|murmur|crc|checksum")
  (#not-match? @recv "(?i)(^|\\.)[pfl]?(opts?|options?|settings|config|cfg|conf|args|params?|prefs)$"))
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . [(literalNumber) (literalString)] .)) @warn
  (#match? @m "(?i)^(setseed|seed|addseed|reseed)$"))
; (c) the seed held in a const of this unit: const FIXED_SEED = 12345; ... lRng.Seed := FIXED_SEED / lGen.SetSeed(FIXED_SEED) /
;     RandomSeed(SEED_TEXT, n) / RAND_seed(PAnsiChar(SEED_TEXT), n). The const must be a single number or string literal.
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (identifier) @seed)) @warn
  (#match? @fn "(?i)^(RAND_seed|RAND_add|RandomSeed)$")
  (#value-match? @seed "^'.*'$"))
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (exprCall args: (exprArgs . (identifier) @seed .)))) @warn
  (#match? @fn "(?i)^(RAND_seed|RAND_add|RandomSeed)$")
  (#value-match? @seed "^'.*'$"))
((assignment
   lhs: (exprDot lhs: (_) @recv rhs: (identifier) @prop)
   rhs: (identifier) @seed) @warn
  (#match? @prop "(?i)^seed$")
  ; 2.10: the seed of a hash is part of its definition (HashMetro, xxHash, Murmur), not a random source
  (#not-match? @recv "(?i)hash|murmur|crc|checksum")
  (#not-match? @recv "(?i)(^|\\.)[pfl]?(opts?|options?|settings|config|cfg|conf|args|params?|prefs)$")
  (#value-match? @seed "^('.*'|\\$?[0-9]+)$"))
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . (identifier) @seed .)) @warn
  (#match? @m "(?i)^(setseed|seed|addseed|reseed)$")
  (#value-match? @seed "^('.*'|\\$?[0-9]+)$"))
