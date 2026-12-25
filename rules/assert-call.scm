; Assert() with only a condition (and no message argument) produces an
; unhelpful 'Assertion failure' at runtime. 2.7: the arguments are counted (@msg is
; empty when there is no second one), so Assert(SameText(a, b)) is reported too.
((exprCall
  entity: (identifier) @callee
  args: (exprArgs . (_) . (_)? @msg)) @warn
  (#match? @callee "^(?i)Assert$")
  (#eq? @msg ""))
