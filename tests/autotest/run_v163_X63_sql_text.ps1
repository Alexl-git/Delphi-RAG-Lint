<#
  run_v163_X63_sql_text.ps1 -- 1.63 EXT163-FACTS row X6-3 (CONTRACTS-163 C1): table member_string_writes, one row
  per assignment of a string-valued right side to a member path (`Q.SQL.Text := ...`), value folded when every
  part is a literal or a constant declared in THIS file (complete = 1), else value '' and complete = 0.
  RED on 1.61: the table does not exist.
  Expected (uSqlText.pas): 22 literal; 23 file const C_SQL; 24 C_SQL + literal; 27-29 multi-line literal concat
  -> complete 1 with the folded text. 25 uSqlConst.C_OTHER (other unit) and 26 F() -> complete 0, value ''.
  Negative: F() is never folded.  Positive control: the plain literal row (22) is complete with the exact text.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x63'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x63-sql-text') $work 'x63'
  $r = V163-Sql $Exe $i.Db "SELECT w.line AS ln, w.target_text AS tt, w.name_text AS nm, w.value AS v, w.complete AS c FROM member_string_writes w JOIN files f ON f.id = w.file_id WHERE f.path LIKE '%uSqlText.pas' ORDER BY w.line"
  V163-Check 'X6-3 member_string_writes answers' $script:V163SqlOk 'query failed = table missing (1.61)'
  function At([int]$Ln) { $x = @(@($r) | Where-Object { [int]$_.ln -eq $Ln }); if ($x.Count -eq 1) { return "$($x[0].tt)|$($x[0].nm)|$($x[0].c)|$($x[0].v)" } return "rows=$($x.Count)" }
  $want = @{
    22 = 'Q.SQL.Text|Text|1|SELECT * FROM ORDERS'
    23 = 'Q.SQL.Text|Text|1|SELECT ID, NAME FROM CUSTOMER'
    24 = 'Q.SQL.Text|Text|1|SELECT ID, NAME FROM CUSTOMER WHERE ID = 1'
    25 = 'Q.SQL.Text|Text|0|'
    26 = 'Q.SQL.Text|Text|0|'
    27 = 'Q.SQL.Text|Text|1|SELECT A FROM ITEMS WHERE A > 0'
  }
  foreach ($ln in ($want.Keys | Sort-Object)) { V163-Check "X6-3 line $ln" ((At $ln) -eq $want[$ln]) "got=$(At $ln)" }
  # REVFIX B2 (REV-163b blocker 2): constants are scoped per routine over unit level. LoadA / LoadB each
  # declare a local cSQL -- each write folds to ITS OWN text (was: one file-wide map, last wins, so
  # line 26 carried B's SQL with complete = 1). A local var shadowing a unit constant is not foldable
  # (41); the unit constant itself still folds where nothing shadows it (46, positive control).
  $j = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x63-sql-scope') $work 'x63scope'
  $r = V163-Sql $Exe $j.Db "SELECT w.line AS ln, w.target_text AS tt, w.name_text AS nm, w.value AS v, w.complete AS c FROM member_string_writes w JOIN files f ON f.id = w.file_id WHERE f.path LIKE '%uSqlScope.pas' ORDER BY w.line"
  $want = @{
    26 = 'Q.SQL.Text|Text|1|SELECT * FROM A_TABLE'
    33 = 'Q.SQL.Text|Text|1|SELECT * FROM B_TABLE'
    41 = 'Q.SQL.Text|Text|0|'
    46 = 'Q.SQL.Text|Text|1|SELECT * FROM UNITLEVEL'
  }
  foreach ($ln in ($want.Keys | Sort-Object)) { V163-Check "B2 scoped const line $ln" ((At $ln) -eq $want[$ln]) "got=$(At $ln)" }
  # REV-163c item 10 (B2 order hole): TA's Sql (first, does not fold) then TB's Sql = '...' (folds).
  # The name must never fold: TA.Go's write stays incomplete (was: B's text, complete = 1).
  V163-Check 'B2 order: a non-foldable FIRST declaration still blocks a later fold (line 74)' ((At 74) -eq 'Q.SQL.Text|Text|0|') "got=$(At 74)"
  # REV-163c item 9 (B2 regression): Format(<routine-local const>, ...) still emits its string_exprs
  # rows, the same shape and part kinds as Format(<unit const>, ...) (line 88, positive control).
  $se = @(V163-Sql $Exe $j.Db "SELECT line AS ln, part_index AS pi, part_kind AS pk FROM string_exprs WHERE line IN (83, 88) ORDER BY line, part_index")
  $loc = (@($se | Where-Object { [int]$_.ln -eq 83 }) | ForEach-Object { "$($_.pi):$($_.pk)" }) -join ','
  $uni = (@($se | Where-Object { [int]$_.ln -eq 88 }) | ForEach-Object { "$($_.pi):$($_.pk)" }) -join ','
  V163-Check 'B2 fmt: the unit-level Format constant emits string_exprs (positive control, line 88)' ($uni -ne '') "unit=[$uni]"
  V163-Check 'B2 fmt: a routine-local Format constant emits the same string_exprs parts (line 83)' (($loc -ne '') -and ($loc -eq $uni)) "local=[$loc] unit=[$uni]"
  # 1.65 EXT165-PARSE (REV-163c, fixture tests\fixtures\v165\x65-parse-scope\uScope165.pas).
  # X6: an anonymous method is its own scope -- its const / var / parameters neither leak into the
  # enclosing routine (was: flattened, last wins: 44 carried the lambda's INNER_T, 57 lost the unit
  # constant) nor are missed inside it (was: 73 folded the unit constant through the lambda parameter).
  # X7: inside a method, a field / method / property of the class (or a same-file ancestor) named like a
  # unit constant hides it (was: 86 / 91 / 96 / 101 folded the unit text). Positive controls: 49 (the
  # lambda's own constant), 75 (unit constant outside the lambda), 106 (free routine folds cField).
  # B2 fixtures (no code change expected, GREEN before and after): nested routine own / inherited
  # constant (118 / 123 / 127), typed constant folds ($J- default, 134), forward-declared routine (148),
  # parameter shadowing a unit constant (153).
  $k = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v165\x65-parse-scope') $work 'x65scope'
  V163-Check 'x65 fixture parses clean' ($k.Summary -match 'parse-errors=0') $k.Summary
  $r = V163-Sql $Exe $k.Db "SELECT w.line AS ln, w.target_text AS tt, w.name_text AS nm, w.value AS v, w.complete AS c FROM member_string_writes w JOIN files f ON f.id = w.file_id WHERE f.path LIKE '%uScope165.pas' ORDER BY w.line"
  $want = @{
    44  = @('X6 outer const not overwritten by the lambda const', 'Q.SQL.Text|Text|1|SELECT * FROM OUTER_T')
    49  = @('X6 lambda folds its own const (control)', 'Q.SQL.Text|Text|1|SELECT * FROM INNER_T')
    57  = @('X6 lambda var does not hide the unit const outside it', 'Q.SQL.Text|Text|1|SELECT * FROM UNIT_NAME')
    63  = @('X6 lambda var hides the unit const inside it', 'Q.SQL.Text|Text|0|')
    73  = @('X6 lambda parameter hides the unit const', 'Q.SQL.Text|Text|0|')
    75  = @('X6 unit const outside the lambda (control)', 'Q.SQL.Text|Text|1|SELECT * FROM UNIT_NAME')
    86  = @('X7 class field hides the unit const', 'Q.SQL.Text|Text|0|')
    91  = @('X7 class method hides the unit const', 'Q.SQL.Text|Text|0|')
    96  = @('X7 class property hides the unit const', 'Q.SQL.Text|Text|0|')
    101 = @('X7 same-file ancestor field hides the unit const', 'Q.SQL.Text|Text|0|')
    106 = @('X7 free routine folds the unit const (control)', 'Q.SQL.Text|Text|1|SELECT * FROM UNIT_FIELD')
    118 = @('B2 nested routine folds its own const', 'Q.SQL.Text|Text|1|SELECT * FROM NEST_INNER')
    123 = @('B2 nested routine sees the outer routine const', 'Q.SQL.Text|Text|1|SELECT * FROM NEST_OUTER')
    127 = @('B2 outer routine not overwritten by the nested const', 'Q.SQL.Text|Text|1|SELECT * FROM NEST_OUTER')
    134 = @('B2 typed const folds', 'Q.SQL.Text|Text|1|SELECT * FROM TYPED')
    148 = @('B2 forward-declared routine folds its own const', 'Q.SQL.Text|Text|1|SELECT * FROM FWD')
    153 = @('B2 parameter hides the unit const', 'Q.SQL.Text|Text|0|')
  }
  foreach ($ln in ($want.Keys | Sort-Object)) { V163-Check "$($want[$ln][0]) (line $ln)" ((At $ln) -eq $want[$ln][1]) "got=$(At $ln)" }
}
finally { }
V163-Finish 'run_v163_X63_sql_text' $work -Keep:$KeepScratch
