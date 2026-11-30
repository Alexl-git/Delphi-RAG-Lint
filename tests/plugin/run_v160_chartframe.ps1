<#
  run_v160_chartframe.ps1 -- build and run tests\chartframe\ChartHostTests.dpr (DUnitX, Win64) with its stub host.

  WHAT IT COVERS. DragLint.Plugin.ChartHost, the IDE-free half of the drag-lint Chart panel (1.60 CHARTFRAME):
  the viewer host command line (CONTRACTS.md section 2), the BUNDLE line of an ask answer, the WM_COPYDATA JSON
  both ways (section 2.1), the exit codes, and TChartHostPanel driven against StubViewHost.exe (launch -> embed as
  a child, resize, queued bundles in order, open / recentre events decoded, exit 3 = no WebView2, no host left
  after the panel is freed). The dockable frame itself (DragLint.Plugin.ChartFrame) is ToolsAPI-bound: live IDE
  check only.

  -HostExe <drag-lint-view.exe> also runs the cases against the real host (dock, load, resize, navigate, back,
  forward, close; DRAGLINT_VIEW_NO_RUNTIME=1 -> exit 3); without it they report 'skipped'.

  Usage: pwsh -File tests\plugin\run_v160_chartframe.ps1 [-WorkDir <dir>] [-HostExe <drag-lint-view.exe>]
#>
[CmdletBinding()]
param(
  [string]$WorkDir = '',
  # a built drag-lint-view.exe (WebView2Loader.dll beside it): also runs the real-host cases
  [string]$HostExe = ''
)
$ErrorActionPreference = 'Stop'
if (-not $WorkDir) { $WorkDir = Join-Path $env:TEMP "drag-lint-chartframe-build-$PID" }
$TestDir = (Resolve-Path (Join-Path $PSScriptRoot '..\chartframe')).Path
$rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
if (-not (Test-Path $rs)) { Write-Host "FATAL: rsvars not found: $rs" -ForegroundColor Red; exit 2 }
$DunitxLib = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\lib\win64\release'

try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  [void][IO.Directory]::CreateDirectory((Join-Path $WorkDir 'dcu'))
  $dcc = 'dcc64 -B -NSSystem;Winapi;System.Win;Vcl -U"{0}" -E"{1}" -N0"{1}\dcu"' -f $DunitxLib, $WorkDir
  $bat = Join-Path $WorkDir 'build.bat'
  $lines = @(
    '@echo off',
    ('call "{0}"' -f $rs),
    ('cd /d "{0}"' -f $TestDir),
    ('{0} StubViewHost.dpr' -f $dcc),
    'echo STUB_EXITCODE=%ERRORLEVEL%',
    ('{0} ChartHostTests.dpr' -f $dcc),
    'echo BUILD_EXITCODE=%ERRORLEVEL%'
  )
  [IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  $buildLog = Join-Path $WorkDir 'build.log'
  $p = Start-Process cmd.exe -ArgumentList '/c', "`"$bat`"" -RedirectStandardOutput $buildLog `
       -RedirectStandardError "$buildLog.err" -NoNewWindow -Wait -PassThru
  $null = $p.Handle
  $buildOut = [IO.File]::ReadAllText($buildLog)
  if ($buildOut -notmatch 'STUB_EXITCODE=0' -or $buildOut -notmatch 'BUILD_EXITCODE=0') {
    Write-Host 'FATAL: compile failed' -ForegroundColor Red
    $buildOut -split "`r?`n" | Where-Object { $_ -match 'Error|Fatal|EXITCODE' } | ForEach-Object { Write-Host $_ }
    exit 2
  }
  $exe = Join-Path $WorkDir 'ChartHostTests.exe'
  if (-not (Test-Path (Join-Path $WorkDir 'StubViewHost.exe'))) { Write-Host 'FATAL: stub host not built' -ForegroundColor Red; exit 2 }

  if ($HostExe) { $env:DRAGLINT_CHART_REAL_HOST = (Resolve-Path $HostExe).Path } else { $env:DRAGLINT_CHART_REAL_HOST = '' }
  $before = @(Get-Process StubViewHost -ErrorAction SilentlyContinue).Count
  $out = & { $ErrorActionPreference = 'Continue'; & $exe 2>&1 | ForEach-Object { "$_" } } | Out-String
  $rc = $LASTEXITCODE
  Write-Host $out.TrimEnd()
  $after = @(Get-Process StubViewHost -ErrorAction SilentlyContinue).Count
  if ($rc -ne 0) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
  if ($out -notmatch '(\d+) passed, 0 failed') { Write-Host 'FAIL: no pass/fail summary in output' -ForegroundColor Red; exit 1 }
  if ([int]$Matches[1] -lt 30) { Write-Host "FAIL: only $($Matches[1]) tests ran (expected 30)" -ForegroundColor Red; exit 1 }
  if ($after -gt $before) { Write-Host "FAIL: $($after - $before) StubViewHost process(es) left running" -ForegroundColor Red; exit 1 }
  Write-Host 'PASS' -ForegroundColor Green
  exit 0
} finally {
  Get-Process StubViewHost -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$WorkDir*" } | Stop-Process -Force -ErrorAction SilentlyContinue
  if (Test-Path -LiteralPath $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
