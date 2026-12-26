; Decimal integer literals of 7 or more digits without a `_` separator are hard
; to read; Delphi 13 accepts digit separators (1_000_000). Hex ($...) and
; literals already containing `_` do not match the all-digits regex.
; FPFIX25-9: a number that is an identifier, not a magnitude, is exempt: a colour (`ZColor^[4, 5]:= 33619872`),
; a Category / Tag / Seed / Id, whether assigned or declared as a const of that name. A magnitude (a timeout, a cap)
; keeps firing.
; 2.8 PREC28-B: a const declared with a number that does not end in 000 is a code (isc_no_meta_update = 335544351),
; nobody reads its magnitude: in a const declaration only a round number is reported.
((literalNumber) @warn
  (#match? @warn "^[0-9]{7,}$")
  (#not-in? @warn "assignment" "(?i)(colou?r|categor|seed|tag|id)")
  (#not-in? @warn "declConst"))
((literalNumber) @warn
  (#match? @warn "^[0-9]{4,}000$")
  (#in? @warn "declConst")
  (#not-in? @warn "declConst" "(?i)(colou?r|categor|seed|tag|id)"))
