; 2.12: silent for a value that is a character code (isc_spb_sec_password = #8) and for the entry point of a DLL ('_apr_password_get@12').
; 2.8: silent for a caption or a message ('&Password', 'Password:', several words), a mask character, a GUID, and a name that says it is one
; (PasswordRequired, PasswordHint).
; A string literal assigned to a variable/field whose name looks like a secret
; (password, api key, ...) is a hardcoded credential (CWE-798). Load it from
; configuration or a secret store instead of embedding it in source.
; The empty-string case (clearing the value) is excluded.
;
; TIGHTENED 2026-08-10, in lockstep with hardcoded-credential-const.scm -- the
; two forms of one rule id must agree on what "looks like a secret" means, or
; the same name fires in a const declaration and not in an assignment.
; See that file's header for the full rationale: bare "token" is dropped (it is
; a LEXICAL token in most real code), and build macros '$(...)' and '...'
; placeholders cannot be secrets.
((assignment
  lhs: (identifier) @name
  operator: (kAssign)
  rhs: (literalString) @val) @warn
  (#match? @name "(?i)(password|passwd|pwd|secret|apikey|api_key|credential|(auth|access|refresh|bearer|session|api)_?token)")
  (#not-match? @val "^''$")
  (#not-match? @val "\\$\\(")
  (#not-match? @val "\\.\\.\\.")
  (#not-match? @val "^((#[$]?[0-9A-Fa-f]+)+|'_\\w+@[0-9]+')$")
  (#not-match? @val "^'(&[A-Za-z .:?()]*|[A-Za-z &.()-]*[:?]\\s*|[*\\s]*|.|[{][0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-.*)'$")
  (#not-match? @val "(?i)^'(?=[^']*(pass\\s?wor[dt]|passphrase|token|\\bkey|secret|credential|\\bcode|login|logon|user|invalid|enter|required|missing|wrong|error|cannot|please)).*[a-z]{2,}\\s+[a-z]{2,}.*'$")
  (#not-match? @name "(?i)(required|label|caption|hint|prompt|msg|message|error|help|chars?|characters|title|url|path|format|mask)$")
  (#not-match? @warn "(?i)^[\\w.]*(text|name|field|param)\\s*:=\\s*'(?!(?=[^']*[0-9])(?=[^']*[a-z])(?![^']*(passw|pwd|secret|token))[^'\\s/\\\\%:]{6,}')"))
; v151 WID-SCM: property assignment (Conn.Password := 'x', Params.ApiKey := 'k').
; The member name must END in the secret word: PasswordChar / PasswordHint / SecretLabel
; are display settings, not secrets.
((assignment
  lhs: (exprDot rhs: (identifier) @name)
  operator: (kAssign)
  rhs: (literalString) @val) @warn
  (#match? @name "(?i)(password|passwd|pwd|secret|apikey|api_key|(auth|access|refresh|bearer|session|api)_?token)$")
  (#not-match? @val "^''$")
  (#not-match? @val "\\$\\(")
  (#not-match? @val "\\.\\.\\.")
  (#not-match? @val "^((#[$]?[0-9A-Fa-f]+)+|'_\\w+@[0-9]+')$")
  (#not-match? @val "^'(&[A-Za-z .:?()]*|[A-Za-z &.()-]*[:?]\\s*|[*\\s]*|.|[{][0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-.*)'$")
  (#not-match? @val "(?i)^'(?=[^']*(pass\\s?wor[dt]|passphrase|token|\\bkey|secret|credential|\\bcode|login|logon|user|invalid|enter|required|missing|wrong|error|cannot|please)).*[a-z]{2,}\\s+[a-z]{2,}.*'$")
  (#not-match? @name "(?i)(required|label|caption|hint|prompt|msg|message|error|help|chars?|characters|title|url|path|format|mask)$")
  (#not-match? @warn "(?i)^[\\w.]*(text|name|field|param)\\s*:=\\s*'(?!(?=[^']*[0-9])(?=[^']*[a-z])(?![^']*(passw|pwd|secret|token))[^'\\s/\\\\%:]{6,}')"))
