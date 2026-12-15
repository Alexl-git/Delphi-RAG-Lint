; Cookie readable from script (Sonar S3330, CWE-1004): a cookie object whose HttpOnly property
; is switched off -- lCookie.HttpOnly := False -- can be read by any script on the page, so an
; XSS flaw steals the session. WebBroker TCookie and Indy TIdCookie both carry HttpOnly. The
; object's text must name a cookie, so a same-named property elsewhere stays silent.
((assignment
   lhs: (exprDot lhs: (_) @obj rhs: (identifier) @prop)
   rhs: (kFalse)) @warn
  (#match? @obj "(?i)cookie")
  (#match? @prop "(?i)^httponly$"))
