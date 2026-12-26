; Decimal integer literals of 7 or more digits without a `_` separator are hard
; to read; Delphi 13 accepts digit separators (1_000_000). Hex ($...) and
; literals already containing `_` do not match the all-digits regex.
; FPFIX25-9: a number that is an identifier, not a magnitude, is exempt: a colour (`ZColor^[4, 5]:= 33619872`),
; a Category / Tag / Seed / Id, whether assigned or declared as a const of that name. A magnitude (a timeout, a cap)
; keeps firing.
; 2.8 PREC28-B: a const spelled as in a C header (isc_no_meta_update = 335544351) is a code, nobody reads its size.
((literalNumber) @warn
  (#match? @warn "^[0-9]{7,}$")
  (#not-in? @warn "assignment" "(?i)(colou?r|categor|seed|tag|id)")
  (#not-in? @warn "declConst" "(?i)(colou?r|categor|seed|tag|id)")
  (#not-in? @warn "declConst" "^[a-z][a-z0-9]*_[a-z0-9_]+$"))
