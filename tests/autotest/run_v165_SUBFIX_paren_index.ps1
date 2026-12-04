<#
  run_v165_SUBFIX_paren_index.ps1 -- 1.65 SUBFIX-165: a subscript whose index holds a parenthesised
  sub-expression keeps its element type.

  1.65 EXT165-RES X2/X3 let TypeCallHead (CallResolver) type a call/cast head it could not resolve by a
  library function result or a type-looking name (CastHeadReadsAsType). TypeCallHead took the FIRST '(' of the
  segment as the head's paren group, so `EWclassconv[(3 - 1)]` read as the "cast" EWclassconv(...)[] and
  `IDs[High(IDs)]` as IDs(...)[]: receiver_type_text 'EWclassconv.[]', member unbound, no ref_subscript_types.
  1.63 was right on the same source. The head must be ONE identifier directly before the '('.

  RED on 3ea20ef97 (1.65.0-alpha). CONTROLS (right on the base too): `EWclassconv[3 - fInspMode]`,
  `IDs[fConfLevel]`, the hard casts `PREWClassConv(P)^.SampCorr` / `PREWClassConv(P).CharClass` (call-head rung
  must stay). Library cast heads (X2/X3) are covered by run_v165_EXT165_RES.ps1.

  Usage: pwsh -File tests\autotest\run_v165_SUBFIX_paren_index.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-subfix-$PID",
  [switch]$KeepWorkDir
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false; $script:Passed = 0; $script:FailCount = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $n) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { $script:FailCount++; if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe  = (Resolve-Path $Exe).Path
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Fx   = Join-Path $Repo 'tests\fixtures\v165-subfix'
$AppSrc = Join-Path $WorkDir 'app'
New-Item -ItemType Directory -Force $AppSrc | Out-Null
Copy-Item "$Fx\*" $AppSrc
$Db  = Join-Path $WorkDir 'app.sqlite'
$Src = [IO.File]::ReadAllLines((Join-Path $AppSrc 'Inspplan.pas'))

function Sql([string]$Query) {
  $o = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $Db --query $Query --json 2>$null } | Out-String)
  $j = $null; try { $j = $o | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  if (-not $j) { return , @() }
  $names = @($j.columns | ForEach-Object { $_.name })
  $out = foreach ($r in @($j.rows)) {
    $h = [ordered]@{}
    for ($i = 0; $i -lt $names.Count; $i++) { $h[$names[$i]] = $r[$i] }
    [pscustomobject]$h
  }
  return , @($out)
}
function LineOf([string]$Stmt) {
  for ($i = 0; $i -lt $Src.Count; $i++) { if ($Src[$i].Trim() -eq $Stmt) { return $i + 1 } }
  throw "fixture statement not found: $Stmt"
}

try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $AppSrc --db $Db --library-db none *> "$Db.log" }
  Check 'fixture indexes' ($LASTEXITCODE -eq 0) "see $Db.log"

  $rows = Sql ("SELECT r.start_line AS l, r.kind AS k, r.name_text AS n, r.receiver_type_text AS rt, " +
               "s.name AS sym, (SELECT count(*) FROM ref_subscript_types t WHERE t.ref_id = r.id) AS st " +
               "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id " +
               "WHERE f.path LIKE '%Inspplan.pas' AND r.kind IN ('member-access', 'read') ORDER BY r.start_line, r.start_col")
  Check 'refs were read' ($rows.Count -gt 0)

  # statement, subscripted base ('' = no subscript), member, label
  $want = @(
    @('sscorr := EWclassconv[(3 - 1)].SampCorr;',                            'EWclassconv', 'SampCorr',  'paren literal index'),
    @('sscorr := EWclassconv[(3 - fInspMode)].CharClass;',                   'EWclassconv', 'CharClass', 'paren index with a field'),
    @('sscorr := EWclassconv[fConfLevel * 2 + (3 - fInspMode) * 4].SampCorr;', 'EWclassconv', 'SampCorr', 'paren sub-expression inside a longer index'),
    @('sscorr := IDs[High(IDs)].SampCorr;',                                  'IDs',         'SampCorr',  'intrinsic call in the index'),
    @('sscorr := EWclassconv[3 - fInspMode].SampCorr;',                      'EWclassconv', 'SampCorr',  'CONTROL no paren'),
    @('sscorr := IDs[fConfLevel].CharClass;',                                'IDs',         'CharClass', 'CONTROL dynamic array no paren'),
    @('sscorr := PREWClassConv(P)^.SampCorr;',                               '',            'SampCorr',  'CONTROL project hard cast ^ (call-head rung)'),
    @('sscorr := PREWClassConv(P).CharClass;',                               '',            'CharClass', 'CONTROL project hard cast implicit ^')
  )
  foreach ($w in $want) {
    $l = LineOf $w[0]
    $m = @($rows | Where-Object { $_.l -eq $l -and $_.k -eq 'member-access' -and $_.n -eq $w[2] })
    Check ("{0}: .{1} bound to REWClassConv.{1} (receiver typed)" -f $w[3], $w[2]) ($m.Count -eq 1 -and $m[0].sym -eq $w[2] -and $m[0].rt -match '^P?REWClassConv$') `
      ("line $l rows: " + (($m | ForEach-Object { "rt=$($_.rt) sym=$($_.sym)" }) -join '; '))
    if ($w[1]) {
      $b = @($rows | Where-Object { $_.l -eq $l -and $_.k -eq 'read' -and $_.n -eq $w[1] } | Select-Object -First 1)
      Check ("{0}: {1}[..] has a subscript type" -f $w[3], $w[1]) ($b.Count -eq 1 -and [int]$b[0].st -ge 1) `
        ("line $l st=" + ($b | ForEach-Object { $_.st }))
    }
  }
}
finally {
  if (-not $KeepWorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
Write-Host ("v165 SUBFIX paren-index: {0} passed, {1} failed" -f $script:Passed, $script:FailCount)
if ($script:Failed) { exit 1 } else { exit 0 }