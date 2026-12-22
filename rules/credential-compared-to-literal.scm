; A secret-named value compared to a non-empty string literal is a hard-coded credential check
; (CWE-798): `if edPassword.Text = 'admin123' then`, `SameText(Pwd, 'letmein')`. The secret is baked
; into the binary and anyone with the exe knows it. Compare against a salted hash from configuration.
;
; Companion of hardcoded-credential (assignments / consts): same name vocabulary, but the bare word
; "token" is NOT a credential word (lexical token), only qualified tokens are. PIN is matched as a
; whole camel/snake word so Spin / Mapping / Pinned stay silent. The comparison with '' (presence
; test), a '$(...)' macro or a '...' placeholder is not a credential check. The operand must be a
; plain name or a dotted name chain: a call such as MD5(edPassword.Text) is a hash, not the secret.
; Display-setting members (PasswordChar, ...Hint, ...Label, ...Caption) are not secrets.
((exprBinary
  lhs: [(identifier) (exprDot)] @name
  operator: [(kEq) (kNeq)]
  rhs: (literalString) @val) @warn
  (#match? @name "(?i:password|passwd|passcode|pwd|secret|apikey|api_key|(auth|access|refresh|bearer|session|api)_?token)|(^|[^A-Za-z])[Pp][Ii][Nn]([^a-z]|$)|[A-Za-z]Pin([^a-z]|$)")
  (#not-match? @name "[(\\[]")
  (#not-match? @name "(?i)(PasswordChar|Hint|Label|Caption|Prompt|Mask|Kind|Type|Length|Name|Id)$")
  (#not-match? @val "^''$")
  (#not-match? @val "\\$\\(")
  (#not-match? @val "\\.\\.\\."))
((exprBinary
  lhs: (literalString) @val
  operator: [(kEq) (kNeq)]
  rhs: [(identifier) (exprDot)] @name) @warn
  (#match? @name "(?i:password|passwd|passcode|pwd|secret|apikey|api_key|(auth|access|refresh|bearer|session|api)_?token)|(^|[^A-Za-z])[Pp][Ii][Nn]([^a-z]|$)|[A-Za-z]Pin([^a-z]|$)")
  (#not-match? @name "[(\\[]")
  (#not-match? @name "(?i)(PasswordChar|Hint|Label|Caption|Prompt|Mask|Kind|Type|Length|Name|Id)$")
  (#not-match? @val "^''$")
  (#not-match? @val "\\$\\(")
  (#not-match? @val "\\.\\.\\."))
((exprCall
  entity: (identifier) @fn
  args: (exprArgs . [(identifier) (exprDot)] @name . (literalString) @val)) @warn
  (#match? @fn "(?i)^(SameText|SameStr|CompareStr|CompareText|AnsiSameText|AnsiSameStr)$")
  (#match? @name "(?i:password|passwd|passcode|pwd|secret|apikey|api_key|(auth|access|refresh|bearer|session|api)_?token)|(^|[^A-Za-z])[Pp][Ii][Nn]([^a-z]|$)|[A-Za-z]Pin([^a-z]|$)")
  (#not-match? @name "[(\\[]")
  (#not-match? @name "(?i)(PasswordChar|Hint|Label|Caption|Prompt|Mask|Kind|Type|Length|Name|Id)$")
  (#not-match? @val "^''$")
  (#not-match? @val "\\$\\(")
  (#not-match? @val "\\.\\.\\."))
((exprCall
  entity: (identifier) @fn
  args: (exprArgs . (literalString) @val . [(identifier) (exprDot)] @name)) @warn
  (#match? @fn "(?i)^(SameText|SameStr|CompareStr|CompareText|AnsiSameText|AnsiSameStr)$")
  (#match? @name "(?i:password|passwd|passcode|pwd|secret|apikey|api_key|(auth|access|refresh|bearer|session|api)_?token)|(^|[^A-Za-z])[Pp][Ii][Nn]([^a-z]|$)|[A-Za-z]Pin([^a-z]|$)")
  (#not-match? @name "[(\\[]")
  (#not-match? @name "(?i)(PasswordChar|Hint|Label|Caption|Prompt|Mask|Kind|Type|Length|Name|Id)$")
  (#not-match? @val "^''$")
  (#not-match? @val "\\$\\(")
  (#not-match? @val "\\.\\.\\."))
