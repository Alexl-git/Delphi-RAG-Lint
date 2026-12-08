<#
  run_v167_L1_SENTINEL.ps1 -- 1.67 lane L1-HASHED-167, TAILS row H-01 (MEASURE-168A incidental 1).
  MergeIncVariantV163Facts (src\core\DRagLint.Core.Indexer.pas) sets NewOrd := -1 ("no merged
  expression") and then called SeSeen.TryGetValue(..., NewOrd) as a bare statement: on a miss
  TDictionary.TryGetValue writes Default(Integer) = 0 into NewOrd, so member_string_writes would get
  expr_ordinal 0 (a real ordinal) instead of -1. The miss is unreachable from consistent parse
  input today (every ordinal routed to the fallback has its key in SeSeen), so the observable
  output cannot go RED; this runner pins the source shape instead.
  S1 positive control: the detector flags a synthetic bare TryGetValue on a sentinel-preset var.
  S2 the routine exists (the detector looks at real code, not at nothing).
  S3 no bare-statement TryGetValue inside MergeIncVariantV163Facts.
  S4 the SeSeen lookup's miss branch sets NewOrd back to -1.
  Exit 0 = all PASS.
#>
param([string]$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path)
$ErrorActionPreference = 'Stop'
$script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail) {
  if ($Ok) { Write-Host "PASS $Name" } else { Write-Host "FAIL $Name -- $Detail"; $script:Fail++ }
}
function Get-BareTryGetValue([string[]]$Lines) {
  @($Lines | Where-Object { $_ -match '^\s*[\w\.\[\]]+\.TryGetValue\(' })
}
function Get-RoutineBody([string[]]$Lines, [string]$Name) {
  $start = -1
  for ($i = 0; $i -lt $Lines.Count; $i++) {
    if ($Lines[$i] -match ('^\s*procedure\s+' + [regex]::Escape($Name) + '\s*\(')) { $start = $i; break }
  }
  if ($start -lt 0) { return ,@() }
  $out = New-Object System.Collections.Generic.List[string]
  for ($i = $start; $i -lt $Lines.Count; $i++) {
    $out.Add($Lines[$i])
    if ($i -gt $start -and $Lines[$i] -match '^end;') { break }
  }
  return ,$out.ToArray()
}

$synthetic = @('  NewOrd:= -1;', '              SeSeen.TryGetValue(Key, NewOrd);')
Check 'S1 detector flags a bare TryGetValue (positive control)' ((Get-BareTryGetValue $synthetic).Count -eq 1) 'detector found nothing'

$src = Join-Path $Root 'src\core\DRagLint.Core.Indexer.pas'
$lines = [IO.File]::ReadAllLines($src)
$body = Get-RoutineBody $lines 'MergeIncVariantV163Facts'
Check 'S2 MergeIncVariantV163Facts found' ($body.Count -gt 20) "body lines = $($body.Count)"

$bare = Get-BareTryGetValue $body
Check 'S3 no bare TryGetValue statement in MergeIncVariantV163Facts' ($bare.Count -eq 0) ("bare: " + (($bare | ForEach-Object { $_.Trim() }) -join ' || '))

$guarded = @($body | Where-Object { $_ -match 'if\s+not\s+SeSeen\.TryGetValue\(.*NewOrd\)\s+then\s+NewOrd\s*:=\s*-1' })
Check 'S4 SeSeen miss keeps the -1 sentinel' ($guarded.Count -eq 1) "guarded lookups = $($guarded.Count)"

if ($script:Fail -eq 0) { Write-Host 'RESULT: PASS'; exit 0 } else { Write-Host "RESULT: FAIL ($script:Fail)"; exit 1 }