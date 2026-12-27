; Empty database password (Sonar S2115, CWE-258): a connection whose password is switched
; to an empty string literal -- Params.Values['Password'] := '', Params.Password := '',
; X.Password := '' or ConnectionString text 'Password=;' / 'PWD=;' -- logs in with no secret.
; (a) Params.Values['Password'] := ''  (also PWD, Pass)
((assignment
   lhs: (exprSubscript
     args: (exprArgs . (literalString) @key))
   rhs: (literalString) @val) @warn
  (#match? @key "(?i)^'(password|pwd|pass|passwd)'$")
  ; 2.8: the same condition as in (b)
  (#not-harmless? @warn "clears-stored-password")
  (#match? @val "^''$")
  (#not-in-receiver-text? @warn "(?i)osauthent[^;]{0,24}(yes|true|on)\\b"))
; (b) X.Password := ''  /  X.Params.Password := ''
((assignment
   lhs: (exprDot rhs: (identifier) @prop) @target
   rhs: (literalString) @val) @warn
  (#match? @prop "(?i)^(password|pwd|dbpassword)$")
  ; 2.8: only for a connection that this routine opens or prepares (BeforeConnect, OnLogin); or whose object the unit opens and never gives another password; elsewhere '' clears a stored password
  (#match? @target "(?i)(conn|database|session|params|(^|\\W)db)\\w*(\\W.*)?[.]\\w+$")
  (#not-harmless? @warn "clears-stored-password")
  (#match? @val "^''$")
  (#not-in-receiver-text? @warn "(?i)osauthent[^;]{0,24}(yes|true|on)\\b"))
; 2.5 FPFIX25-5: an empty password beside OSAuthent = Yes in the SAME routine is operating-system (trusted) authentication --
; the login carries no password on purpose. 2.6 KNOWN26: only for the connection that switches OS authentication on, not for another one in the routine.
; 2.10 (c) ADO: X.Open('sa', '') -- the user and an empty password
((exprCall
   entity: (exprDot rhs: (identifier) @fn) @target
   args: (exprArgs . (literalString) @user . (literalString) @val .)) @warn
  (#eq? @fn "Open")
  (#match? @target "(?i)(conn|database|(^|\\W)db)\\w*[.]Open$")
  (#not-match? @user "^''$")
  (#match? @val "^''$"))
