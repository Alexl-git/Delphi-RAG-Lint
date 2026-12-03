<#
  run_dltester.ps1 -- battery adapter for the Delphi tester exes (PLAN-DTEST 3.4 phase 1).

  Runs ONE DLTesterN.exe shard (a DUnitX category or fixture filter), reads its NUnit XML
  and prints one line per test in the battery's own shape:
      [PASS] <Fixture>.<Test>
      [FAIL] <Fixture>.<Test>  <message>
  then `DLTESTER <Tester> shard=<filter> tests=<n> pass=<p> fail=<f> seconds=<s>` and PASS / FAIL.
  Exit: 0 all passed, 1 a test failed or errored, 2 the exe is missing / crashed / wrote no XML.

  BUILD ONCE, RUN MANY: shards of the same tester run in parallel, so they must not build.
  The battery's prepare step runs build_dltester.ps1 once; each shard runs with -NoBuild.
  Standalone (no -NoBuild) this script builds first (incremental, ~10 s).

  Usage:
    pwsh -File tests\dltester\run_dltester.ps1 [-Tester DLTester1] [-Include selftest,ported] [-Run DLT.Ported.DocCap] [-Exe <drag-lint.exe>] [-NoBuild]
  -Include : DUnitX categories (comma list); default = every test of the tester.
  -Run     : fixture / test names (DUnitX --run), e.g. a unit name or Unit.TClass.Test.
  -Exe     : the black-box engine for process-route tests (sets DLTESTER_ENGINE_EXE).
#>
[CmdletBinding()]
param(
  [string] $Tester  = 'DLTester1',
  [string] $Include = '',
  [string] $Run     = '',
  [string] $Exe     = '',
  [switch] $NoBuild,
  [int]    $TimeoutMin = 30
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$testerExe = Join-Path $PSScriptRoot "Win64\Debug\$Tester.exe"
if (-not $NoBuild) {
  & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'build_dltester.ps1') -Tester $Tester -Repo $repo
  if ($LASTEXITCODE -ne 0) { Write-Host "FATAL: $Tester did not build" -ForegroundColor Red; exit 2 }
}
if (-not (Test-Path -LiteralPath $testerExe)) { Write-Host "FATAL: $testerExe not found (run build_dltester.ps1)" -ForegroundColor Red; exit 2 }
# A machine drag-lint.json beside -Exe would outrank the ported guards' fixtures (run_hermetic_engine_guard H1): run a manifest-less copy.
if ($Exe) { . (Join-Path $repo 'tests\autotest\lib\HermeticEngine.ps1'); $env:DLTESTER_ENGINE_EXE = Get-HermeticEngine $Exe }

$work = Join-Path ([IO.Path]::GetTempPath()) ("dltester-run-{0}-{1}" -f $PID, [guid]::NewGuid().ToString('N').Substring(0, 8))
[void][IO.Directory]::CreateDirectory($work)
try {
  $xml = Join-Path $work 'results.xml'
  $argv = @('--exitbehavior:Continue', "--xml:$xml")
  if ($Include) { $argv += "--include:$Include" }
  if ($Run)     { $argv += "--run:$Run" }
  $shard = if ($Include) { $Include } elseif ($Run) { $Run } else { 'all' }
  $log = Join-Path $work 'console.log'
  $sw = [Diagnostics.Stopwatch]::StartNew()
  # Neutral cwd: no drag-lint.json above it.
  $p = Start-Process -FilePath $testerExe -ArgumentList $argv -WorkingDirectory $work -NoNewWindow -PassThru `
         -RedirectStandardOutput $log -RedirectStandardError "$log.err"
  $null = $p.Handle
  if (-not $p.WaitForExit($TimeoutMin * 60 * 1000)) {
    & taskkill.exe /T /F /PID $p.Id | Out-Null
    Write-Host "FATAL: $Tester shard=$shard exceeded $TimeoutMin min (killed with its tree)" -ForegroundColor Red
    exit 2
  }
  $code = $p.ExitCode
  if (-not (Test-Path -LiteralPath $xml)) {
    Write-Host "FATAL: $Tester exit=$code wrote no XML" -ForegroundColor Red
    Get-Content -LiteralPath $log, "$log.err" -ErrorAction SilentlyContinue | Select-Object -Last 15 | ForEach-Object { Write-Host "  $_" }
    exit 2
  }
  [xml]$doc = [IO.File]::ReadAllText($xml)
  $pass = 0; $fail = 0
  foreach ($tc in @($doc.SelectNodes('//test-case'))) {
    $suite = $tc.SelectSingleNode('ancestor::test-suite[1]')
    $name = if ($suite -and ([string]$tc.name -notlike "$($suite.name).*")) { "$($suite.name).$($tc.name)" } else { [string]$tc.name }
    $res = [string]$tc.result
    $ok = ($res -eq 'Success') -or ($tc.success -eq 'True')
    if ($ok) { $pass++; Write-Host "[PASS] $name" -ForegroundColor Green }
    else {
      $fail++
      $msg = [string]$tc.SelectSingleNode('.//message').InnerText
      Write-Host ("[FAIL] {0}  {1}: {2}" -f $name, $res, ($msg -replace '\s+', ' ')) -ForegroundColor Red
    }
  }
  $total = $pass + $fail
  Write-Host ("DLTESTER {0} shard={1} tests={2} pass={3} fail={4} seconds={5:N1}" -f $Tester, $shard, $total, $pass, $fail, $sw.Elapsed.TotalSeconds)
  # Positive control: a shard that ran nothing is a broken filter, not a pass.
  if ($total -eq 0) { Write-Host "FAIL: shard '$shard' selected no test" -ForegroundColor Red; exit 1 }
  if (($fail -gt 0) -or ($code -ne 0)) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
  Write-Host 'PASS' -ForegroundColor Green
  exit 0
} finally {
  if ($env:DL_KEEP_WORKDIR -ne '1') { try { [IO.Directory]::Delete($work, $true) } catch { $null = $_ } }
}
