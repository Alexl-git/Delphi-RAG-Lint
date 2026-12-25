; A routine named Is.. / Has.. / Can.. promises a yes/no answer; returning anything else
; surprises the caller. Procedures (no result type) are not flagged. Only the DECLARATION is
; reported: a definition (declProc nested in a defProc) is skipped, so a unit-level routine does
; not fire twice (interface + implementation).
((declProc
  name: (identifier) @n
  type: (_) @t) @warn
 (#match? @n "^(Is|Has|Can)[A-Z]")
 ; 2.8: BOOL is a yes/no answer, HRESULT carries S_OK / S_FALSE.
 (#not-match? @t "(?i)^(System\\.)?(Boolean|ByteBool|WordBool|LongBool|BOOL|HRESULT)$")
 ; FPFIX25-9: a Has/Is/Can FACTORY returns a predicate (a procedural type), not a flag:
 ; `function HasChildInSet(..): THasChildrenFn;` (ForwardStub.pas:103). A type named ...Fn / Func /
 ; Pred / Predicate / Proc / Callback / Handler / Event, or TFunc<..> / TPredicate<..>, is that shape.
 (#not-match? @t "(?i)(Fn|Func|Function|Pred|Predicate|Proc|Callback|Handler|Event)$|^(System\\.SysUtils\\.)?T(Func|Predicate|Proc|Action)<")
 (#not-in? @warn "defProc"))
