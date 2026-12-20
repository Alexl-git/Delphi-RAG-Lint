; A credential written into the source (CWE-798, CWE-522):
;   (a) a URL literal with a user AND a password before the host: 'ftp://admin:pw@host/'
;   (b) one literal that holds a whole Authorization header line
;   (c) a literal value given to the header named Authorization: X['Authorization'] := 'Basic ...'
;       or AddValue('Authorization', 'Bearer ...')
; Silent: a value spliced or formatted in at run time ('http://' + User + ..., 'http://%s:%s@%s/'),
; a user name without a password, a port followed by a path, and placeholders (<password>, ${PWD},
; user:password@, ****, example.com hosts).
; The message never repeats the literal.
((literalString) @warn
  (#match? @warn "(?i)[a-z][a-z0-9+.-]+://[^ /:@'\"%<>{}()\\[\\]\\\\^*?#]*:([^ /@'\"%<>{}()\\[\\]\\\\^*?#]|%[0-9a-f][0-9a-f])+@")
  (#not-match? @warn "(?i)://(user|usr|username|userid|login|name|me|u|your[a-z_-]*|my[a-z_-]*):(password|passwd|passphrase|pass|pwd|pw|p|secret|token|x+|\\.+|your[a-z_-]*|my[a-z_-]*)@")
  (#not-match? @warn "(?i)@([a-z0-9-]+\\.)*example\\.(com|org|net)"))
((literalString) @warn
  (#match? @warn "(?i)\\bauthorization:\\s*(basic|bearer|digest|token|apikey)\\s+[a-z0-9+/=._~-]{8,}")
  (#not-match? @warn "(?i)(basic|bearer|digest|token|apikey)\\s+(x{4,}|\\.{3,}|your|my|access_?token|base64|token|credentials)"))
((assignment
   lhs: (exprSubscript
     args: (exprArgs . (literalString) @hdr .))
   rhs: (literalString) @val) @warn
  (#match? @hdr "(?i)^'(proxy-)?authorization'$")
  (#match? @val "[A-Za-z0-9+/=._~-]{8,}'$")
  (#not-match? @val "(?i)^'(basic|bearer|digest|token|apikey)?\\s*(x{4,}|\\.{3,}|your|my|access_?token|base64|token|credentials|basic'|bearer'|digest')"))
((exprCall
   args: (exprArgs . (literalString) @hdr . (literalString) @val)) @warn
  (#match? @hdr "(?i)^'(proxy-)?authorization'$")
  (#match? @val "[A-Za-z0-9+/=._~-]{8,}'$")
  (#not-match? @val "(?i)^'(basic|bearer|digest|token|apikey)?\\s*(x{4,}|\\.{3,}|your|my|access_?token|base64|token|credentials|basic'|bearer'|digest')"))
