; A database connection that travels in clear text, or accepts whatever certificate the server shows
; (CWE-319 / CWE-295). Read: FireDAC connection parameters and ADO / ODBC / libpq connection strings.
; Only an EXPLICIT switch is reported: a parameter left at its default, or set from a variable, is silent.
; A connection string that names the local machine is silent.
; The same parameters stored in a .dfm are read by the form checker (DRagLint.V154.DFM).
; (a) a literal with a key that only databases use, or with Encrypt / UseSSL beside another connection
;     keyword (a bare 'Encrypt=False' may be an archive option).
((literalString) @warn
  (#match? @warn "(?i)\\bTrust ?Server ?Certificate\\s*=\\s*(yes|true|1)\\b|\\bUse Encryption for Data\\s*=\\s*(no|false|0)\\b|\\bWireCrypt\\s*=\\s*Disabled\\b|\\bSslMode\\s*=\\s*(disabled?|none|allow|prefer|preferred)\\b|\\bSSL_(WeakValidation|AllowInvHost)\\s*=\\s*(true|yes)\\b|\\b(Server|Data Source|Provider|Driver|DriverID|Initial Catalog)\\s*=.*[;' ](Encrypt|UseSSL)\\s*=\\s*(no|false|0|optional)\\b|[;'](Encrypt|UseSSL)\\s*=\\s*(no|false|0|optional)\\b.*\\b(Server|Data Source|Provider|Driver|DriverID|Initial Catalog)\\s*=")
  (#not-match? @warn "(?i)\\b(Server|Data Source|Host)\\s*=\\s*(localhost|127\\.|::1|\\(local|\\.[\\\\;'])"))
; (b) Connection.Params.Add('Encrypt=No')
((exprCall
   entity: (exprDot lhs: (_) @recv rhs: (identifier) @m)
   args: (exprArgs . (literalString) @warn .))
  (#match? @recv "(?i)(^|[.])[a-z]*Params$")
  (#match? @m "(?i)^(add|append)$")
  (#match? @warn "(?i)^'(Encrypt|UseSSL)\\s*=\\s*(no|false|0|optional)'$"))
; (c) Connection.Params.AddPair('Encrypt', 'No')
((exprCall
   entity: (exprDot lhs: (_) @recv rhs: (identifier) @m)
   args: (exprArgs . (_) @key . (_) @val .)) @warn
  (#match? @recv "(?i)(^|[.])[a-z]*Params$")
  (#match? @m "(?i)^AddPair$")
  (#match? @key "(?i)^('(Encrypt|UseSSL)'|S_FD_ConnParam_\\w+_(Encrypt|UseSSL))$")
  (#match? @val "(?i)^('(no|false|0|optional)'|S_FD_False)$"))
; (d) Connection.Params.Values['Encrypt'] := 'No'
((assignment
   lhs: (exprSubscript
     entity: (_) @recv
     args: (exprArgs . (_) @key .))
   rhs: (_) @val) @warn
  (#match? @recv "(?i)(^|[.])[a-z]*Params[.]Values$")
  (#match? @key "(?i)^('(Encrypt|UseSSL)'|S_FD_ConnParam_\\w+_(Encrypt|UseSSL))$")
  (#match? @val "(?i)^('(no|false|0|optional)'|S_FD_False)$"))
((assignment
   lhs: (exprSubscript
     entity: (_) @recv
     args: (exprArgs . (_) @key .))
   rhs: (_) @val) @warn
  (#match? @recv "(?i)(^|[.])[a-z]*Params[.]Values$")
  (#match? @key "(?i)^('SSL_(WeakValidation|AllowInvHost)'|S_FD_ConnParam_Mongo_SSL_(WeakValidation|AllowInvHost))$")
  (#match? @val "(?i)^('(yes|true|1)'|S_FD_True)$"))
; (e) the typed parameter objects: (Connection.Params as TFDPhysMSSQLConnectionDefParams).Encrypt := False
((assignment
   lhs: (exprDot lhs: (_) @recv rhs: (identifier) @prop)
   rhs: (_) @val) @warn
  (#match? @recv "(?i)TFDPhys\\w+ConnectionDefParams")
  (#match? @prop "(?i)^(Encrypt|UseSSL)$")
  (#match? @val "(?i)^False$"))
