; `A := B; B := A;` -- a swap attempted without a temporary. After the first
; statement A already holds B's value, so the second assigns B to itself and
; the old A is lost. Reported on the second statement. Needs two ADJACENT
; sibling statements (the anchor between the patterns); an expression on the
; right-hand side (`B := A + 1`, intentional copy-then-derive) is not matched.
; 2.8: 'Field.AsString := Edit.Text; Edit.Text := Field.AsString' writes a value and shows what was stored: two
; objects and two different members are no swap.
(
  (assignment lhs: (_) @a rhs: (_) @b) @first
  .
  (assignment lhs: (_) @c rhs: (_) @d) @warn
  (#eq? @a @d)
  (#eq? @b @c)
  ; 2.10: X.P := V; V := X.P reads back what the setter of P made of V
  (#not-match? @first "^[^:]*[.][^:]*:=\\s*\\w+$")
  (#not-match? @first "^([\\w.]+)\\.(\\w+)\\s*:=\\s*(?!\\1\\.)[\\w.]+\\.(?!\\2\\b)\\w+$")
)
