<#
  run_v165_X11_nested_include.ps1 -- 1.65 EXT165-PARSE row X11 (REV-163c "not established: nested includes"): an
  include that only forwards to a NESTED include (`{$I Outer.inc}` with Outer.inc = `{$I Inner.inc}`) must act
  like the depth-0 include of Inner.inc in the three filled positions -- a routine BODY, an EXPRESSION and a
  USES-list entry. IncludeUses skips every site with Depth <> 0 (MarkUsesListIncludes, MarkBodyExprIncludes),
  and the depth-0 site's own text is the blanked nested directive, so none of the three shapes is recognised.
  RED on 1.63 (probe 2026-12-02): uNestBody.pas(10,1) and uNestExpr.pas(6,22) parse errors, uNestExpr.W lost,
  uNestUses misses `Types`. The fix belongs to EXT165-PP (IncludeUses owner; REQUESTS.md v165).
  Positive control: fixture `one` (the same hosts including Inner*.inc directly, depth 0) gives the inline
  twin's symbols and uses today -- so the RED is the nesting, not the shapes.
  Reference: fixture `inline` (include text pasted in) -- symbols and uses must equal it.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x11'
$fx = Join-Path $repo 'tests\fixtures\v165\x11-nested-include'
try {
  $inl = V163-Index $Exe (Join-Path $fx 'inline') $work 'inline'
  $one = V163-Index $Exe (Join-Path $fx 'one') $work 'one'
  $inc = V163-Index $Exe (Join-Path $fx 'inc') $work 'inc'
  $q = "SELECT s.qualified_name AS qn, s.kind AS k, s.start_line AS ln FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE '%.pas' ORDER BY s.qualified_name, s.kind, s.start_line"
  $u = "SELECT u.unit_name AS n FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path LIKE '%uNestUses.pas' ORDER BY 1"
  function Syms($Db) { (V163-Sql $Exe $Db $q | ForEach-Object { "$($_.qn)/$($_.k)/$($_.ln)" }) -join ',' }
  function Uses($Db) { (V163-Sql $Exe $Db $u | ForEach-Object { $_.n }) -join ',' }
  function HostErr($Log, $HostFile) { @(Get-Content $Log | Where-Object { $_ -match 'DIAG:' -and $_ -match [regex]::Escape($HostFile) -and $_ -match 'parse error' }) }
  $sInl = Syms $inl.Db; $uInl = Uses $inl.Db
  V163-Check 'reference: inline hosts parse-errors=0' ($inl.Summary -match 'parse-errors=0') $inl.Summary
  V163-Check 'positive control: depth-0 include symbols equal the inline twin' ((Syms $one.Db) -eq $sInl) "one=[$(Syms $one.Db)] inline=[$sInl]"
  V163-Check 'positive control: depth-0 uses-list include yields Types' ((Uses $one.Db) -eq $uInl) "one=[$(Uses $one.Db)] inline=[$uInl]"
  foreach ($h in 'uNestBody.pas', 'uNestExpr.pas', 'uNestUses.pas') {
    $e = @(HostErr $inc.Log $h)
    V163-Check "X11 $h no parse error through a nested include" ($e.Count -eq 0) ($(if ($e.Count) { $e[0].Trim() } else { '' }))
  }
  $sInc = Syms $inc.Db
  V163-Check 'X11 nested-include host symbols equal the inline twin' ($sInc -eq $sInl) "inc=[$sInc] inline=[$sInl]"
  V163-Check 'X11 uNestExpr.W survives the nested expression include' ($sInc -match 'uNestExpr\.W/const/7') ''
  V163-Check 'X11 nested uses-list include yields Types' ((Uses $inc.Db) -eq $uInl) "inc=[$(Uses $inc.Db)] inline=[$uInl]"
}
finally { }
V163-Finish 'run_v165_X11_nested_include' $work -Keep:$KeepScratch
