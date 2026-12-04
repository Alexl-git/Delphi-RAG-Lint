<#
  run_v163_X2_include_body.ps1 -- 1.63 EXT163-PP row X2 (CONTRACTS-163 C1): an include that supplies a routine
  BODY (`procedure P; {$I Body.inc}`) or an EXPRESSION (`V = {$I Ver.inc};`) must not break the host's parse.
  RED on 1.61: the include is blanked 1:1 -> uBodyHost.pas(13,1) and uExprHost.pas(6,19) parse errors, and the
  symbols after it (uExprHost.W, uBodyHost.AfterBody's body) are lost.
  Positive control: fixture `inline` (same hosts, include text pasted in) parses with 0 errors -- the symbol
  list of `inc` must equal it (name, kind, start_line: no line shift).
  Negative: fixture `neg` (an include in a DECLARATION position) parses clean today and must stay so.
  Host errors only: the .inc fragments indexed on their own (Body.inc, Ver.inc) are not host errors.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x2'
$fx = Join-Path $repo 'tests\fixtures\v163\x2-include-body'
try {
  $inc = V163-Index $Exe (Join-Path $fx 'inc') $work 'inc'
  $inl = V163-Index $Exe (Join-Path $fx 'inline') $work 'inline'
  $neg = V163-Index $Exe (Join-Path $fx 'neg') $work 'neg'
  V163-Check 'positive control: inline hosts parse-errors=0' ($inl.Summary -match 'parse-errors=0') $inl.Summary
  foreach ($h in 'uBodyHost.pas', 'uExprHost.pas') {
    $diag = @(Get-Content $inc.Log | Where-Object { $_ -match 'DIAG:' -and $_ -match [regex]::Escape($h) -and $_ -match 'parse error' })
    V163-Check "X2 $h no parse error with the include" ($diag.Count -eq 0) ($(if ($diag.Count) { $diag[0].Trim() } else { '' }))
  }
  $q = "SELECT s.qualified_name AS qn, s.kind AS k, s.start_line AS ln FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE '%Host.pas' ORDER BY s.qualified_name, s.kind, s.start_line"
  $a = (V163-Sql $Exe $inc.Db $q | ForEach-Object { "$($_.qn)/$($_.k)/$($_.ln)" }) -join ','
  $b = (V163-Sql $Exe $inl.Db $q | ForEach-Object { "$($_.qn)/$($_.k)/$($_.ln)" }) -join ','
  V163-Check 'X2 host symbols equal the inline twin (no loss, no line shift)' ($a -eq $b) "inc=[$a] inline=[$b]"
  V163-Check 'X2 uExprHost.W survives the expression include' ($a -match 'uExprHost\.W/const/7') ''
  V163-Check 'negative: declaration-position include stays parse-errors=0' ($neg.Summary -match 'parse-errors=0') $neg.Summary
  $d = (V163-Sql $Exe $neg.Db "SELECT start_line AS ln FROM symbols WHERE qualified_name = 'uDeclHost.AfterDecl'" | ForEach-Object { $_.ln }) -join ','
  V163-Check 'negative: uDeclHost.AfterDecl stays at line 7' ($d -eq '7') "got=$d"
  # REVFIX B1 (REV-163b blocker 1): an include ENDING IN ',' right after '(' (enum, argument list,
  # array-const table) must not become '(0 b)' -- it stays blank, which parses in every one of those
  # positions (a '0' in an enum is a parse error even with its comma). After ',' the uses-list pass
  # already plants its identifier placeholder, so '(' is the shape that reached the expression fill.
  $cm = V163-Index $Exe (Join-Path $fx 'comma') $work 'comma'
  foreach ($h in 'uEnumHost.pas', 'uArgHost.pas', 'uArrHost.pas') {
    $diag = @(Get-Content $cm.Log | Where-Object { $_ -match 'DIAG:' -and $_ -match [regex]::Escape($h) -and $_ -match 'parse error' })
    V163-Check "B1 ${h}: comma-ending include is no parse error" ($diag.Count -eq 0) ($(if ($diag.Count) { $diag[0].Trim() } else { '' }))
  }
  $c = (V163-Sql $Exe $cm.Db "SELECT qualified_name AS qn FROM symbols WHERE qualified_name IN ('uEnumHost.TColorX.clBlue','uEnumHost.AfterEnum','uArgHost.AfterArgs','uArrHost.AfterArr') ORDER BY 1" | ForEach-Object { $_.qn }) -join ','
  V163-Check 'B1 symbols after the comma includes survive' ($c -eq 'uArgHost.AfterArgs,uArrHost.AfterArr,uEnumHost.AfterEnum,uEnumHost.TColorX.clBlue') "got=[$c]"
  # 1.65 EXT165-PP X8: Foo({$I two.inc}) with two.inc = '1, 2' -> arg_count 2 (was 1: one placeholder '0').
  # X9: the DLINC placeholder after ',' outside a uses clause must not become an enum_value / ref symbol;
  # an include ending ',' after ',' stays blank (clA, <blank> clRed, clBlue).
  $e5 = V163-Index $Exe (Join-Path $fx 'ext165') $work 'ext165'
  foreach ($h in 'uMultiHost.pas', 'uListHost.pas') {
    $diag = @(Get-Content $e5.Log | Where-Object { $_ -match 'DIAG:' -and $_ -match [regex]::Escape($h) -and $_ -match 'parse error' })
    V163-Check "X8/X9 ${h}: no parse error" ($diag.Count -eq 0) ($(if ($diag.Count) { $diag[0].Trim() } else { '' }))
  }
  $ac = (V163-Sql $Exe $e5.Db "SELECT c.arg_count AS n FROM call_arg_counts c JOIN files f ON f.id = c.file_id WHERE f.path LIKE '%uMultiHost.pas' AND c.call_line = 12" | ForEach-Object { $_.n }) -join ','
  V163-Check 'X8 Foo({$I two.inc}) arg_count is 2' ($ac -eq '2') "got=[$ac]"
  $dl = (V163-Sql $Exe $e5.Db "SELECT qualified_name AS qn FROM symbols WHERE name LIKE 'DLINC%'" | ForEach-Object { $_.qn }) -join ','
  V163-Check 'X9 no DLINC placeholder symbol' ($dl -eq '') "got=[$dl]"
  $en = (V163-Sql $Exe $e5.Db "SELECT s.name AS n FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE '%uListHost.pas' AND s.kind = 'enum_value' ORDER BY 1" | ForEach-Object { $_.n }) -join ','
  V163-Check 'X9 enum members are exactly clA,clBlue,clRed' ($en -eq 'clA,clBlue,clRed') "got=[$en]"
}
finally { }
V163-Finish 'run_v163_X2_include_body' $work -Keep:$KeepScratch
