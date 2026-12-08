; free-then-nil-to-freeandnil (1.67 RC-F1, research row #45): `X.Free;` immediately followed by
; `X := nil;` (same or next statement, same plain identifier) is FreeAndNil(X). Reported on the Free
; statement. A receiver that is not a plain identifier (`Obj.Child.Free`, `L[I].Free`: a property or an
; indexed item cannot be passed to FreeAndNil's const [ref] parameter), another statement in between,
; different names and `X.Destroy` stay silent. The coded fixer (DRagLint.Fix.V167.RCF1) is RISKY:
; FreeAndNil sets the variable to nil BEFORE the destructor runs.
(((statement (exprDot lhs: (identifier) @a rhs: (identifier) @f)) @warn . (assignment lhs: (identifier) @b rhs: (kNil)))
  (#match? @f "^(?i)Free$") (#eq? @a @b))