; A predictable initialisation vector (Sonar S3329, CWE-329). fixed-cipher-iv takes a CONSTANT IV;
; this rule takes the two other ways an IV becomes guessable:
; (a) the IV filled from System.Random (not a cryptographic generator): lIV[I] := Random(256).
;     The IV variable is recognised by name (IV, lIV, FIV, pIV, IVec, InitVector, ..); Random
;     filling any other buffer stays silent.
((assignment
   lhs: (exprSubscript entity: (_) @iv)
   rhs: (exprCall entity: (identifier) @fn)) @warn
  (#match? @iv "(?i)(^|[.])[alfp]?(iv|ivec|ivector|initvector|initializationvector|nonce)$")
  (#match? @fn "(?i)^random(range)?$"))
; (b) the key reused as the IV: Cipher.Init(Key, Bits, @Key) / Cipher.SetIV(Key) /
;     Cipher.IV := Key. The key argument is recognised by name (Key, lKey, FKey, pKey, AesKey ..).
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . (_) . (_) . (_) @iv .)) @warn
  (#match? @m "(?i)^init$")
  (#match? @iv "(?i)^@?[ ]*[A-Za-z0-9_]*key([^A-Za-z0-9_]|$)"))
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . (_) @iv .)) @warn
  (#match? @m "(?i)^(setiv|initiv)$")
  (#match? @iv "(?i)^@?[ ]*[A-Za-z0-9_]*key([^A-Za-z0-9_]|$)"))
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (_) @iv) @warn
  (#match? @prop "(?i)^(iv|initvector|initializationvector)$")
  (#match? @iv "(?i)^@?[ ]*[A-Za-z0-9_]*key([^A-Za-z0-9_]|$)"))
