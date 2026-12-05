; cast-before-free (1.67 RC-P, PRO-GAPS P3.4; nrodear StaticCodeAnalyser SCA123): a cast in front of Free.
;   * `TFoo(X).Free;` / `TFoo(X).Destroy;` -- a one-argument call whose callee looks like a type name
;     (T + upper-case letter) followed by .Free / .Destroy;
;   * `(X as TFoo).Free;` -- an as-cast: raises EInvalidCast before the object is freed.
; Silent: a call result (`GetFoo(X).Free`, `TryGet(X).Free` -- `Tr` is not T + upper case), a cast followed by
; any other method (`TFoo(X).Run`). FreeAndNil(TFoo(X)) does not compile (const [ref] of a cast).
((statement
   (exprDot
     lhs: (exprCall
            entity: (identifier) @t
            args: (exprArgs . (_) .))
     rhs: (identifier) @f)) @warn
 (#match? @t "^T[A-Z]\\w*$")
 (#match? @f "^(?i)(Free|Destroy)$"))
((statement
   (exprDot
     lhs: (exprParens (exprBinary operator: (kAs)))
     rhs: (identifier) @f)) @warn
 (#match? @f "^(?i)Free$"))