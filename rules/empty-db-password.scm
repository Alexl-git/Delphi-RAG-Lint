; Empty database password (Sonar S2115, CWE-258): a connection whose password is switched
; to an empty string literal -- Params.Values['Password'] := '', Params.Password := '',
; X.Password := '' or ConnectionString text 'Password=;' / 'PWD=;' -- logs in with no secret.
; (a) Params.Values['Password'] := ''  (also PWD, Pass)
((assignment
   lhs: (exprSubscript
     args: (exprArgs . (literalString) @key))
   rhs: (literalString) @val) @warn
  (#match? @key "(?i)^'(password|pwd|pass|passwd)'$")
  (#match? @val "^''$"))
; (b) X.Password := ''  /  X.Params.Password := ''
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (literalString) @val) @warn
  (#match? @prop "(?i)^(password|pwd|dbpassword)$")
  (#match? @val "^''$"))
