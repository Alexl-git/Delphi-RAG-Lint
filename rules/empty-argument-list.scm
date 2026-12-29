; empty-argument-list (1.67 RC-F1, research row #41): a call written with an empty argument list `()`.
; Pascal style calls a routine without arguments without parentheses.
; The four patterns are mutually exclusive (callee shape + name); only P1 / P2 bind @safe, the capture the
; fix replaces the whole call with (`inherited Create()` -> `inherited Create`, `TFoo.Create()` ->
; `TFoo.Create`):
;   P1 `inherited X()` as a STATEMENT (an inherited call used as a value is P1b: reported, no fix -- a
;      function returning a procedural value can change meaning without its parentheses);
;   P2 `<expr>.Create()` (a constructor call). As an argument or an assigned value the fix is certain only when no overload and
;      no target can take a routine (2.12, DRagLint.V312.CallTarget): with one, `F(TFoo.Create)` does not compile (E2250);
;   P3 `Foo()` on a bare identifier that has NO declared type in scope (a local / parameter / field of a
;      procedural type is silent: `P()` calls it, `P` alone can mean the pointer), not `F[A-Z]..` / `On[A-Z]..`
;      (fields, events) -- reported, no fix;
;   P4 `Obj.Method()` other than Create, not `F[A-Z]..` / `On[A-Z]..` -- reported, no fix.
; P3 / P4 are also silent when the routine tested the callee with `Assigned(X)` / `Assigned(Obj.X)` before the call (JSON
; exclude_if_preceded_by): that is a procedural variable / event declared out of sight (another unit), whose `()` is the
; idiomatic explicit call -- K4 on ORM3 CLIENT: 3 of 5 findings were `if Assigned(Hook) then Hook();` on globals of another unit.
; P3 is also silent when the routine text before the call declares the callee with a type (`Name: T` / `A, Name: T`): a
; parameter of an anonymous method or an inline var that declared-type? does not see (K4 on DL: 5 of 12 findings). That
; also covers a function's recursive `F()` inside `function F: T` (there `F` alone is the result variable).
;   P5 (2.7 CLAIMS27-A) a routine DECLARED with an empty list, 'procedure Foo();' -- reported, no fix.
; Calls with arguments never match (`!args`); a call on a call result (`GetF()()`) has an exprCall entity
; and matches nothing.
((statement (exprCall entity: (inherited) @safe !args) @warn))
((exprCall entity: (inherited) !args) @warn (#not-parent? @warn "statement"))
((exprCall entity: (exprDot rhs: (identifier) @ctor) @safe !args) @warn (#match? @ctor "^(?i)Create$"))
((exprCall entity: (identifier) @fn !args) @warn (#not-declared-type? @fn ".") (#not-match? @fn "^(F|On)[A-Z]") (#not-parent? @warn "exprCall" "entity"))
((exprCall entity: (exprDot rhs: (identifier) @m) !args) @warn (#not-match? @m "^(?i)Create$") (#not-match? @m "^(F|On)[A-Z]") (#not-parent? @warn "exprCall" "entity"))
((declProc args: (declArgs) @warn) (#match? @warn "^[(][[:space:]]*[)]$"))
