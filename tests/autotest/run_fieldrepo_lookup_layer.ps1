#Requires -Version 7.3
<#
  run_fieldrepo_lookup_layer.ps1 -- builds and runs the tier 3 lookup layer tests (1.62 lane LOOKUP-LAYER: the interface unit is byte-equal to the golden fixture and to ORM3 CLIENT DLLookupLayerIntf.pas, wire line / region, PlanLookupLayer, probe + plan callbacks)
  (tests\fieldrepo\LookupLayerTests.dpr; unit DRagLint.FieldRepo.LookupLayer). No engine needed.

  A MISSING Delphi toolchain or test exe is a FAIL here, never a skip. Exit 0 only when the
  SUMMARY line reports fail=0 and the process exit code is 0.

  Also drives the verb repo gen-lookup-layer through drag-lint.exe (dry run, --apply, unchanged, --json, the COMMON\OBJECTS refusal, a missing --client-dir).

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -Exe        drag-lint.exe for the verb part (default: src\cli\Win64\Debug\drag-lint.exe of -Repo)
    -SkipBuild  run the exe already on disk
    -SkipVerb   only the unit tests (a missing drag-lint.exe is otherwise a FAIL)
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Exe = '',
      [switch]$SkipBuild,
      [switch]$SkipVerb)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
