; Case labels that are integer literals are harder to maintain than
; named constants. Consider defining a typed constant.
; Silent when the selector is a control's ItemIndex / TabIndex: the labels are
; the control's item positions (INBOX-orm3-server-153 Lane C, EWrkSLCT.pas:162
; `case rgr_InspMode.ItemIndex of 0: ... 1: ...`), not free numbers to name.
((case
  (caseCase
    label: (caseLabel
      (literalNumber) @lit))) @sel
  (#not-match? @sel "(?i)^case\\s+(?:(?!\\bof\\b)[^;])*?\\b(ItemIndex|TabIndex)\\s+of\\b"))