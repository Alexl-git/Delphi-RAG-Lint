; A connection string embedded in source (typically with credentials) is a
; hardcoded secret (CWE-798) and couples the build to one environment. Load it
; from configuration / a secret store. Matched by connection-string keywords.
;
; TIGHTENED 2026-08-10: a PLACEHOLDER is not a connection string. Both of this
; rule's hits on drag-lint's own source were the CLI describing its own usage --
;
;   Writeln('  drag-lint fb-snapshot --connection "Database=...;User=...;Password=...;DriverID=FB"')
;   ... and the matching 'required' error message
;
; -- i.e. the program TELLING A USER how to supply a connection string was
; reported as embedding one. Any literal whose keyword is immediately followed
; by '...' is documentation, not a secret; a real connection string has a value
; there. This keeps every genuine form (Password=hunter2) firing.
;
; TIGHTENED 2026-11-29 (v160 FP-ORM3) -- A KEYWORD WITH NO VALUE IS NOT A CONNECTION STRING.
; ORM3's service log line
;
;   SvcTrace('... DB=' + FPipeConfig.DatabasePath + ' Server=' + FPipeConfig.DatabaseServer + ...)
;   DbgLog(Format('NetUserGetInfo server=<%s> name=<%s> status=%d', [ServerW, NameW, Status]))
;
; carries no value at all: the literal ENDS at 'Server=' (the value is spliced from config) or the
; value is a Format placeholder (%s, <%s>). Nothing is hardcoded, so the match now requires a VALUE
; character after the keyword: not a quote (end of literal), not '%' and not '<' (placeholders).
; a literal that names a keyword WITH a value ('Data Source=.\SQLEXPRESS', 'Server=prod01;...', a password value) still fires.
; Fixture: tests\autotest\run_v160_fp_orm3.ps1 shape 4.
; TIGHTENED 2026-11-30 (v161 NITS) -- A DOUBLED-QUOTE VALUE IS A VALUE. Inside a Pascal literal a quoted
; password is written 'Password=''hunter2''': the char after '=' is an escaped quote, which the class below
; rejected as "end of literal", so the form was missed. The value may now open with '' followed by a value
; character; a lone '' + end of literal ('Password=''' + X: the value is spliced) and a placeholder still do not fire.
((literalString) @warn
; TIGHTENED 2.12: 'pwd=:pwd' is a parameter of an SQL statement, '/PASSWORD=password' the help text of a command line switch, and
; 'kbmMWServer=kbmMWCustomService' another word that ends in one of the keywords.
  (#match? @warn "(?i)(?<![a-z/-])(password|pwd|user id|uid|data source|initial catalog|server)=\\s*(?![a-z]+ [a-z]+)([^\\s'%<:]|''[^\\s'%<:])")
  (#not-match? @warn "(?i)(password|pwd|uid|user id|data source|initial catalog|server)=\\s*\\.\\.\\.")
  (#not-in-scope-text? @warn "unit" "(?i)(TestFramework|DUnitX|TTestCase)"))
; TIGHTENED 2026-12-23 (2.5 FPFIX25-5) -- TWO MORE NON-CONNECTION-STRINGS. (1) PROSE: a keyword whose "value" is two plain
; lower-case words (`SERVER=not walked: the trace stopped at [01]`, a notes line) is English, not a value an engine can parse.
; Judged per keyword (2.5 SQLINJNEG25): Password=hunter2 beside a prose Server=my box still fires.
; (2) A TEST UNIT (DUnitX / DUnit) builds literal connection strings to test the parameter builder; Server=LOCALHOST there is a
; fixture. Password=hunter2 / Server=prod01;... in a non-test unit still fire.
