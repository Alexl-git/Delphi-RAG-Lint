; cast-before-free (1.67 RC-P, PRO-GAPS P3.4; nrodear StaticCodeAnalyser SCA123): a cast in front of Free.
;   * `TFoo(X).Free;` / `TFoo(X).Destroy;` -- a one-argument call whose callee looks like a type name
;     (T + upper-case letter) followed by .Free / .Destroy, AND whose argument is a variable / parameter / field
;     declared with a class-like type (T...): only then does the cast add nothing;
;   * `(X as TFoo).Free;` -- an as-cast: raises EInvalidCast before the object is freed (an operand declared as an
;     interface, I..., is skipped: an interface has no Free, the cast is needed).
; Silent: a call result (`GetFoo(X).Free`, `TryGet(X).Free` -- `Tr` is not T + upper case), a cast followed by
; any other method (`TFoo(X).Run`), and an operand that is not a class reference -- `TFoo(P)` with P: Pointer,
; `TObject(List[I])` on a TList, `TFoo(Node.Data)`: there the cast is what makes .Free compile (lane RC-P measured
; every such shape in DL's plugin and ORM3 as this kind). A field's type is known only with an index (the type
; oracle of lint-all); plain lint stays silent on it. 
;   * 2.7: 'FreeAndNil(TFoo(X))' of such a variable -- the same cast in the other way to free.
((statement
   (exprDot
     lhs: (exprCall
            entity: (identifier) @t
            args: (exprArgs . (identifier) @a .))
     rhs: (identifier) @f)) @warn
 (#match? @t "^T[A-Z]\\w*$")
 (#match? @f "^(?i)(Free|Destroy)$")
 (#declared-type? @a "^(\\w+\\.)*T\\w+$"))
((statement
   (exprDot
     lhs: (exprParens (exprBinary lhs: (_) @a operator: (kAs)))
     rhs: (identifier) @f)) @warn
 (#match? @f "^(?i)Free$")
 (#not-declared-type? @a "^(\\w+\\.)*I[A-Z]\\w*$"))
((statement
   (exprCall
     entity: (identifier) @f
     args: (exprArgs . (exprCall
            entity: (identifier) @t
            args: (exprArgs . (identifier) @a .)) .))) @warn
 (#match? @t "^T[A-Z]\\w*$")
 (#match? @f "^(?i)FreeAndNil$")
 (#declared-type? @a "^(\\w+\\.)*T\\w+$"))
