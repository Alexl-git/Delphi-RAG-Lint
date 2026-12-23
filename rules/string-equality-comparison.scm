; '=' compares strings case-sensitively in Delphi; SameText is usually intended
; for case-insensitive comparison.
; HEURISTIC GUARD (v0.64.1): skip when EITHER operand is an obvious non-string
; literal -- a numeric integer/float/hex, nil, True, or False. When either
; operand matches, the expression is almost certainly not a string comparison.
; Full type-aware detection waits on the v0.65 type resolver.
; Implementation: match the @warn (full exprBinary text, e.g. "A = 42") and
; use not-match? on the whole expression text to exclude cases where the RHS or
; LHS is a standalone numeric/nil/bool token. The regex checks for a bare literal
; at the END of the expression (rhs) or at the START before '=' (lhs).
; "Bare" means surrounded only by spaces and/or the = sign, not inside a call.
((exprBinary
  operator: (_) @op) @warn
  (#eq? @op "=")
  (#not-match? @warn "= *(0|[1-9][0-9]*|[0-9]+[.][0-9]+|[$][0-9A-Fa-f]+|nil|Nil|NIL|true|True|TRUE|false|False|FALSE|-[0-9]+) *$")
  (#not-match? @warn "^ *(0|[1-9][0-9]*|[0-9]+[.][0-9]+|[$][0-9A-Fa-f]+|nil|Nil|NIL|true|True|TRUE|false|False|FALSE|-[0-9]+) *= ")
  ; v0.65.x: also skip when an operand is a quoted string/char literal with NO
  ; alphabetic characters (e.g. '+', '-', '0', '-.', #13). Case-insensitivity is
  ; irrelevant for such constants, so suggesting SameText is noise.
  ; 2.5 STREQFP25B: an escaped quote ('') inside the literal is not a letter either, so the literal
  ; '''' (one apostrophe) is exempt like '+'.
  (#not-match? @warn "= *('([^a-zA-Z']|'')*'|#[0-9]+|#[$][0-9A-Fa-f]+) *$")
  (#not-match? @warn "^ *('([^a-zA-Z']|'')*'|#[0-9]+|#[$][0-9A-Fa-f]+) *= ")
  ; v0.67: skip non-string TField / numeric accessors (.AsInteger / .AsLargeInt /
  ; .AsFloat / .AsBoolean ...) and enum-valued .State -- these are integer/enum
  ; comparisons, not case-sensitivity concerns. Full type-aware detection runs on
  ; the store path (check-ast --db / lint-all --db); this guards the no-store path.
  (#not-match? @warn "(?i)[.]As(Integer|Int64|LargeInt|Float|Boolean|Currency|DateTime|Extended|Single|Word|SmallInt|Byte|Cardinal|BCD|Bytes|Variant)")
  (#not-match? @warn "(?i)[.]State([^A-Za-z]|$)")
  ; 2.5 STREQFP25 (no-store path only; the store path types the operands): skip when an operand
  ; at the edge of the '=' is an Integer-returning RTL call (Length / Pos / PosEx / High / Low /
  ; Ord / SizeOf), an Integer-returning member (X.IndexOf(..) / LastIndexOf / IndexOfName /
  ; IndexOfObject) or an Integer property (X.Count / X.Length). Anchored at the '=' on purpose:
  ; a Length(..) NESTED in a string operand (Copy(S, 1, Length(T)) = T) still fires.
  (#not-match? @warn "(?i)= *((Length|Pos|PosEx|High|Low|Ord|SizeOf)[(].*[)]|[A-Za-z_][A-Za-z0-9_.]*[.](IndexOf|LastIndexOf|IndexOfName|IndexOfObject)[(].*[)]|[A-Za-z_][A-Za-z0-9_.]*[.](Count|Length)) *$")
  (#not-match? @warn "(?i)^ *((Length|Pos|PosEx|High|Low|Ord|SizeOf)[(].*[)]|[A-Za-z_][A-Za-z0-9_.]*[.](IndexOf|LastIndexOf|IndexOfName|IndexOfObject)[(].*[)]|[A-Za-z_][A-Za-z0-9_.]*[.](Count|Length)) *= ")
  ; 2.5 STREQFP25: skip when an operand is a named constant (INVALID_HANDLE_VALUE, TH32CS_SNAPPROCESS):
  ; A-Z / 0-9 / underscore only, starting with a letter, at least 4 characters or an underscore --
  ; the same rule the store path applies. A constant's value is exact by design.
  (#not-match? @warn "= *([A-Z][A-Z0-9_]{3,}|[A-Z][A-Z0-9]*_[A-Z0-9_]*) *$")
  (#not-match? @warn "^ *([A-Z][A-Z0-9_]{3,}|[A-Z][A-Z0-9]*_[A-Z0-9_]*) *= ")
  ; 2.5 STREQFP25B (no-store path; the store path types the operand): a Char is case-exact by
  ; definition. Skip a one-character literal compared with (a) a Char-named identifier (C, Ch, Chr,
  ; Char, CurCh, NextChar, Ch1 -- case-sensitive, so Branch / Match do not qualify) or (b) an
  ; element S[I] of a string-named variable (S, S1, Str, Txt, Text, Line, Src, Buf, Word, Tok,
  ; Token). 'Ch = S2' / 'S[I] = T' / a multi-character literal still fire.
  (#not-match? @warn "^ *(C|Ch|Chr|Char|[A-Za-z_]*Ch|[A-Za-z_]*Char|Ch[0-9]+|C[0-9]+|(S[0-9]?|Str|Txt|Text|Line|Src|Buf|Word|Tok|Token)[[][^]]*[]]) *= *'[^']' *$")
  (#not-match? @warn "^ *'[^']' *= *(C|Ch|Chr|Char|[A-Za-z_]*Ch|[A-Za-z_]*Char|Ch[0-9]+|C[0-9]+|(S[0-9]?|Str|Txt|Text|Line|Src|Buf|Word|Tok|Token)[[][^]]*[]]) *$"))
