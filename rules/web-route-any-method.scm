; A web route that accepts every HTTP method (Sonar S3752, CWE-352): a state-changing action
; reachable by GET can be triggered cross-site by a plain link or image tag. Name the methods.
; (a) WebBroker: Action.MethodType := mtAny. (This query reads the .pas only. The same rule id is also
;     reported on the unit's .dfm by a built-in checker: an action item with no MethodType line, which
;     is mtAny by default, or with MethodType = mtAny.)
((assignment
   lhs: (exprDot rhs: (identifier) @prop)
   rhs: (identifier) @val) @warn
  (#match? @prop "(?i)^methodtype$")
  (#match? @val "(?i)^mtAny$"))
; (b) Horse: THorse.All('/path', Handler) / App.All('/path', ..) -- a route string as the first
;     argument, so TList.All / an unrelated All(..) stays silent.
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . (literalString) @route (_))) @warn
  (#match? @m "^All$")
  (#match? @route "^'/"))
