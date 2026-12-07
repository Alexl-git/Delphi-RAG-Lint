# drag-lint 1.67 L2-TESTFIX T-01 -- runner of the dl-data-csv driver unit tests (src\tools\data-modules\csv\tests\CsvDriverTests.dpr).
#   1. deletes the previous CsvDriverTests.exe, builds it (Win64) from THIS checkout via build_csv_tests.bat -- a failed build is a
#      FAIL, never a run of the stale exe;
#   2. runs it with a NEW scratch root as arg 1 (the test creates and deletes it);
#   3. PASS = exit 0, "SUMMARY pass=N fail=0" and N >= -ExpectedPass (a vacuous run fails). REDFIX-167 measured 88 / 0.
# Exit 0 PASS, 1 FAIL. No python, no poll loop.
param([string]$Repo = '',
      [switch]$SkipBuild,
      [int]$ExpectedPass = 88)
$ErrorActionPreference = 'Stop'
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$work = Join-Path ([IO.Path]::GetTempPath()) ('csv-driver-tests-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$script:fail = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { Write-Host "PASS $name" } else { $script:fail++; Write-Host "FAIL $name $detail" -ForegroundColor Red }
}
function Invoke-Bat([string]$bat, [string]$log) {
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" > "' + $log + '" 2>&1"') -Wait -NoNewWindow
  $text = [IO.File]::ReadAllText($log)
  return ($text -match 'BUILD_EXITCODE=0') -and ($text -notmatch '\[dcc\w*\] Error|: error |Fatal: | Error: ')
}
# True when the SUMMARY line shows no failure and at least $Floor checks ran (the vacuous-run guard).
function Test-Summary([string]$Line, [int]$Floor) {
  if ($Line -notmatch '^SUMMARY pass=(\d+) fail=(\d+)$') { return $false }
  return ([int]$Matches[2] -eq 0) -and ([int]$Matches[1] -ge $Floor)
}
try {
  $dir = Join-Path $Repo 'src\tools\data-modules\csv\tests'
  $exe = Join-Path $dir 'bin\Win64\CsvDriverTests.exe'
  # control: the verdict function can fail (a failing run, a vacuous run, a garbled line)
  Check 'control: SUMMARY fail=1 is rejected' (-not (Test-Summary 'SUMMARY pass=88 fail=1' 88))
  Check 'control: SUMMARY below the floor is rejected' (-not (Test-Summary 'SUMMARY pass=3 fail=0' 88))
  Check 'control: SUMMARY at the floor is accepted' (Test-Summary 'SUMMARY pass=88 fail=0' 88)
  if (-not $SkipBuild) {
    if (Test-Path -LiteralPath $exe) { [IO.File]::Delete($exe) }
    Check 'build CsvDriverTests Win64' (Invoke-Bat (Join-Path $dir 'build_csv_tests.bat') (Join-Path $work 'build.log')) "see $work\build.log"
  }
  if (-not (Test-Path -LiteralPath $exe)) { Check 'CsvDriverTests.exe exists' $false $exe }
  else {
    $log = Join-Path $work 'run.log'
    & { $ErrorActionPreference = 'Continue'; & $exe (Join-Path $work 'scratch') *> $log }
    $code = $LASTEXITCODE
    Select-String -LiteralPath $log -Pattern '^FAIL' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
    $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY pass=\d+ fail=\d+$' | Select-Object -Last 1
    $line = if ($sum) { $sum.Line } else { '' }
    Check "CsvDriverTests (at least $ExpectedPass checks, 0 failed)" (($code -eq 0) -and (Test-Summary $line $ExpectedPass)) "[$line] exit=$code"
  }
} finally {
  if ($script:fail -gt 0) { Write-Host "work dir kept: $work" } else { [IO.Directory]::Delete($work, $true) }
}
if ($script:fail -gt 0) { Write-Host "FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0