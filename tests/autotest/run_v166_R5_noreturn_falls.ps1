<#
  run_v166_R5_noreturn_falls.ps1 -- 1.66 lane R5: noreturn-contract, the part "a routine declared
  noreturn whose body falls off its end" (G-13, built in 1.61 by lane NORETURN), held to what the
  Delphi 13 compiler reports as W1080 on the same shapes (dcc64 37.0, measured 2026-12-04 on
  tests\fixtures\v166-r5-noreturn\uNrFall.pas compiled as a program). The 1.65 engine reported
  9 findings there where the compiler has 3; the six extra were measured in the RTL and FireDAC too
  (System._AbstractError, System.ErrorAt, System.RunErrorAt hint, FireDAC.Stan.Error.FDException,
  FireDAC.DatS ErrorFixedLenDataMismatch).

  Checks on uNrFall.pas (lint --rule noreturn-contract):
    F*   a line marked "// FIRE noreturn-contract" carries exactly one "falls off" warning
    S1   no other line carries a "falls off" finding: try..finally around a noreturn call, the
         {$WARN INVALID_NORETURN OFF} / {$PUSHOPT}..{$POPOPT} / {$WARNINGS OFF} regions, and a call
         AFTER the implementation header that carries noreturn (forward declaration without it)
    H1   a line marked "// NOHINT" carries no noreturn-contract finding at all (the routine declares
         noreturn on its implementation header only: not "never returns ... not declared")
  1.67 NRFIX: the FIRE line BeforeImpl (call BEFORE the implementation header that carries
  noreturn) also pins the rule against the 1.67 extractor (EXT168-NORETFWD), which copies that
  noreturn onto the forward declaration in the index; the rule reads the declaration header from
  the parse tree there. The unfixed 1.67 build misses it (RED).
  Positive control: F* fire on the same build, so S1/H1 cannot pass with the rule off; the 1.65
  engine fails S1 and H1 (RED).

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.  Usage: pwsh -File run_v166_R5_noreturn_falls.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'run_v166_R5_noreturn_falls: needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if ($Exe -eq '') {
  $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe'
  if (-not (Test-Path $Exe)) { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
}
if (-not (Test-Path $Exe)) { Write-Host "run_v166_R5_noreturn_falls: no engine at $Exe" -ForegroundColor Red; exit 2 }
$Rule  = 'noreturn-contract'
$fxSrc = Join-Path $repo 'tests\fixtures\v166-r5-noreturn'
$work  = Join-Path $env:TEMP ('dl-v166-nrf-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null

$script:fail = 0
$script:pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "  PASS  $Name  $Detail" -ForegroundColor Green }
  else     { $script:fail++; Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red }
}

try {
  $fx = Join-Path $work 'fx'
  Copy-Item -Recurse $fxSrc $fx
  $db = Join-Path $work 'nrf.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fx --db $db *> (Join-Path $work 'index.log') }
  Check 'index exit 0' ($LASTEXITCODE -eq 0)
  $unit = Join-Path $fx 'uNrFall.pas'

  $fire = @(); $nohint = @()
  $lines = [IO.File]::ReadAllLines($unit)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match ';\s*//\s*FIRE noreturn-contract\s*$') { $fire += ($i + 1) }
    if ($lines[$i] -match ';\s*//\s*NOHINT\s*$') { $nohint += ($i + 1) }
  }
  Check 'markers read (3 FIRE, 1 NOHINT)' (($fire.Count -eq 3) -and ($nohint.Count -eq 1)) "fire=$($fire.Count) nohint=$($nohint.Count)"

  # lint --json is a bare ARRAY of findings with start_line (never `line`).
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe lint $unit --db $db --rule $Rule --json 2>$null }) -join "`n"
  $all = @(); try { $all = @($raw | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -eq $Rule }) } catch { }
  $falls = @($all | Where-Object { $_.message -match 'falls off' })

  foreach ($ln in $fire) {
    $at = @($falls | Where-Object { [int]$_.start_line -eq $ln })
    Check "F line $ln falls off once (W1080 shape)" (($at.Count -eq 1) -and ($at[0].severity -eq 'warning')) "n=$($at.Count)"
  }
  $extra = @($falls | Where-Object { $fire -notcontains [int]$_.start_line })
  Check 'S1 no falls-off finding where dcc64 is silent' ($extra.Count -eq 0) (($extra | ForEach-Object { "$($_.start_line)" }) -join ',')
  foreach ($ln in $nohint) {
    $at = @($all | Where-Object { [int]$_.start_line -eq $ln })
    Check "H1 line $ln no finding (noreturn on the implementation header)" ($at.Count -eq 0) (($at | ForEach-Object { $_.message.Substring(0, 50) }) -join ' | ')
  }
}
finally {
  if (-not $KeepScratch) { try { [IO.Directory]::Delete($work, $true) } catch { } }
  else { Write-Host "scratch kept: $work" }
}

Write-Host "run_v166_R5_noreturn_falls: $($script:pass) pass, $($script:fail) fail"
if ($script:fail -gt 0) { exit 1 }
exit 0