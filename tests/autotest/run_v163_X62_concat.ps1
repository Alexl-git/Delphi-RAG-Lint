<#
  run_v163_X62_concat.ps1 -- 1.63 EXT163-FACTS row X6-2 (CONTRACTS-163 C1): table string_exprs, one row per PART
  of a string concatenation with >= 1 literal operand, or of a Format(...) call with a literal format string.
  RED on 1.61: the table does not exist.
  Expected (uConcat.pas): line 18 concat parts lit 'SELECT * FROM ' / param ATable (param_index 0) /
  lit ' WHERE ' / param AWhere (param_index 1, inside parentheses); line 23 format parts lit
  'TABLE=%s;WHERE=%s' (fmt_arg_index -1) / param T (0, fmt 0) / param W (1, fmt 1).
  Negative: line 28 `A + B` (no literal) has no row.  Positive control: ATable's param_index = 0 (the order the
  LOOKUP loader-role reader needs) and the parts come back in source order.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x62'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x62-concat') $work 'x62'
  $r = V163-Sql $Exe $i.Db "SELECT line AS ln, shape AS sh, part_index AS pi, part_kind AS pk, part_text AS pt, param_index AS px, fmt_arg_index AS fx FROM string_exprs ORDER BY line, part_index"
  V163-Check 'X6-2 string_exprs answers' $script:V163SqlOk 'query failed = table missing (1.61)'
  $got18 = (@($r) | Where-Object { [int]$_.ln -eq 18 } | ForEach-Object { "$($_.sh):$($_.pk):$($_.pt):$($_.px)" }) -join '|'
  V163-Check 'X6-2 line 18 concat parts in order' ($got18 -eq 'concat:lit:SELECT * FROM :-1|concat:param:ATable:0|concat:lit: WHERE :-1|concat:param:AWhere:1') "got=$got18"
  $got23 = (@($r) | Where-Object { [int]$_.ln -eq 23 } | ForEach-Object { "$($_.sh):$($_.pk):$($_.pt):$($_.px):$($_.fx)" }) -join '|'
  V163-Check 'X6-2 line 23 Format parts' ($got23 -eq 'format:lit:TABLE=%s;WHERE=%s:-1:-1|format:param:T:0:0|format:param:W:1:1') "got=$got23"
  V163-Check 'negative: line 28 A + B has no row' ($script:V163SqlOk -and @(@($r) | Where-Object { [int]$_.ln -eq 28 }).Count -eq 0) ''
}
finally { }
V163-Finish 'run_v163_X62_concat' $work -Keep:$KeepScratch
