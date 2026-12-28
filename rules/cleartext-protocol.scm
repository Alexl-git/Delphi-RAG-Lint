; Clear-text protocols other than http (Sonar S5332, CWE-319): an ftp:// or telnet:// URL
; literal passed to a call or assigned to a URL-like property, or a TIdFTP / TIdTelnet
; component created (both send credentials and data in clear text). http:// and TLS-off
; are cleartext-transport; SMTP / POP3 / IMAP UseTLS := utNoTLSSupport is cleartext-transport.
; sftp:// and ftps:// are fine. Loopback is not transport.
; (a) ftp:// or telnet:// literal as the first argument of any call (2.12: with a name behind it; 'ftp://' alone asks for the kind of a URL)
((exprCall
   args: (exprArgs . (literalString) @url)) @warn
  (#match? @url "(?i)^'(ftp|telnet)://[^']")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0"))
; (a2) 2.10: the literal starts a longer text: Http.Get('ftp://host/' + Name)
((exprCall
   args: (exprArgs . (exprBinary) @url)) @warn
  (#match? @url "(?i)^'(ftp|telnet)://")
  (#not-match? @url "(?i)^'[^']*(localhost|127\\.|::1|0\\.0\\.0\\.0)"))
; (b) ftp:// or telnet:// literal assigned to .URL / .BaseURL / .Host / .Location
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (literalString) @url) @warn
  (#any-of? @prop "URL" "BaseURL" "Host" "Location")
  (#match? @url "(?i)^'(ftp|telnet)://")
  (#not-match? @url "(?i)localhost|127\\.|::1|0\\.0\\.0\\.0"))
; (c) TIdFTP.Create / TIdTelnet.Create; an object whose UseTLS is set to one of the TLS modes speaks FTPS and is fine
((exprCall
   entity: (exprDot lhs: (identifier) @cls rhs: (identifier) @ctor)) @warn
  (#any-of? @cls "TIdFTP" "TIdTelnet")
  (#eq? @ctor "Create")
  (#not-harmless? @warn "tls-switched-on"))
