; inline-declaration-explicit-type (1.67 RC-P, PRO-GAPS P3.2; SonarDelphi InlineVar/Const/LoopVarExplicitType):
; a style policy rule (type inference is legitimate, so it ships OFF). Reports
;   * `var X := Expr;` and `for var I := A to B` (the assignment's lhs is a varAssignDef without type:),
;   * `for var S in L` (the foreach iterator is a varAssignDef without type:),
;   * an inline `const C = 7;` (constInline without type:).
; Exempt: an initializer that is a constructor call naming its type on the same line
; (`var Q := TStringList.Create;`, `var L := TList<Integer>.Create;`, `var C := TFoo.CreateNamed(..)`),
; a type cast naming its type (`var K := TFoo(X);`, `var I := IFoo(X);`), `Default(TFoo)` and `X as TFoo`.
((assignment
   lhs: (varAssignDef !type) @warn
   rhs: (_) @rhs)
 (#not-match? @rhs "^\\s*[A-Za-z_][\\w.<>, ]*\\.Create\\w*\\s*(\\(|$)")
 (#not-match? @rhs "^\\s*([TI][A-Z]\\w*(<[^()]*>)?\\s*\\(|Default\\s*\\(|.*\\sas\\s+[A-Za-z_][\\w.<>, ]*$)"))
((foreach
   iterator: (varAssignDef !type) @warn))
((constInline !type) @warn)