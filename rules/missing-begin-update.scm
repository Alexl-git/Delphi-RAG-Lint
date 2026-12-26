; Items/Lines/Nodes.Add inside a loop repaints a visual list on every call.
; v152 NOISE2 (YADF NOTE-8): @ctl is the control expression (Cmb, Self.Cmb, Form.Lst), so the
; sidecar can drop a control constructed earlier in the same routine (Cmb := TComboBox.Create(..)):
; it is not on screen yet and an Add repaints nothing.
((exprCall
   entity: (exprDot
     lhs: (exprDot lhs: (_) @ctl rhs: (identifier) @list)
     rhs: (identifier) @verb)) @warn
  (#match? @list "^(?i)(Items|Lines|Nodes|Strings)$")
  ; FPFIX25-9: a non-visual list (TStringList, TCollection, TList) has no repaint to batch.
  (#not-declared-type? @ctl "(?i)^(System\\.Classes\\.|System\\.Generics\\.Collections\\.)?(TStringList|TCollection|TOwnedCollection|TObjectList|TList)(<.*)?$")
  ; 2.8 PREC28-B: a declared type without a word for a control in its name (Sec: TTraceSection) is a model object.
  (#not-declared-type? @ctl "(?i)^(?!.*(box|list|view|memo|edit|grid|tree|combo|radio|tab|menu|bar|panel|pane|form|frame|control|browser|outline)).*$")
  ; 2.8 PREC28-B: a menu has no BeginUpdate, an XML tree no screen.
  (#not-match? @ctl "(?i)(menu|^mnu|xml|^Self$)")
  (#not-declared-type? @ctl "(?i)^(Vcl\\.Menus\\.)?(TPopupMenu|TMainMenu|TMenuItem|TMenu)$")
  ; 2.8 PREC28-B: a loop that repaints or waits shows every line on purpose; the values of an enumeration are few.
  (#not-enclosing-text? @warn "loop" "(?i)(\\b(ProcessMessages|Update|Repaint|Refresh|Sleep)\\b|:=\\s*Low\\s*\\(\\s*T\\w+\\s*\\)\\s*to\\s+High\\s*\\()")
  ; 2.9: the list of a combo box is closed while it is filled: nothing repaints. The name tells it where the type does not.
  (#not-match? @ctl "(?i)(combo|popupbox|(^|\\.)(cb|cbx|cmb|cbo)[A-Z_]?)")
  (#not-declared-type? @ctl "(?i)combo")
  (#not-declared-type? @ctl "(?i)(listbox|listview|listcontrol|memo|richedit|tree|grid)")
  ; 2.9: a line that is followed by Exit or Break in its own begin..end is the only one the loop adds.
  (#not-enclosing-text? @warn "block" "(?i)^begin\\b(?:(?!\\bbegin\\b)[\\s\\S])*\\.(Add|AddObject|Append|Insert)\\s*\\([^;]*\\)\\s*;\\s*(Exit|Break)\\b")
  (#match? @verb "^(?i)(Add|AddObject|Append|Insert)$"))
; 2.9: a control that is declared as a list, whatever its name (cbNames: TListBox).
((exprCall
   entity: (exprDot
     lhs: (exprDot lhs: (_) @ctl rhs: (identifier) @list)
     rhs: (identifier) @verb)) @warn
  (#match? @list "^(?i)(Items|Lines|Nodes|Strings)$")
  ; FPFIX25-9: a non-visual list (TStringList, TCollection, TList) has no repaint to batch.
  (#not-declared-type? @ctl "(?i)^(System\\.Classes\\.|System\\.Generics\\.Collections\\.)?(TStringList|TCollection|TOwnedCollection|TObjectList|TList)(<.*)?$")
  ; 2.8 PREC28-B: a declared type without a word for a control in its name (Sec: TTraceSection) is a model object.
  (#not-declared-type? @ctl "(?i)^(?!.*(box|list|view|memo|edit|grid|tree|combo|radio|tab|menu|bar|panel|pane|form|frame|control|browser|outline)).*$")
  ; 2.8 PREC28-B: a menu has no BeginUpdate, an XML tree no screen.
  (#not-match? @ctl "(?i)(menu|^mnu|xml|^Self$)")
  (#not-declared-type? @ctl "(?i)^(Vcl\\.Menus\\.)?(TPopupMenu|TMainMenu|TMenuItem|TMenu)$")
  ; 2.8 PREC28-B: a loop that repaints or waits shows every line on purpose; the values of an enumeration are few.
  (#not-enclosing-text? @warn "loop" "(?i)(\\b(ProcessMessages|Update|Repaint|Refresh|Sleep)\\b|:=\\s*Low\\s*\\(\\s*T\\w+\\s*\\)\\s*to\\s+High\\s*\\()")
  (#declared-type? @ctl "(?i)(listbox|listview|listcontrol|memo|richedit|tree|grid)")
  (#not-declared-type? @ctl "(?i)combo")
  ; 2.9: a line that is followed by Exit or Break in its own begin..end is the only one the loop adds.
  (#not-enclosing-text? @warn "block" "(?i)^begin\\b(?:(?!\\bbegin\\b)[\\s\\S])*\\.(Add|AddObject|Append|Insert)\\s*\\([^;]*\\)\\s*;\\s*(Exit|Break)\\b")
  (#match? @verb "^(?i)(Add|AddObject|Append|Insert)$"))
