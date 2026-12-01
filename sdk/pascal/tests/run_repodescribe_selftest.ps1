#requires -Version 7
<#
  FR3-SDK runner: builds RepoDescribeParity (Win32 + Win64, dcc direct, own dcu folders under -Work), restores the
  fixture text backups to .dlrepo with the given engine, and runs `--selftest` on both builds.
  PASS = both exit 0. With -Golden the selftest also compares the 18 goldens byte for byte.
  Usage: pwsh run_repodescribe_selftest.ps1 -Fixtures <dir with fr3-s4|s6|s7.txt> -Work <scratch> [-Engine <drag-lint.exe>] [-Golden <dir>]
#>
param(
  [Parameter(Mandatory)][string]$Fixtures,
  [Parameter(Mandatory)][string]$Work,
  [string]$Engine = (Join-Path $PSScriptRoot '..\..\..\third_party\dll-win64\drag-lint.exe'),
  [string]$Golden = ''
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
[IO.Directory]::CreateDirectory($Work) | Out-Null
$dcc = @(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count
if ($dcc -ge 3) { Write-Output "FAIL: $dcc dcc running (cap 3); wait and rerun"; exit 1 }
$fx = Join-Path $Work 'fx'
[IO.Directory]::CreateDirectory($fx) | Out-Null
foreach ($n in 4, 6, 7) {
  $repo = Join-Path $fx "fr3-s$n.dlrepo"
  if (Test-Path $repo) { [IO.File]::Delete($repo) }
  & $Engine repo restore --in (Join-Path $Fixtures "fr3-s$n.txt") --repo $repo --format text | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Output "FAIL: repo restore s$n exit $LASTEXITCODE"; exit 1 }
}
$fail = 0
foreach ($plat in 'Win32', 'Win64') {
  $dccExe = if ($plat -eq 'Win32') { 'dcc32' } else { 'dcc64' }
  $dcu = Join-Path $Work "dcu-$plat"; $bin = Join-Path $Work "bin-$plat"
  [IO.Directory]::CreateDirectory($dcu) | Out-Null; [IO.Directory]::CreateDirectory($bin) | Out-Null
  $bat = Join-Path $Work "build-$plat.bat"
  $lines = @('@echo off', 'call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"', "cd /D `"$here`"",
    "$dccExe -B -NU`"$dcu`" -E`"$bin`" `"-NSSystem;Winapi;System.Win;Data;FireDAC;Vcl`" RepoDescribeParity.dpr", 'echo BUILD_EXITCODE=%errorlevel%')
  [IO.File]::WriteAllText($bat, ($lines -join "`r`n") + "`r`n")
  $log = Join-Path $Work "build-$plat.log"
  Start-Process cmd.exe -ArgumentList '/c', $bat -Wait -NoNewWindow -RedirectStandardOutput $log
  if (-not (Select-String -Path $log -Pattern 'BUILD_EXITCODE=0' -Quiet)) { Write-Output "FAIL: build $plat (see $log)"; $fail++; continue }
  $argList = @('--selftest', '--fixtures', $fx)
  if ($Golden) { $argList += @('--golden', $Golden) }
  $out = & (Join-Path $bin 'RepoDescribeParity.exe') @argList
  Write-Output "$plat exit=$LASTEXITCODE $($out | Select-Object -Last 1)"
  if ($LASTEXITCODE -ne 0) { $out | Select-Object -First 10 | ForEach-Object { Write-Output "  $_" }; $fail++ }
}
if ($fail) { Write-Output "FAIL ($fail)"; exit 1 }
Write-Output 'PASS'