Write-Host '== v162 LOOKUP-LAYER: tier 3 lookup layer tests ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_lookuplayer_tests_local.bat'
$bin = Join-Path $Repo 'tests\fieldrepo\LookupLayerTests.exe'
$work = Join-Path $env:TEMP "drag-lint-v162-lookuplayer-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
try {
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "FIELDREPO LOOKUP LAYER: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "FIELDREPO LOOKUP LAYER: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "FIELDREPO LOOKUP LAYER: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  # the exe links the index units: sqlite + tree-sitter DLLs sit beside it (this checkout's dll-win64, else the main tree's)
  foreach ($dllDir in @((Join-Path $Repo 'third_party\dll-win64'), 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64')) {
    if (Test-Path -LiteralPath (Join-Path $dllDir 'sqlite3.dll')) {
      foreach ($d in 'sqlite3.dll','tree-sitter.dll','tree-sitter-delphi13.dll','tree-sitter-dfm.dll') { Copy-Item -LiteralPath (Join-Path $dllDir $d) -Destination (Split-Path $bin) -Force }
      break
    }
  }
  $log = Join-Path $work 'run.log'
  $orm3File = 'C:\Projects\DB\ORM3\CLIENT\DLLookupLayerIntf.pas'  # parity target (read only); the exe checks it only when it exists
  $orm3Arg = if (Test-Path -LiteralPath $orm3File) { @($orm3File) } else { @() }
  & { $ErrorActionPreference = 'Continue'; & $bin @orm3Arg *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $skips = @(Select-String -LiteralPath $log -Pattern '^SKIP')
  if ($skips.Count -gt 0) { Write-Host ("FIELDREPO LOOKUP LAYER: FAIL -- $($skips.Count) SKIP line(s): a skipped check is a vanished regression pin") -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'FIELDREPO LOOKUP LAYER: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'FIELDREPO LOOKUP LAYER: FAIL' -ForegroundColor Red; exit 1 }
  if (-not $SkipVerb) {
    if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
    if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FIELDREPO LOOKUP LAYER: FAIL -- drag-lint.exe not found: $Exe" -ForegroundColor Red; exit 1 }
    $vfail = 0
    function Test-Check([string]$name, [bool]$ok, [string]$detail = '') {
      if ($ok) { Write-Host "  PASS $name" } else { Write-Host "  FAIL $name $detail" -ForegroundColor Red; $script:vfail++ }
    }
    function Invoke-Verb([string[]]$a) {
      $o = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } }
      [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($o -join "`n") }
    }
    $repoFile = Join-Path $work 'r.dlrepo'
    $cdir = Join-Path $work 'client'
    $golden = Join-Path $Repo 'tests\fieldrepo\fixtures\lookupsrc\tier3-interface\DLLookupLayerIntf.pas'
    New-Item -ItemType Directory -Path $cdir -Force | Out-Null
    $null = Invoke-Verb @('repo', 'init', '--repo', $repoFile)
    $unitFile = Join-Path $cdir 'DLLookupLayerIntf.pas'
    $r = Invoke-Verb @('repo', 'gen-lookup-layer', '--repo', $repoFile, '--client-dir', $cdir)
    Test-Check 'V1 dry run exit 0' ($r.Code -eq 0) $r.Text
    Test-Check 'V1 dry run lists the new unit, the project line, the owner step, the summary' (($r.Text -match "(?m)^new .*DLLookupLayerIntf\.pas") -and ($r.Text -match 'add to project: ') -and ($r.Text -match 'owner step: register an IDLLookupLayer implementation') -and ($r.Text -match '1 new, 0 changed, 0 unchanged; 1 owner steps; dry run')) $r.Text
    Test-Check 'V1 dry run writes nothing' (-not (Test-Path -LiteralPath $unitFile))
    $r = Invoke-Verb @('repo', 'gen-lookup-layer', '--repo', $repoFile, '--client-dir', $cdir, '--apply')
    Test-Check 'V2 --apply exit 0, 1 written' (($r.Code -eq 0) -and ($r.Text -match '1 written')) $r.Text
    $same = (Test-Path -LiteralPath $unitFile) -and ([IO.File]::ReadAllBytes($unitFile).Length -gt 0) -and (-not (Compare-Object ([IO.File]::ReadAllBytes($unitFile)) ([IO.File]::ReadAllBytes($golden))))
    Test-Check 'V2 the written unit is byte-equal to the golden fixture' $same
    $r = Invoke-Verb @('repo', 'gen-lookup-layer', '--repo', $repoFile, '--client-dir', $cdir)
    Test-Check 'V3 second run: unchanged' (($r.Code -eq 0) -and ($r.Text -match '0 new, 0 changed, 1 unchanged')) $r.Text
    $r = Invoke-Verb @('repo', 'gen-lookup-layer', '--repo', $repoFile, '--client-dir', $cdir, '--json')
    $j = $null; try { $j = $r.Text | ConvertFrom-Json | ForEach-Object { $_ } } catch { $j = $null }
    Test-Check 'V4 --json: one object with summary.unchanged = 1 and the owner step' (($null -ne $j) -and ($j.summary.unchanged -eq 1) -and ($j.verb -eq 'gen-lookup-layer') -and ($j.ownerSteps.Count -eq 1)) $r.Text
    $bad = Join-Path $work 'proj\COMMON\OBJECTS'
    $r = Invoke-Verb @('repo', 'gen-lookup-layer', '--repo', $repoFile, '--client-dir', $bad, '--impl', 'orm3')
    Test-Check 'V5 --impl orm3 in COMMON\OBJECTS: exit 1 naming the folder' (($r.Code -eq 1) -and ($r.Text -match 'COMMON.OBJECTS')) $r.Text
    $r = Invoke-Verb @('repo', 'gen-lookup-layer', '--repo', $repoFile)
    Test-Check 'V6 no --client-dir: exit 1' (($r.Code -eq 1) -and ($r.Text -match 'client-dir')) $r.Text
    $r = Invoke-Verb @('repo', 'no-such-verb', '--repo', $repoFile)
    Test-Check 'V7 the sub-verb list names gen-lookup-layer' ($r.Text -match 'gen-lookup-layer') $r.Text
    if ($vfail -gt 0) { Write-Host "FIELDREPO LOOKUP LAYER: FAIL -- $vfail verb check(s)" -ForegroundColor Red; exit 1 }
  }
  Write-Host 'FIELDREPO LOOKUP LAYER: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
