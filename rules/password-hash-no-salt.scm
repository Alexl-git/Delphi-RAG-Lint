; Password hashed without a salt (Sonar S2053, CWE-759): THashSHA2 / THashSHA3 over the bare
; password variable gives every user with the same password the same hash, so one rainbow table
; cracks them all. Mix in a random per-user salt -- better, use a password KDF (PBKDF2, bcrypt,
; scrypt, Argon2). MD5 / SHA-1 over a secret is weak-hash-for-secret; this rule takes the
; SHA-2 family, which is strong as a hash and still wrong for passwords without a salt.
; The argument must be the password itself (pPassword, FPwd, Self.FPassphrase ..); a salted
; expression (lSalt + pPassword) is a different node and stays silent.
((exprCall
   entity: (exprDot lhs: (_) @t rhs: (identifier) @m)
   args: (exprArgs . [(identifier) (exprDot)] @arg)) @warn
  (#match? @t "(?i)(^|\\.)THashSHA[23]$")
  (#match? @m "(?i)^(gethashstring|gethashbytes)$")
  (#match? @arg "(?i)(^|\\.)[alfp]?(password|passwd|pwd|passphrase)$"))
; DCPcrypt / generic incremental hashes: Hash.UpdateStr(pPassword)
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . [(identifier) (exprDot)] @arg .)) @warn
  (#match? @m "(?i)^updatestr$")
  (#match? @arg "(?i)(^|\\.)[alfp]?(password|passwd|pwd|passphrase)$"))
