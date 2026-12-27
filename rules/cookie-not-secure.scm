; Cookie sent without the Secure flag (Sonar S2092, CWE-614): a cookie object whose Secure
; property is switched off -- lCookie.Secure := False, Response.Cookies[0].Secure := False --
; travels over plain HTTP as well, so a network observer can read the session id. WebBroker
; TCookie and Indy TIdCookie / TIdCookieRFC2109 both carry Secure. The object's text must name
; a cookie (Cookie, Cookies[..]), so Secure on a connection or a transport stays silent.
((assignment
   lhs: (exprDot lhs: (_) @obj rhs: (identifier) @prop)
   rhs: (kFalse)) @warn
  (#match? @obj "(?i)cookie")
  (#match? @prop "(?i)^secure$"))
; 2.10: a variable of the type TCookie with another name
((assignment
   lhs: (exprDot lhs: (identifier) @obj rhs: (identifier) @prop)
   rhs: (kFalse)) @warn
  (#not-match? @obj "(?i)cookie")
  (#declared-type? @obj "(?i)^(Web\\.HTTPApp\\.|IdCookie\\.)?T(Id)?(Net)?Cookie(RFC\\d+)?$")
  (#match? @prop "(?i)^secure$"))
