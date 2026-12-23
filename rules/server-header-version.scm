; Server header discloses the product version (Sonar S5689, CWE-200): a literal Server /
; X-Powered-By value with a version number ('MyApp/2.4.1') tells an attacker which known
; vulnerabilities to try. A product name with no version, and an IP address, stay silent.
; (a) AResponseInfo.Server := 'MyApp/2.4' / Response.Server := .. / IdHTTPServer.ServerSoftware := ..
;     (the object must be a response, so FDConnection.Params.Server := host is not matched)
((assignment
   lhs: (exprDot lhs: (_) @obj rhs: (identifier) @prop)
   rhs: (literalString) @val) @warn
  (#match? @obj "(?i)(response|responseinfo)$")
  (#match? @prop "(?i)^server$")
  (#match? @val "^'[A-Za-z][^']*[0-9]+\\.[0-9]+"))
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (literalString) @val) @warn
  (#match? @prop "(?i)^serversoftware$")
  (#match? @val "^'[A-Za-z][^']*[0-9]+\\.[0-9]+"))
; (b) Response.SetCustomHeader('Server', 'MyApp/2.4') / CustomHeaders.AddValue('X-Powered-By', ..)
((exprCall
   args: (exprArgs . (literalString) @hdr . (literalString) @val)) @warn
  (#match? @hdr "(?i)^'(server|x-powered-by)'$")
  (#match? @val "^'[A-Za-z][^']*[0-9]+\\.[0-9]+"))
; (c) CustomHeaders.Values['Server'] := 'MyApp/2.4'
((assignment
   lhs: (exprSubscript
     args: (exprArgs . (literalString) @hdr))
   rhs: (literalString) @val) @warn
  (#match? @hdr "(?i)^'(server|x-powered-by)'$")
  (#match? @val "^'[A-Za-z][^']*[0-9]+\\.[0-9]+"))
