; An UPDATE or DELETE statement held in ONE string literal with no WHERE touches every row of the
; table. Only a whole literal is judged: a concatenation (the exprBinary) is not a literalString, and
; SQL.Add('DELETE FROM T') followed by SQL.Add('WHERE ...') is never flagged because the text is
; assembled across calls. A deliberate full-table delete is legitimate - say so with dl:ok.
; UPDATE OR INSERT INTO .. MATCHING (Firebird) writes one row and takes no WHERE (2.9).
; (a) <query>.SQL.Text := '...'   and   <x>.CommandText := '...'
((assignment
  lhs: (exprDot
    lhs: (exprDot rhs: (identifier) @p)
    rhs: (identifier) @q)
  rhs: (literalString) @sql) @warn
 (#eq? @p "SQL")
 (#eq? @q "Text")
 (#match? @sql "(?is)^'\\s*(update(?!\\s+or\\s+insert\\b)|delete)\\b")
 (#not-match? @sql "(?i)\\bwhere\\b"))
((assignment
  lhs: (exprDot rhs: (identifier) @q)
  rhs: (literalString) @sql) @warn
 (#eq? @q "CommandText")
 (#match? @sql "(?is)^'\\s*(update(?!\\s+or\\s+insert\\b)|delete)\\b")
 (#not-match? @sql "(?i)\\bwhere\\b"))
; (a2, 2.9) Lines.Text := '...' where the source declares Lines as a string list. The list may hold any text, so the literal must
; have the shape of the statement: UPDATE T SET .., DELETE FROM T.
((assignment
  lhs: (exprDot
    lhs: (identifier) @o
    rhs: (identifier) @q)
  rhs: (literalString) @sql) @warn
 (#match? @q "^(?i)Text$")
 (#declared-type? @o "^(System\\.)?(Classes\\.)?(TStrings|TStringList|TWideStrings|TWideStringList)$")
 (#match? @sql "(?is)^'\\s*(update\\s+\\S+\\s+set\\s|delete\\s+from\\s+\\S+\\s*;?\\s*'$)")
 (#not-match? @sql "(?i)\\bwhere\\b"))
; (b) <x>.ExecSQL('...') / Execute('...') / ExecuteDirect('...')
((exprCall
  entity: (exprDot rhs: (identifier) @m)
  args: (exprArgs . (literalString) @sql)) @warn
 (#any-of? @m "ExecSQL" "Execute" "ExecuteDirect")
 (#match? @sql "(?is)^'\\s*(update(?!\\s+or\\s+insert\\b)|delete)\\b")
 (#not-match? @sql "(?i)\\bwhere\\b"))
; v151 WID-SCM: a statement built from concatenated LITERALS only ('DELETE FROM T' + #13#10 +
; ' SET A=1'). An identifier operand ('DELETE FROM ' + ATable) stays a non-hit (existing
; fixture ruling: the clause may arrive through a variable). ANY 'where' substring suppresses.
((assignment
  lhs: (exprDot
    lhs: (exprDot rhs: (identifier) @p)
    rhs: (identifier) @q)
  rhs: (exprBinary operator: (kAdd)) @sql) @warn
 (#eq? @p "SQL")
 (#eq? @q "Text")
 (#match? @sql "(?is)^'\\s*(update(?!\\s+or\\s+insert\\b)|delete)\\b")
 (#not-match? @sql "(?i)where")
 (#match? @sql "^('([^']|'')*'|#[0-9]+|\\s|[+])+$"))
((assignment
  lhs: (exprDot rhs: (identifier) @q)
  rhs: (exprBinary operator: (kAdd)) @sql) @warn
 (#eq? @q "CommandText")
 (#match? @sql "(?is)^'\\s*(update(?!\\s+or\\s+insert\\b)|delete)\\b")
 (#not-match? @sql "(?i)where")
 (#match? @sql "^('([^']|'')*'|#[0-9]+|\\s|[+])+$"))
