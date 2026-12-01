#Requires -Version 7.3
<#
  run_fieldrepo_lookup_local.ps1 -- 1.62 lane LOOKUP-LOCAL: the tier 1 / 2 fallback of the lookup source resolution
  (unit DRagLint.FieldRepo.LookupLocal; spec section 5.2).
    PART 1  builds and runs tests\fieldrepo\LookupLocalTests.dpr: probe + plan against the fixtures tier-not-set,
            tier2-table, tier2-query, tier2-module-setting, tier2-reuse (tests\fixtures\fieldrepo\lookupsrc\), byte-equal
            to each fixture's expected\ files; the plans are APPLIED into a work folder.
    PART 2  compiles each applied fixture with dcc64 and LOADS the form: the generated component exists with the class,
            table / SQL, ReadOnly and Connection of expected-load.txt. tier-not-set (nothing applied) is the control:
            the same loader must report the component as none.
  No engine needed. A missing Delphi toolchain or exe is a FAIL, never a skip. Counts dcc64 before each build (at most 3
  machine-wide; waits up to 20 min for a slot).

  Parameters:  -Repo repo root (default: two levels above this script)   -SkipBuild  run the test exe already on disk
#>
[CmdletBinding()]
param([string]$Repo = '',
      [switch]$SkipBuild)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
Write-Host '== v162 LOOKUP-LOCAL: lookup tier 1 / 2 generator ==' -ForegroundColor Cyan
$work = Join-Path $env:TEMP "drag-lint-v162-lookuplocal-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:Fails = 0
function Check($name, $ok, $detail = '') {
  if ($ok) { Write-Host "  PASS $name" -ForegroundColor Green }
  else { $script:Fails++; Write-Host "  FAIL $name $detail" -ForegroundColor Red }
}
function WaitForDccSlot {
  $n = 0
  while (@(Get-Process -Name dcc32, dcc64 -ErrorAction SilentlyContinue).Count -ge 3) {
    if ($n++ -ge 40) { return $false }
    Start-Sleep -Seconds 30
  }
  return $true
}
function Build($bat, $argText, $log) {
  if (-not (WaitForDccSlot)) { return 'no dcc slot (3 dcc64 running for 20 min)' }
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" ' + $argText + ' > "' + $log + '" 2>&1"') -Wait -NoNewWindow
  $l = Get-Content -LiteralPath $log -Raw
  if (($l -notmatch 'BUILD_EXITCODE=0') -or ($l -match '\[dcc\w*\] Error|: error |Error: E\d+')) { return 'BUILD FAILED, log ' + $log }
  return ''
}
try {
  $fx = Join-Path $Repo 'tests\fixtures\fieldrepo\lookupsrc'
  $exe = Join-Path $work 'LookupLocalTests.exe'
  if (-not $SkipBuild) {
    $err = Build (Join-Path $Repo 'build\_build_fieldrepo_lookuplocal_tests_local.bat') ('"' + $work + '"') (Join-Path $work 'build.log')
    Check 'U0 the unit tests build' ($err -eq '') $err
    if ($err) { exit 1 }
  }
  if (-not (Test-Path -LiteralPath $exe)) { Write-Host "FIELDREPO LOOKUP LOCAL: FAIL -- test exe not found: $exe" -ForegroundColor Red; exit 1 }
  $log = Join-Path $work 'run.log'
  $out = Join-Path $work 'applied'
  & { $ErrorActionPreference = 'Continue'; & $exe $fx $out *> $log }
  $code = $LASTEXITCODE
  Select-String -LiteralPath $log -Pattern '^FAIL' -Context 0, 6 | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red; $_.Context.PostContext | ForEach-Object { Write-Host "    $_" } }
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Check 'U1 unit tests' (($code -eq 0) -and $sum -and ($sum.Line -match 'fail=0\b')) ($(if ($sum) { $sum.Line } else { 'no SUMMARY line' }))
  if ($sum) { Write-Host "  $($sum.Line)" }
  # ---- part 2: compile and load the applied fixtures ----
  foreach ($name in 'tier-not-set', 'tier2-table', 'tier2-query', 'tier2-module-setting', 'tier2-reuse') {
    $dir = Join-Path $out $name
    $err = Build (Join-Path $Repo 'build\_build_fieldrepo_lookuplocal_form_local.bat') ('"' + $dir + '"') (Join-Path $dir 'b.log')
    Check "C1 $name compiles" ($err -eq '') $err
    if ($err) { continue }
    $got = ((& { $ErrorActionPreference = 'Continue'; & (Join-Path $dir 'App.exe') 2>&1 | ForEach-Object { "$_" } }) -join "`n").Trim()
    $want = ([IO.File]::ReadAllText((Join-Path (Join-Path $fx $name) 'expected-load.txt'))).Trim()
    Check "C2 $name loads: $want" ($got -ceq $want) "got: $got"
  }
  if ($script:Fails -gt 0) { Write-Host 'FIELDREPO LOOKUP LOCAL: FAIL' -ForegroundColor Red; exit 1 }
  Write-Host 'FIELDREPO LOOKUP LOCAL: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
