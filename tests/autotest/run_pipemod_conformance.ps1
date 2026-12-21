# drag-lint 1.67 lane PIPEMOD-CONF -- the module conformance runner (SPEC-PIPEMOD sections 7 and 10).
#   run_pipemod_conformance.ps1 -Kind fake|csv|firebird|paradox|excel [-Platform Win64|Win32] [-InProc] [-Exe <module>]
#     1. builds tests\pipemod\PipeModConformance.dpr (Win64) and the module of the kind (unless -SkipBuild / -Exe);
#     2. runs the SAME check list (C-HELLO .. C-MEM) against the module out of process (-InProc: the fake's driver in
#        process); for the fake every group also runs its POSITIVE CONTROL (a fault switch that must make it fail);
#     3. PASS = exit 0 of the suite AND at least -MinRun checks ran (a vacuous run fails); one SUMMARY line per module
#        is appended to ONE results file (-ResultsFile).
#   Exit 0 PASS, 1 FAIL, 77 SKIP (the kind's module / runtime is not available here: Firebird 4, BDE, or a module
#   that is not in this tree yet). Scratch under %TEMP%, deleted at the end. No python, no poll loop.
param([Parameter(Mandatory = $true)][ValidateSet('fake', 'csv', 'firebird', 'paradox', 'excel')][string]$Kind,
      [ValidateSet('Win64', 'Win32')][string]$Platform = 'Win64',
      [switch]$InProc,
      [string]$Exe = '',
      [string]$Repo = '',
      [switch]$SkipBuild,
      [string]$Groups = '',
      [long]$HugeRows = 0,
      [long]$BigRows = 0,
      [int]$MinRun = 0,
      [string]$ResultsFile = '',
      [switch]$Keep)
$ErrorActionPreference = 'Stop'
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $ResultsFile) { $ResultsFile = Join-Path ([IO.Path]::GetTempPath()) 'pipemod-conformance\results.tsv' }
[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($ResultsFile)) | Out-Null
$work = Join-Path ([IO.Path]::GetTempPath()) ('pipemod-conf-run-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null

# checks that must run per kind and mode (a run below the floor is vacuous): measured 2026-12-05, lane PIPEMOD-CONF
$floors = @{ 'fake-exe' = 130; 'fake-inproc' = 125; 'csv-exe' = 105; 'paradox-exe' = 80; 'excel-exe' = 66 }   # paradox: INT-167 (PIPEMOD-PDX scratch run 85 run / 6 skipped)

function Skip([string]$why) {
  Write-Host "SKIP pipemod conformance $Kind -- $why"
  [IO.File]::AppendAllText($ResultsFile, ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + "`t$Kind`tSKIP`t$why`r`n"))
  exit 77
}

function Invoke-Bat([string]$bat, [string]$arg, [string]$log) {
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" ' + $arg + ' > "' + $log + '" 2>&1"') -Wait -NoNewWindow
  $text = [IO.File]::ReadAllText($log)
  return ($text -match 'BUILD_EXITCODE=0') -and ($text -notmatch '\[dcc\w*\] Error|: error |Fatal: | Error: ')
}

