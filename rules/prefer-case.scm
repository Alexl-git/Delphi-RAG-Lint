; if K = 1 then .. else if K = 2 then .. else if K = 3 then ..
; Three or more links comparing the SAME plain name with an ordinal-looking constant (number, #code,
; hex, or an identifier that is not a string/boolean literal). Such a chain is a case statement.
; Reported once, at the head of the chain (see exclude_if_preceded_by in the sidecar).
; FP-F3 (1.67): a case statement cannot select on a string. The chain stays silent when the compared
; name (a local / parameter the source declares, or anything the index type oracle types) or the
; first constant it is compared with is string-typed (MEASURE-ON: 23/36 FP, string[1] verdict codes
; and string constants such as NT_* / EV_* / LANE_*). The same holds for a float, Variant, pointer or object
; selector (Sender = Button1, re-sample: 1 FP), and a constant that is a member of a variable (c = SD.NameColumn,
; 1 FP) is no constant at all: a dotted right side reports only as a scoped enum / class constant (T<Name>.X).
; TAILS167 (1.67): a case label must be a constant, so the chain is silent when any compared-with side is a variable
; the source declares in an enclosing scope (local, parameter, inline var, unit var): Node.Symbol = DefProc. 2.8 PREC28-B:
; a field of the class (Pages.ActivePage = tshGeneral) and TypeInfo(T) are no constants either, nor is the result of a routine (Index = PosOf(X)). A field elsewhere or a
; global of another unit is not seen and still reports.
; 2.12: a class (X.ClassType = TButton), an object by the name of its type (Field: TField) and a member named ..String / ..Text / ..Caption are no ordinals.
((ifElse
   condition: (exprBinary lhs: (_) @v1 rhs: (_) @r1) @c1
   else: (ifElse
     condition: (exprBinary lhs: (_) @v2 rhs: (_) @r2) @c2
     else: (ifElse
       condition: (exprBinary lhs: (_) @v3 rhs: (_) @r3) @c3))) @warn
  (#match? @c1 "^[A-Za-z_][\\w.]*\\s*=\\s*([0-9$#]|[A-Za-z_])")
  (#match? @c2 "^[A-Za-z_][\\w.]*\\s*=\\s*([0-9$#]|[A-Za-z_])")
  (#match? @c3 "^[A-Za-z_][\\w.]*\\s*=\\s*([0-9$#]|[A-Za-z_])")
  (#eq? @v1 @v2) (#eq? @v2 @v3)
  (#not-declared-type? @v1 "^(string|ansistring|widestring|unicodestring|shortstring|rawbytestring|utf8string|string\\[\\d+\\]|tcaption|tfilename|single|double|extended|real|real48|currency|comp|tdatetime|tdate|ttime|variant|olevariant|pointer|tobject|tpersistent|tcomponent|tcontrol|twincontrol|tcustomcontrol|tgraphiccontrol)$")
  (#not-declared-type? @r1 "^(string|ansistring|widestring|unicodestring|shortstring|rawbytestring|utf8string|string\\[\\d+\\]|tcaption|tfilename|single|double|extended|real|real48|currency|comp|tdatetime|tdate|ttime|variant|olevariant|pointer|tobject|tpersistent|tcomponent|tcontrol|twincontrol|tcustomcontrol|tgraphiccontrol)$")
  (#not-match? @r1 "^(?!T[A-Z])[A-Za-z_]\\w*\\.")
  (#not-match? @r1 "^(?i)TypeInfo\\b")
  (#not-match? @r1 "^T[A-Z][a-z]\\w*$")
  (#not-match? @v1 "(?i)(^|\\.)\\w*(ClassType|ClassParent|String|Text|Caption)$")
  (#not-declared-type? @v1 "^t\\w*(field|control|component|form|frame|button|menuitem|action|tabsheet|treenode|column|edit|class)$")
  (#not-match? @r1 "^(?!(?i:Ord|Chr|Low|High|Succ|Pred|Abs|Round|Trunc|SizeOf|Integer|Cardinal|Byte|Word|Char|AnsiChar|WideChar)\\b|T[A-Z]\\w*\\()[A-Za-z_][\\w.]*\\s*\\(")
  (#not-own-field? @r1)
  (#not-declared-var? @r1) (#not-declared-var? @r2) (#not-declared-var? @r3))
((ifElse
   condition: (exprBinary lhs: (_) @v1 rhs: (_) @r1) @c1
   else: (ifElse
     condition: (exprBinary lhs: (_) @v2 rhs: (_) @r2) @c2
     else: (if
       condition: (exprBinary lhs: (_) @v3 rhs: (_) @r3) @c3))) @warn
  (#match? @c1 "^[A-Za-z_][\\w.]*\\s*=\\s*([0-9$#]|[A-Za-z_])")
  (#match? @c2 "^[A-Za-z_][\\w.]*\\s*=\\s*([0-9$#]|[A-Za-z_])")
  (#match? @c3 "^[A-Za-z_][\\w.]*\\s*=\\s*([0-9$#]|[A-Za-z_])")
  (#eq? @v1 @v2) (#eq? @v2 @v3)
  (#not-declared-type? @v1 "^(string|ansistring|widestring|unicodestring|shortstring|rawbytestring|utf8string|string\\[\\d+\\]|tcaption|tfilename|single|double|extended|real|real48|currency|comp|tdatetime|tdate|ttime|variant|olevariant|pointer|tobject|tpersistent|tcomponent|tcontrol|twincontrol|tcustomcontrol|tgraphiccontrol)$")
  (#not-declared-type? @r1 "^(string|ansistring|widestring|unicodestring|shortstring|rawbytestring|utf8string|string\\[\\d+\\]|tcaption|tfilename|single|double|extended|real|real48|currency|comp|tdatetime|tdate|ttime|variant|olevariant|pointer|tobject|tpersistent|tcomponent|tcontrol|twincontrol|tcustomcontrol|tgraphiccontrol)$")
  (#not-match? @r1 "^(?!T[A-Z])[A-Za-z_]\\w*\\.")
  (#not-match? @r1 "^(?i)TypeInfo\\b")
  (#not-match? @r1 "^T[A-Z][a-z]\\w*$")
  (#not-match? @v1 "(?i)(^|\\.)\\w*(ClassType|ClassParent|String|Text|Caption)$")
  (#not-declared-type? @v1 "^t\\w*(field|control|component|form|frame|button|menuitem|action|tabsheet|treenode|column|edit|class)$")
  (#not-match? @r1 "^(?!(?i:Ord|Chr|Low|High|Succ|Pred|Abs|Round|Trunc|SizeOf|Integer|Cardinal|Byte|Word|Char|AnsiChar|WideChar)\\b|T[A-Z]\\w*\\()[A-Za-z_][\\w.]*\\s*\\(")
  (#not-own-field? @r1)
  (#not-declared-var? @r1) (#not-declared-var? @r2) (#not-declared-var? @r3))