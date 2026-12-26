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
 ; 2.8: IAsyncOperation<Boolean> is the same answer later, ICriterion / TSpecification an answer still to be asked; the signature of a COM
 ; method or a DLL routine (safecall, stdcall, dispid) belongs to the other side.
 (#not-match? @t "(?i)Boolean|Criterion|Specification|Condition|Matcher")
 (#not-match? @warn "(?i)\\b(safecall|stdcall|dispid)\\b")
 (#not-in? @warn "defProc"))
