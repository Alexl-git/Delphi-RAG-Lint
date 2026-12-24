; Case labels that are integer literals are harder to maintain than
; named constants. Consider defining a typed constant.
; Silent when the selector is a control's ItemIndex / TabIndex: the labels are
; the control's item positions (INBOX-orm3-server-153 Lane C, EWrkSLCT.pas:162
; `case rgr_InspMode.ItemIndex of 0: ... 1: ...`), not free numbers to name.
((case
  (caseCase
    label: (caseLabel
      (literalNumber) @lit))) @sel
  (#not-match? @sel "(?i)^case\\s+(?:(?!\\bof\\b)[^;])*?\\b(ItemIndex|TabIndex)\\s+of\\b")
  ; FPFIX25-9 (O-FP7): 0 / 1 / 2 are the natural values of an integer selector (a count, a flag, a
  ; state) -- no enum exists to name them. Every other literal label (case Code of 37211) still fires.
  (#not-any-of? @lit "0" "1" "2")
  ; 2.6 FPFIX26-2: silent when the case itself says what its numbers are -- a calendar selector (case Month of
  ; 4, 6, 9, 11) or a table that gives each number its own enum value or constant of the project (3: Result:= lvHigh).
  ; `case Status of 3: DoClose; 7: Reopen` and a number mapped to a library colour still fire.
  (#not-self-named-case? @sel))