; CORS open to every origin (Sonar S5122, CWE-942): an HTTP response header
; Access-Control-Allow-Origin set to the literal '*' lets any web site read the answer with the
; visitor's browser. Covers the shapes WebBroker, Indy and Horse code uses:
; (a) a call with the header name and '*' as two literal arguments --
;     Response.SetCustomHeader('Access-Control-Allow-Origin', '*'),
;     AResponseInfo.CustomHeaders.AddValue('Access-Control-Allow-Origin', '*');
((exprCall
   args: (exprArgs . (literalString) @hdr . (literalString) @val)) @warn
  (#match? @hdr "(?i)^'access-control-allow-origin'$")
  (#match? @val "^'[*]'$"))
; (b) one literal 'Access-Control-Allow-Origin: *' or '...=*' -- CustomHeaders.Add(..);
((exprCall
   args: (exprArgs (literalString) @line)) @warn
  (#match? @line "(?i)^'access-control-allow-origin *[:=] *[*]'$"))
; (c) CustomHeaders.Values['Access-Control-Allow-Origin'] := '*';
((assignment
   lhs: (exprSubscript
     args: (exprArgs . (literalString) @hdr))
   rhs: (literalString) @val) @warn
  (#match? @hdr "(?i)^'access-control-allow-origin'$")
  (#match? @val "^'[*]'$"))
; (d) Horse CORS middleware: HorseCORS.AllowedOrigin('*').
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . (literalString) @val .)) @warn
  (#match? @m "(?i)^allowedorigins?$")
  (#match? @val "^'[*]'$"))
