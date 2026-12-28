#requires -Version 7
<#
  LK-IFACE runner (drag-lint 1.63): the lookup layer SDK self-test.
  1. Byte-compares sdk\pascal\lookup\DLLookupLayerIntf.pas with the 1.62 golden
     tests\fieldrepo\fixtures\lookupsrc\tier3-interface\DLLookupLayerIntf.pas (the text of spec 5.3; one interface).
  2. Builds DLLookupLayerConformanceTests (dcc direct, own dcu / exe folders under -Work) for each platform and runs it:
     registration checks, the conformance suite against TDLLookupLayerFake (strict), and the positive controls.
  PASS = the bytes are equal and every build exits 0 with "0 failed".
  Usage: pwsh run_lookup_conformance_selftest.ps1 -Work <scratch> [-Platforms Win64[,Win32]]
#>
param(
  [Parameter(Mandatory)][string]$Work,
  [string[]]$Platforms = @('Win32', 'Win64')
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$root = (Resolve-Path (Join-Path $here '..\..\..\..')).Path
[IO.Directory]::CreateDirectory($Work) | Out-Null
$fail = 0

$sdkIntf = Join-Path $here '..\DLLookupLayerIntf.pas'
$golden = Join-Path $root 'tests\fieldrepo\fixtures\lookupsrc\tier3-interface\DLLookupLayerIntf.pas'
$a = [IO.File]::ReadAllBytes($sdkIntf); $b = [IO.File]::ReadAllBytes($golden)
if ([Convert]::ToBase64String($a) -ceq [Convert]::ToBase64String($b)) { Write-Output "PASS interface unit equals the golden ($($a.Length) bytes)" }
else { Write-Output "FAIL interface unit differs from $golden ($($a.Length) vs $($b.Length) bytes)"; $fail++ }

foreach ($plat in $Platforms) {
  $dcc = @(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count
  if ($dcc -ge 3) { Write-Output "FAIL: $dcc dcc running (cap 3); wait and rerun"; exit 1 }
  $dccExe = if ($plat -eq 'Win32') { 'dcc32' } else { 'dcc64' }
  $dcu = Join-Path $Work "dcu-$plat"; $bin = Join-Path $Work "bin-$plat"
  [IO.Directory]::CreateDirectory($dcu) | Out-Null; [IO.Directory]::CreateDirectory($bin) | Out-Null
  $bat = Join-Path $Work "build-$plat.bat"
  $lines = @('@echo off', "call `"$((Resolve-Path (Join-Path $here '..\..\..\..\build\rsvars64.bat')).Path)`"", "cd /D `"$here`"",
    "$dccExe -B -NU`"$dcu`" -E`"$bin`" `"-NSSystem;Winapi;System.Win;Data;FireDAC;Vcl`" DLLookupLayerConformanceTests.dpr", 'echo BUILD_EXITCODE=%errorlevel%')
  [IO.File]::WriteAllText($bat, ($lines -join "`r`n") + "`r`n")
  $log = Join-Path $Work "build-$plat.log"
  Start-Process cmd.exe -ArgumentList '/c', $bat -Wait -NoNewWindow -RedirectStandardOutput $log
  if (-not (Select-String -Path $log -Pattern 'BUILD_EXITCODE=0' -Quiet)) {
    Select-String -Path $log -Pattern 'Error|Fatal' | Select-Object -First 10 | ForEach-Object { Write-Output "  $($_.Line)" }
    Write-Output "FAIL: build $plat (see $log)"; $fail++; continue
  }
  $out = & (Join-Path $bin 'DLLookupLayerConformanceTests.exe')
  $code = $LASTEXITCODE
  $out | Where-Object { $_ -match '^FAIL' } | ForEach-Object { Write-Output "  $plat $_" }
  Write-Output "$plat exit=$code $($out | Select-Object -Last 1)"
  if ($code -ne 0) { $fail++ }
}
if ($fail) { Write-Output "FAIL ($fail)"; exit 1 }
Write-Output 'PASS'
