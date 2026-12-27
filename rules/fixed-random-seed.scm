; RandSeed := <literal> makes the Random sequence predictable (CWE-336, MSC32-C).
; Legitimate in tests and simulations that need reproducibility -- the rule is info for that
; reason. Randomize and a non-literal seed are silent.
((assignment
   lhs: (identifier) @name
   rhs: (literalNumber) @val) @warn
  (#eq? @name "RandSeed")
  (#not-in-scope-text? @warn "unit" "(?i)(TestFramework|DUnitX|TTestCase)"))
; 2.10: written with its unit, System.RandSeed := 42
((assignment
   lhs: (exprDot lhs: (identifier) @unit rhs: (identifier) @name)
   rhs: (literalNumber) @val) @warn
  (#eq? @unit "System")
  (#eq? @name "RandSeed")
  (#not-in-scope-text? @warn "unit" "(?i)(TestFramework|DUnitX|TTestCase)"))
; 2.5 FPFIX25-5: a unit that uses a test framework (DUnitX / DUnit) fixes the seed on purpose -- a reproducible failure is the
; point of the seed there. The rule stays for every other unit.
