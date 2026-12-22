; 'for I := Count - 1 to 0 do' (ascending 'to' with a start that is >= the end by construction):
; the loop runs zero times, or once, because 'downto' was meant. Seen:
;   * the start is High(X), Length(X) - 1, X.Count - 1 or Count - 1 and the end is the literal 0
;   * both bounds are integer literals and the start is the greater ('for I := 10 to 1')
; Variable bounds ('for I := Lo to Hi') are left alone: their order is a runtime fact.
((for
   start: (assignment rhs: (_) @s)
   (kTo)
   end: (literalNumber) @e) @warn
  (#match? @s "(?i)^(High\\s*\\([^)]*\\)|Length\\s*\\([^)]*\\)\\s*-\\s*1|([A-Za-z_][\\w.]*\\.)?Count\\s*-\\s*1)$")
  (#eq? @e "0"))
((for
   start: (assignment rhs: (literalNumber) @s2)
   (kTo)
   end: (literalNumber) @e2) @warn
  (#match? @s2 "^[1-9][0-9]*$")
  (#eq? @e2 "0"))
((for
   start: (assignment rhs: (literalNumber) @s3)
   (kTo)
   end: (literalNumber) @e3) @warn
  (#match? @s3 "^([2-9]|[1-9][0-9]+)$")
  (#eq? @e3 "1"))
((for
   start: (assignment rhs: (literalNumber) @s4)
   (kTo)
   end: (literalNumber) @e4) @warn
  (#match? @s4 "^([3-9]|[1-9][0-9]+)$")
  (#eq? @e4 "2"))
((for
   start: (assignment rhs: (literalNumber) @s5)
   (kTo)
   end: (literalNumber) @e5) @warn
  (#match? @s5 "^([4-9]|[1-9][0-9]+)$")
  (#eq? @e5 "3"))
((for
   start: (assignment rhs: (literalNumber) @s6)
   (kTo)
   end: (literalNumber) @e6) @warn
  (#match? @s6 "^([5-9]|[1-9][0-9]+)$")
  (#eq? @e6 "4"))
((for
   start: (assignment rhs: (literalNumber) @s7)
   (kTo)
   end: (literalNumber) @e7) @warn
  (#match? @s7 "^([6-9]|[1-9][0-9]+)$")
  (#eq? @e7 "5"))
((for
   start: (assignment rhs: (literalNumber) @s8)
   (kTo)
   end: (literalNumber) @e8) @warn
  (#match? @s8 "^([7-9]|[1-9][0-9]+)$")
  (#eq? @e8 "6"))
((for
   start: (assignment rhs: (literalNumber) @s9)
   (kTo)
   end: (literalNumber) @e9) @warn
  (#match? @s9 "^([8-9]|[1-9][0-9]+)$")
  (#eq? @e9 "7"))
((for
   start: (assignment rhs: (literalNumber) @s10)
   (kTo)
   end: (literalNumber) @e10) @warn
  (#match? @s10 "^(9|[1-9][0-9]+)$")
  (#eq? @e10 "8"))
((for
   start: (assignment rhs: (literalNumber) @s11)
   (kTo)
   end: (literalNumber) @e11) @warn
  (#match? @s11 "^[1-9][0-9]+$")
  (#eq? @e11 "9"))
