; empty-argument-list (1.67 RC-F1, research row #41): a call written with an empty argument list `()`.
; Pascal style calls a routine without arguments without parentheses.
; The four patterns are mutually exclusive (callee shape + name); only P1 / P2 bind @safe, the capture the
; fix replaces the whole call with (`inherited Create()` -> `inherited Create`, `TFoo.Create()` ->
; `TFoo.Create`):
;   P1 `inherited X()` as a STATEMENT (an inherited call used as a value is P1b: reported, no fix -- a
;      function returning a procedural value can change meaning without its parentheses);
;   P2 `<expr>.Create()` (a constructor call: no procedural-value reading exists for it);
;   P3 `Foo()` on a bare identifier that has NO declared type in scope (a local / parameter / field of a
;      procedural type is silent: `P()` calls it, `P` alone can mean the pointer), not `F[A-Z]..` / `On[A-Z]..`
;      (fields, events) -- reported, no fix;
;   P4 `Obj.Method()` other than Create, not `F[A-Z]..` / `On[A-Z]..` -- reported, no fix.
; Calls with arguments never match (`!args`); a call on a call result (`GetF()()`) has an exprCall entity
; and matches nothing.
((statement (exprCall entity: (inherited) @safe !args) @warn))
((exprCall entity: (inherited) !args) @warn (#not-parent? @warn "statement"))
((exprCall entity: (exprDot rhs: (identifier) @ctor) @safe !args) @warn (#match? @ctor "^(?i)Create$"))
((exprCall entity: (identifier) @fn !args) @warn (#not-declared-type? @fn ".") (#not-match? @fn "^(F|On)[A-Z]"))
((exprCall entity: (exprDot rhs: (identifier) @m) !args) @warn (#not-match? @m "^(?i)Create$") (#not-match? @m "^(F|On)[A-Z]"))