try {
  # the module of the kind
  $moduleDirs = @{ fake = 'src\tools\data-modules\fake'; csv = 'src\tools\data-modules\csv'; paradox = 'src\tools\data-modules\paradox'; excel = 'src\tools\data-modules\excel' }
  if ($Kind -eq 'paradox') {   # Win32 module over an INSTALLED BDE; the fixture tables + the Win32 PdxTests.exe helper (PIPEMOD-PDX)
    $bdeKey = if ([Environment]::Is64BitOperatingSystem) { 'HKLM:\SOFTWARE\WOW6432Node\Borland\Database Engine' } else { 'HKLM:\SOFTWARE\Borland\Database Engine' }
    if (-not (Test-Path $bdeKey)) { Skip 'no BDE installed (Borland\Database Engine, 32-bit registry view)' }
    $Platform = 'Win32'
    $pdxDir = Join-Path $Repo 'tests\pipemod\fixtures\paradox'
    $pdxHelper = Join-Path $pdxDir 'bin\Win32\PdxTests.exe'
    if (-not $SkipBuild -or -not (Test-Path $pdxHelper)) {
      if (-not (Invoke-Bat (Join-Path $pdxDir 'build_pdx_tests.bat') '' (Join-Path $work 'build-pdxtests.log'))) { Write-Host "FAIL build of PdxTests.exe: see $work\build-pdxtests.log" -ForegroundColor Red; $Keep = $true; exit 1 }
    }
  }
  if ($Kind -eq 'firebird' -and -not $Exe) {
    Skip "no fixture descriptor / module for kind $Kind in this suite yet (its lane adds them; FB4 needed at run time)"
  }
  if ($InProc -and $Kind -ne 'fake') { throw '-InProc is wired for the fake only' }
  if (-not $InProc -and -not $Exe) {
    $dir = Join-Path $Repo $moduleDirs[$Kind]
    $bat = Join-Path $dir ('build_' + $Kind + '.bat')
    if (-not (Test-Path $bat)) { Skip "the $Kind module is not in this tree ($bat missing)" }
    if ($Kind -notin @('fake', 'paradox') -and $Platform -ne 'Win64') { throw "the $Kind module is Win64 only" }
    $Exe = Join-Path $dir "$Platform\Debug\dl-data-$Kind.exe"
    if (-not $SkipBuild) {
      $arg = if ($Kind -eq 'fake') { $Platform } else { '' }
      if (-not (Invoke-Bat $bat $arg (Join-Path $work "build-$Kind.log"))) {
        Write-Host "FAIL build of dl-data-$Kind ($Platform): see $work\build-$Kind.log" -ForegroundColor Red
        $Keep = $true
        exit 1
      }
    }
    if (-not (Test-Path $Exe)) { throw "no module exe at $Exe" }
  }
  # the suite
  $suite = Join-Path $Repo 'tests\pipemod\bin\Win64\PipeModConformance.exe'
  if (-not $SkipBuild -or -not (Test-Path $suite)) {
    if (-not (Invoke-Bat (Join-Path $Repo 'tests\pipemod\build_pipemod_conformance.bat') 'Win64' (Join-Path $work 'build-suite.log'))) {
      Write-Host "FAIL build of PipeModConformance: see $work\build-suite.log" -ForegroundColor Red
      $Keep = $true
      exit 1
    }
  }
  $suiteArgs = @('--kind', $Kind, '--scratch', (Join-Path $work 'scratch'), '--results', $ResultsFile)
  if ($InProc) { $suiteArgs += '--inproc' } else { $suiteArgs += @('--exe', $Exe) }
  if ($Groups) { $suiteArgs += @('--groups', $Groups) }
  if ($HugeRows -gt 0) { $suiteArgs += @('--huge-rows', $HugeRows) }
  if ($BigRows -gt 0) { $suiteArgs += @('--big-rows', $BigRows) }
  if ($Kind -eq 'paradox') { $suiteArgs += @('--pdx-source', (Join-Path $pdxDir 'tables'), '--pdx-helper', $pdxHelper) }
  if ($Keep) { $suiteArgs += '--keep' }
  $log = Join-Path $work 'suite.log'
  & { $ErrorActionPreference = 'Continue'; & $suite @suiteArgs 2>&1 } | Tee-Object -FilePath $log | ForEach-Object {
    if ($_ -match '^FAIL') { Write-Host $_ -ForegroundColor Red } elseif ($_ -match '^(SUMMARY|GROUP|SKIP)') { Write-Host $_ }
  }
  $code = $LASTEXITCODE
  $summary = Select-String -Path $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  $ran = if ($summary -and $summary.Line -match ' run=(\d+)') { [int]$Matches[1] } else { 0 }
  $mode = if ($InProc) { 'inproc' } else { 'exe' }
  if ($MinRun -le 0 -and $floors.ContainsKey("$Kind-$mode")) { $MinRun = $floors["$Kind-$mode"] }
  if ($Groups) { $MinRun = 1 }
  $ok = ($code -eq 0) -and ($ran -ge $MinRun) -and ($ran -gt 0)
  if ($ok) {
    Write-Host "PASS pipemod conformance $Kind ($mode $Platform): $($summary.Line)"
    exit 0
  }
  Write-Host ("FAIL pipemod conformance $Kind ($mode $Platform): suite exit $code, $ran check(s) run (floor $MinRun) -- " +
    "log $log") -ForegroundColor Red
  $Keep = $true
  exit 1
}
finally {
  if (-not $Keep) { try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "undeleted scratch $work -- $($_.Exception.Message)" } }
}
