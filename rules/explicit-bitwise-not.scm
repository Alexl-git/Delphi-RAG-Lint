; explicit-bitwise-not (1.67 RC-P, PRO-GAPS P3.3; SonarDelphi ExplicitBitwiseNot): `not <number literal>`
; (decimal or $hex) is a bitwise not evaluated in the literal's own type, which need not be the type the
; result meets (`W and not $0F` on a Word / Int64 / Cardinal). Boolean `not` never has a number literal operand;
; a typed operand (`not Byte($0F)` = exprCall) and a named constant (`not MASK` = identifier) stay silent.
; Not a compiler mirror: dcc warns (W1012) only when the result overflows a narrower target.
((exprUnary
   operator: (kNot)
   operand: (literalNumber)) @warn)