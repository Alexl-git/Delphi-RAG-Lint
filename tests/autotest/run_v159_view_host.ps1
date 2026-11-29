# v159-VIEW-HOST (G-78, plan S2): the drag-lint Chart panel's host drag-lint-view.exe.
#  1. tests\viewhost\ViewHostTests.dpr (DUnitX): the plugin <-> host contract (DRagLint.Core.ViewHost) and the
#     panel form of the plugin's ask command line.
#  2. builds src\tools\view-host\drag-lint-view.dpr (dcc64) into the work folder, the x64 WebView2Loader.dll beside it.
#  3. HOST MODE (plan acceptance): a WinForms window plays the IDE panel; the host embeds into it (--parent-hwnd),
#     loads an ask bundle, a row click arrives on a private open-source pipe as ONE file<TAB>line frame, recentre
#     runs the engine and navigates to a NEW bundle, back returns to the first page, forward to the second.
#     Positive control: a bundle whose open post is cut sends no pipe frame -- the open check must fail on it.
#  4. FALLBACK: DRAGLINT_VIEW_NO_WEBVIEW2=1 -> the host shows the reason, logs the page it opens in the default
#     browser (DRAGLINT_VIEW_NO_SHELL=1 keeps the browser shut in the test) and exits 0 at quit; a loader missing
#     beside the exe takes the same path without the env var.
# Runs under Windows PowerShell 5.1 and pwsh 7. -SkipHost runs part 1 only.
param([string] $Engine = '',
      [string] $Dot = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe',
      [string] $Loader = '',
      [int] $HostTimeoutMs = 90000,
      [switch] $SkipHost)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if (-not $Engine) { $Engine = "$repo\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $Loader) { $Loader = $env:DRAGLINT_WEBVIEW2_LOADER }
if (-not $Loader) { $Loader = 'C:\Program Files (x86)\Windows Kits\10\Windows Performance Toolkit\WebView2Loader.dll' }
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($Ok) {'PASS'} else {'FAIL'}), $Name, $Detail) -ForegroundColor $(if ($Ok) {'Green'} else {'Red'})
  if (-not $Ok) { $script:Failed = $true }
}
function Quote([string]$a) { if ($a -eq '') { '""' } elseif ($a -match '[\s"]') { '"' + $a.Replace('"', '\"') + '"' } else { $a } }
function Run([string]$File, [string[]]$ArgList, [hashtable]$Env = @{}, [int]$TimeoutMs = 600000) {
  $psi = New-Object Diagnostics.ProcessStartInfo $File
  $psi.Arguments = ($ArgList | ForEach-Object { Quote $_ }) -join ' '
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
  foreach ($k in $Env.Keys) { $psi.EnvironmentVariables[$k] = $Env[$k] }
  $p = [Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
  if (-not $p.WaitForExit($TimeoutMs)) { $p.Kill(); return @{ Exit = -1; Out = ''; Err = "killed after $TimeoutMs ms" } }
  return @{ Exit = $p.ExitCode; Out = $o.Result; Err = $e.Result }
}
function Build([string]$Dir, [string]$Dpr, [string]$Out, [string]$Extra) {
  New-Item -ItemType Directory -Force "$Out\dcu" | Out-Null
  $bat = "$Out\b-$([IO.Path]::GetFileNameWithoutExtension($Dpr)).bat"
  [IO.File]::WriteAllText($bat, "@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
    "cd /d `"$Dir`"`r`ndcc64 -B -Q -NSSystem;Winapi;Vcl;System.Win $Extra -E`"$Out`" -NU`"$Out\dcu`" $Dpr`r`necho BUILD_EXITCODE=%ERRORLEVEL%`r`n")
  return Run 'cmd.exe' @('/c', $bat) @{} 300000
}
$work = Join-Path $env:TEMP ('draglint_viewhost_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $work | Out-Null
try {
  # --- 1. the contract (DUnitX)
  $dunitx = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\lib\win64\release'
  $b = Build "$repo\tests\viewhost" 'ViewHostTests.dpr' "$work\ut" "-U`"$dunitx`""
  Check '1: ViewHostTests builds' ($b.Out -match 'BUILD_EXITCODE=0') ($b.Out -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 4 | Out-String)
  if ($b.Out -match 'BUILD_EXITCODE=0') {
    $u = Run "$work\ut\ViewHostTests.exe" @() @{} 120000
    $sum = ($u.Out -split "`n" | Select-String '^\d+ passed, \d+ failed' | Select-Object -Last 1)
    Check '1: ViewHostTests all pass' ($u.Exit -eq 0) "$sum"
    if ($u.Exit -ne 0) { $u.Out -split "`n" | Select-String 'FAIL|Expected|Message' | Select-Object -First 30 | ForEach-Object { Write-Host "      $_" } }
  }
  if ($SkipHost) { Write-Host '  [SKIP] 2-4: -SkipHost' -ForegroundColor Yellow }
  else {
  # HOST-PARTS
  }
} finally {
  Get-Process drag-lint-view -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$work*" } | Stop-Process -Force
  if (Test-Path $work) { try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "  note: work folder left: $work" } }
}
if ($script:Failed) { Write-Host 'FAIL run_v159_view_host' -ForegroundColor Red; exit 1 }
Write-Host 'PASS run_v159_view_host' -ForegroundColor Green
