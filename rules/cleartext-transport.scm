; Cleartext network transport (CWE-319): an http:// URL passed to an HTTP verb call or
; assigned to .URL / .BaseURL, or TLS explicitly switched off (.UseTLS := utNoTLSSupport).
; Loopback, localhost, 0.0.0.0 and XML namespace URIs (schemas.*, w3.org) are not transport.
; (a) http:// literal as the first argument of .Get/.Post/.Put/.Delete/.Head/.Patch
((exprCall
   entity: (exprDot rhs: (identifier) @verb)
   args: (exprArgs . (literalString) @url)) @warn
  (#any-of? @verb "Get" "Post" "Put" "Delete" "Head" "Patch")
  (#match? @url "(?i)^'http://")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
; (a) http:// literal assigned to .URL / .BaseURL
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (literalString) @url) @warn
  (#any-of? @prop "URL" "BaseURL")
  (#match? @url "(?i)^'http://")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
; (b)/(c) .UseTLS := utNoTLSSupport (TIdSMTP / TIdPOP3 / TIdIMAP4 / any Indy client)
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (identifier) @val) @warn
  (#eq? @prop "UseTLS")
  (#eq? @val "utNoTLSSupport"))
; 2.10: the address is the front of a longer text: 'http://host/' + X, Format('http://host/%s', [X])
((exprCall
   entity: (exprDot rhs: (identifier) @verb)
   args: (exprArgs . (exprBinary . (literalString) @url))) @warn
  (#any-of? @verb "Get" "Post" "Put" "Delete" "Head" "Patch")
  (#match? @url "(?i)^'http://[a-z0-9]")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (exprBinary . (literalString) @url)) @warn
  (#any-of? @prop "URL" "BaseURL")
  (#match? @url "(?i)^'http://[a-z0-9]")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
((exprCall
   entity: (exprDot rhs: (identifier) @verb)
   args: (exprArgs . (exprBinary . (exprBinary . (literalString) @url)))) @warn
  (#any-of? @verb "Get" "Post" "Put" "Delete" "Head" "Patch")
  (#match? @url "(?i)^'http://[a-z0-9]")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (exprBinary . (exprBinary . (literalString) @url))) @warn
  (#any-of? @prop "URL" "BaseURL")
  (#match? @url "(?i)^'http://[a-z0-9]")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
((exprCall
   entity: (exprDot rhs: (identifier) @verb)
   args: (exprArgs . (exprBinary . (exprBinary . (exprBinary . (literalString) @url))))) @warn
  (#any-of? @verb "Get" "Post" "Put" "Delete" "Head" "Patch")
  (#match? @url "(?i)^'http://[a-z0-9]")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (exprBinary . (exprBinary . (exprBinary . (literalString) @url)))) @warn
  (#any-of? @prop "URL" "BaseURL")
  (#match? @url "(?i)^'http://[a-z0-9]")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
((exprCall
   entity: (exprDot rhs: (identifier) @verb)
   args: (exprArgs . (exprCall entity: (identifier) @fmt args: (exprArgs . (literalString) @url)))) @warn
  (#any-of? @verb "Get" "Post" "Put" "Delete" "Head" "Patch")
  (#match? @fmt "(?i)^format$")
  (#match? @url "(?i)^'http://[a-z0-9]")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (exprCall entity: (identifier) @fmt args: (exprArgs . (literalString) @url))) @warn
  (#any-of? @prop "URL" "BaseURL")
  (#match? @fmt "(?i)^format$")
  (#match? @url "(?i)^'http://[a-z0-9]")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0|schemas\\.|w3\\.org"))
