<#
  run_v166_GH28.ps1 -- GitHub #28 (1.66 half): `query unit-usage --unit X` labelled the `uses` line of a .dpr
  (uses(program)) DEAD IMPORT and counted it in "N of M importing file(s)". A program file lists a unit to put
  it in the build; no reference is needed. RED on 1.65: "P.dpr uses(program) DEAD IMPORT", "0 of 2".
  1. unit B: P.dpr is labelled PROJECT FILE (not DEAD IMPORT); summary "0 of 1 importing file(s)" plus the
     project-file count; --json marks the P.dpr row "project_file": true.
  2. positive control: C.pas (uses B, references nothing) stays DEAD IMPORT, no project_file key.
  3. positive control: unit A, referenced from the .dpr main block, keeps its ref count ("1 of 1").
  The .dpk `contains` half of #28 needs an extraction change (parser walks only declUses) -> 1.68.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
function Run([string[]]$CliArgs) {
  $errF = Join-Path $work ('err-' + [Guid]::NewGuid().ToString('N').Substring(0, 6) + '.txt')
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @CliArgs 2> $errF }
  $rc = $LASTEXITCODE
  $e = @(Get-Content $errF -ErrorAction SilentlyContinue | Where-Object { $_ -notmatch '^\(loaded defaults' })
  return @{ Out = (@($o) -join "`n"); Err = ($e -join "`n"); Rc = $rc }
}$work = V163-NewWork 'gh28'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v166\gh28-unit-usage-dpr') $work 'gh28'
  V163-Check 'fixture indexed' ($i.Rc -eq 0) $i.Summary
  $r = Run @('query', 'unit-usage', '--unit', 'B', '--db', $i.Db)
  $dpr = @($r.Out -split "`n" | Where-Object { $_ -match 'P\.dpr' }) -join ''
  $c   = @($r.Out -split "`n" | Where-Object { $_ -match 'C\.pas' }) -join ''
  V163-Check 'P.dpr is not DEAD IMPORT' (($dpr -ne '') -and ($dpr -notmatch 'DEAD IMPORT')) "line=[$dpr]"
  V163-Check 'P.dpr is labelled PROJECT FILE' ($dpr -match 'PROJECT FILE') "line=[$dpr]"
  V163-Check 'control: C.pas stays DEAD IMPORT' ($c -match 'DEAD IMPORT') "line=[$c]"
  V163-Check 'summary counts 0 of 1 importing file(s) + 1 project file' (($r.Out -match '0 of 1 importing file\(s\)') -and ($r.Out -match '1 project file')) "out=[$($r.Out)]"
  $r = Run @('query', 'unit-usage', '--unit', 'B', '--json', '--db', $i.Db)
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  $jd = @($j | Where-Object { $_.file -match 'P\.dpr' })
  $jc = @($j | Where-Object { $_.file -match 'C\.pas' })
  V163-Check 'json: P.dpr row project_file = true' (($jd.Count -eq 1) -and ($jd[0].project_file -eq $true)) "out=[$($r.Out)]"
  V163-Check 'control json: C.pas row has no project_file' (($jc.Count -eq 1) -and ($null -eq $jc[0].project_file)) "out=[$($r.Out)]"
  $r = Run @('query', 'unit-usage', '--unit', 'A', '--db', $i.Db)
  V163-Check 'control: unit A referenced from the .dpr keeps 1 of 1' (($r.Out -match '1 ref\(s\)') -and ($r.Out -match '1 of 1 importing')) "out=[$($r.Out)]"
}
finally { }
V163-Finish 'run_v166_GH28' $work -Keep:$KeepScratch