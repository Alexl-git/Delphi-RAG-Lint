#Requires -Version 7.3
<#
  run_fb_regen_profile.ps1 -- lane v167 TAILS167B row B6: MEASURES where `repo regen-build --via-modules` spends its time
  against the in-engine load (not a pass/fail test). Builds dl-data-firebird.exe and PipeModFirebirdTests.exe (unless
  -SkipBuild), starts a PRIVATE embedded Firebird 4 (lib\FirebirdEmbed.ps1) and runs the tests exe with
  DL_TEST_FB_PROFILE=<Rows>: the T-FB-PARITY source with <Rows> BULK rows is built in-engine, --via-modules,
  --via-modules with 10000-row batches and --via-modules with the driver on a thread of the test process, twice each, and one PROFILE line is printed per build:
    load_ms            first OpenTable .. last CloseTable of the sink (the load span, ms resolution)
    sink_ms            inside the sink (in-engine: FireDAC inserts + the one commit per table; module path: the adapter
                       encodes the batch, sends it and waits for the module's ack = decode + inserts + one commit per batch)
    outside_sink_ms    load_ms - sink_ms: reading the source (module path: waiting for frames + decoding them) + journal
    sinklink_send_ms   module path: writing the sink's frames to its pipe
    sinklink_wait_ms   module path: waiting for the sink module (its acks)
    srclink_wait_ms    module path: waiting for the source module's frames
  Exit 0 when every build printed a PROFILE line, 77 = no Firebird 4, 1 otherwise.
#>
[CmdletBinding()]
param([int]$Rows = 100000,
      [string]$Repo = '',
      [switch]$SkipBuild)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..\..").Path }
$ErrorActionPreference = 'Stop'
. (Join-Path $Repo 'tests\autotest\lib\FirebirdEmbed.ps1')
$builds = @(
  @{ Bat = (Join-Path $Repo 'src\tools\data-modules\firebird\build_firebird.bat'); Name = 'dl-data-firebird.exe' },
  @{ Bat = (Join-Path $Repo 'tests\pipemod\firebird\build_pipemod_fb_tests.bat'); Name = 'PipeModFirebirdTests.exe' })
$module = Join-Path $Repo 'src\tools\data-modules\firebird\Win64\Debug\dl-data-firebird.exe'
$bin = Join-Path $Repo 'tests\pipemod\firebird\PipeModFirebirdTests.exe'
$work = Join-Path ([IO.Path]::GetTempPath()) ('drag-lint-fb-profile-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($work) | Out-Null
$saved = @($env:FIREBIRD, $env:DL_TEST_FB_EMBED, $env:DL_TEST_FB_MODULE, $env:DL_TEST_FB_PROFILE)
try {
  if (-not $SkipBuild) {
    foreach ($b in $builds) {
      $blog = Join-Path $work ($b.Name + '.build.log')
      Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $b.Bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
      $bl = Get-Content -LiteralPath $blog -Raw
      if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error |Fatal: | Error: ')) {
        $bl -split "`n" | Where-Object { $_ -match 'Error|Fatal|BUILD_EXITCODE' } | Select-Object -First 20 | ForEach-Object { Write-Host "  $_" }
        Write-Host "FB REGEN PROFILE: FAIL -- $($b.Name) did not build" -ForegroundColor Red
        exit 1
      }
    }
  }
  foreach ($p in @($module, $bin)) {
    if (-not (Test-Path -LiteralPath $p)) { Write-Host "FB REGEN PROFILE: FAIL -- not found: $p" -ForegroundColor Red; exit 1 }
  }
  $embed = New-FirebirdEmbed (Join-Path $work 'fb')
  if (-not $embed) { Write-Host 'FB REGEN PROFILE: SKIP -- no Firebird 4 on this machine' -ForegroundColor Yellow; exit 77 }
  $env:DL_TEST_FB_EMBED = $embed
  $env:FIREBIRD = $embed
  $env:DL_TEST_FB_MODULE = $module
  $env:DL_TEST_FB_PROFILE = [string]$Rows
  $log = Join-Path $work 'profile.log'
  & { $ErrorActionPreference = 'Continue'; & $bin *> $log }
  $lines = @(Select-String -LiteralPath $log -Pattern '^PROFILE ' | ForEach-Object { $_.Line })
  $lines | ForEach-Object { Write-Host $_ }
  Select-String -LiteralPath $log -Pattern '^FAIL|FAILED' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  if (($lines.Count -lt 8) -or ($lines -match 'FAILED')) { Write-Host 'FB REGEN PROFILE: FAIL -- not every build printed its line' -ForegroundColor Red; exit 1 }
  exit 0
} finally {
  $env:FIREBIRD = $saved[0]
  $env:DL_TEST_FB_EMBED = $saved[1]
  $env:DL_TEST_FB_MODULE = $saved[2]
  $env:DL_TEST_FB_PROFILE = $saved[3]
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "note: scratch folder kept: $work" }
}
