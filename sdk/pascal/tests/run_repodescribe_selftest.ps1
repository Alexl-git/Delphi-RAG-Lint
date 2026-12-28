#requires -Version 7
<#
  FR3-SDK runner: builds RepoDescribeParity (Win32 + Win64, dcc direct, own dcu folders under -Work), restores the
  fixture text backups to .dlrepo with the given engine, and runs `--selftest` on both builds.
  PASS = both exit 0. With -Golden the selftest also compares the 18 goldens byte for byte.
  With -CliEngine (a drag-lint.exe that has `repo describe`) the live parity step runs too: 6 cases x schemas 4/6/7 are run through the SDK\r\n  console and `repo describe --json`, "repo" blanked on both sides, byte-compared; plus one RED control (deliberately mismatched case must differ).
  Usage: pwsh run_repodescribe_selftest.ps1 -Fixtures <dir with fr3-s4|s6|s7.txt> -Work <scratch> [-Engine <drag-lint.exe>] [-Golden <dir>] [-CliEngine <drag-lint.exe>]
#>
param(
  [Parameter(Mandatory)][string]$Fixtures,
  [Parameter(Mandatory)][string]$Work,
  [string]$Engine = (Join-Path $PSScriptRoot '..\..\..\third_party\dll-win64\drag-lint.exe'),
  [string]$Golden = '',
  [string]$CliEngine = ''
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
  $lines = @('@echo off', "call `"$((Resolve-Path (Join-Path $here '..\..\..\build\rsvars64.bat')).Path)`"", "cd /D `"$here`"",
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
  if ($CliEngine) {
    $sdkExe = Join-Path $bin 'RepoDescribeParity.exe'
    $cases = [ordered]@{ 'plain' = @(); 'overlay' = @('--form', 'FoldersForm', '--view', 'gridFolders'); 'overlay-other' = @('--form', 'FoldersForm', '--view', 'gridOther'); 'nooverlay' = @('--form', 'NoForm', '--view', 'noView'); 'kinds-all' = @('--kinds', 'data,calc,lookup,unbound,aggregate'); 'kinds-table' = @('--table', 'KINDS') }
    $blank = { param($s) [regex]::Replace($s.TrimEnd("`r", "`n"), '"repo":"(?:[^"\\]|\\.)*"', '"repo":""') }
    $same = 0; $diff = 0; $sdkOut = @{}
    foreach ($n in 4, 6, 7) {
      foreach ($c in $cases.Keys) {
        $a = @('--repo', (Join-Path $fx "fr3-s$n.dlrepo"), '--table', 'FOLDERS') + $cases[$c]
        $a = if ($c -eq 'kinds-table') { @('--repo', (Join-Path $fx "fr3-s$n.dlrepo"), '--table', 'KINDS') } else { $a }
        $cli = & $CliEngine repo describe @a --json | Out-String
        $sdk = & $sdkExe @a | Out-String
        $sdkOut["$n-$c"] = & $blank $sdk
        if ((& $blank $cli) -ceq (& $blank $sdk)) { $same++ } else { $diff++; Write-Output "  PARITY DIFF s$n-$c" }
      }
    }
    $red = ($sdkOut['7-plain'] -cne $sdkOut['7-overlay'])
    Write-Output "$plat parity: $same equal, $diff differ of 18; RED control (mismatched case must differ): $(if ($red) { 'differs as required' } else { 'FAILED TO DIFFER' })"
    if ($diff -or -not $red) { $fail++ }
    # FR-BUGS B1: a PROPERTIES value that holds CR LF in the repository: CLI and SDK must both emit LF (byte parity)
    $crlfTxt = Join-Path $Work 'fr3-s7-crlf.txt'
    [IO.File]::WriteAllText($crlfTxt, [IO.File]::ReadAllText((Join-Path $Fixtures 'fr3-s7.txt'), [Text.Encoding]::Latin1).Replace(" |MinValue=0`r`n", " |MinValue=0\r`r`n"), [Text.Encoding]::Latin1)
    $crlfRepo = Join-Path $fx 'crlf.dlrepo'
    if (Test-Path $crlfRepo) { [IO.File]::Delete($crlfRepo) }
    & $Engine repo restore --in $crlfTxt --repo $crlfRepo --format text | Out-Null
    $ca = @('--repo', $crlfRepo, '--table', 'FOLDERS', '--form', 'FoldersForm', '--view', 'gridFolders')
    $cliC = & $blank (& $CliEngine repo describe @ca --json | Out-String)
    $sdkC = & $blank (& $sdkExe @ca | Out-String)
    $crOk = ($cliC -ceq $sdkC) -and $cliC.Contains('MinValue=0\nMaxValue=999') -and -not $cliC.Contains('\r')
    Write-Output "$plat CRLF parity (PROPERTIES with CR LF stored): $(if ($crOk) { 'equal, LF' } else { 'DIFFER' })"
    if (-not $crOk) { $fail++ }
  }
}
if ($fail) { Write-Output "FAIL ($fail)"; exit 1 }
Write-Output 'PASS'
