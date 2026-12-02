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
}
finally { }
V163-Finish 'run_v163_X63_sql_text' $work -Keep:$KeepScratch
