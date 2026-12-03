# positive-control: enum-gen
<#
  run_v164_enumgen.ps1 -- 1.64 lane ENUMGEN (PLAN-163 addendum E4, ORM3 enum helper generator).
  1. compiles tests\fixtures\v164\enumgen\EnumGenTests.dpr (the generator unit alone, no FireDAC) and runs it:
     planning of candidates.json (ordinals, fillers, captions, skips: multi-char code, existing legacy helper,
     low confidence, overflow, byte clash) and the shape of the generated text (7-bit ASCII, CRLF, no explicit
     values, DocInsight);
  2. compiles the GENERATED GenEnums.pas + GenEnumsTests.pas with tests\fixtures\v164\enumgen\GenRoundTrip.dpr
     (DUnitX from C:\Projects\DUnitX\Source) and runs the generated round-trip tests (bytes, text, fillers,
     out of range, TComponent stream) -- the generated code must compile and pass;
  3. with -Exe (an engine that has the repo enum-gen verb): drives the verb on the fixture JSON.
  dcc rule (re-parse window): the runner waits while 2 or more dcc32 / dcc64 run (at most 2 at once).
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v164-enumgen-$PID"
)
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Checks = 0
function Check($n, $ok, $d = '') {
  $script:Checks++
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v164\enumgen").Path
$Src = (Resolve-Path "$PSScriptRoot\..\..\src\sql").Path
$RsVars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
$DUnitX = 'C:\Projects\DUnitX\Source'
try {
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  New-Item -ItemType Directory $WorkDir | Out-Null

  # Compiles <dpr> into $WorkDir with dcc64; returns $true on exit 0 (the log is $WorkDir\<name>.log).
  function Invoke-Dcc([string]$Dpr, [string]$Search) {
    for ($i = 0; $i -lt 6; $i++) {
      if (@(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count -lt 2) { break }
      Start-Sleep -Seconds 60
    }
    $name = [IO.Path]::GetFileNameWithoutExtension($Dpr)
    $bat = Join-Path $WorkDir "b_$name.bat"
    $log = Join-Path $WorkDir "$name.log"
    $lines = @('@echo off', "call `"$RsVars`" >NUL", "cd /d `"$WorkDir`"",
      "dcc64 -Q -B -NSSystem;Winapi;System.Win;Data -U`"$Search`" -I`"$Search`" -E`"$WorkDir`" -N0`"$WorkDir`" `"$Dpr`"",
      'echo BUILD_EXITCODE=%ERRORLEVEL%')
    [IO.File]::WriteAllText($bat, ($lines -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
    Start-Process cmd.exe -ArgumentList '/c', "`"$bat`"" -RedirectStandardOutput $log -RedirectStandardError "$log.err" -NoNewWindow -Wait | Out-Null
    return ((Get-Content $log -ErrorAction SilentlyContinue) -contains 'BUILD_EXITCODE=0')
  }
  function Get-Errors([string]$Name) {
    return (@(Get-Content (Join-Path $WorkDir "$Name.log") -ErrorAction SilentlyContinue | Where-Object { $_ -match 'Error|Fatal' } | Select-Object -First 5) -join ' | ')
  }

  Write-Host 'E4 THE PLANNER AND THE GENERATED TEXT' -ForegroundColor Cyan
  $okH = Invoke-Dcc (Join-Path $Fix 'EnumGenTests.dpr') $Src
  Check 'H-0 the generator harness compiles' $okH (Get-Errors 'EnumGenTests')
  if ($okH) {
    $out = & { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'EnumGenTests.exe') $Fix $WorkDir 2>&1 | ForEach-Object { "$_" } }
    $out | ForEach-Object { Write-Host $_ }
    Check 'H-1 the harness passed (no FAIL line, PASS summary)' ((-not ($out -match '\[FAIL\]')) -and ($out -match '^PASS \(')) ($out -join ' ')
  }

  Write-Host 'E4 THE GENERATED CODE COMPILES AND ITS GENERATED TESTS PASS' -ForegroundColor Cyan
  $haveGen = (Test-Path (Join-Path $WorkDir 'GenEnums.pas')) -and (Test-Path (Join-Path $WorkDir 'GenEnumsTests.pas'))
  Check 'R-0 the harness wrote GenEnums.pas and GenEnumsTests.pas' $haveGen
  if ($haveGen) {
    $okG = Invoke-Dcc (Join-Path $Fix 'GenRoundTrip.dpr') "$WorkDir;$DUnitX"
    Check 'R-1 the generated unit and tests compile (dcc64, no error)' $okG (Get-Errors 'GenRoundTrip')
    $w = @(Get-Content (Join-Path $WorkDir 'GenRoundTrip.log') -ErrorAction SilentlyContinue | Where-Object { $_ -match 'GenEnums.*W1023' })
    Check 'R-1b the generated unit compiles with 0 W1023 (signed/unsigned compare, FIX165b)' (($okG) -and ($w.Count -eq 0)) (($w | Select-Object -First 2) -join ' | ')
    if ($okG) {
      $o2 = & { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'GenRoundTrip.exe') 2>&1 | ForEach-Object { "$_" } }
      $rc = $LASTEXITCODE
      $txt = $o2 -join "`n"
      Check 'R-2 the generated DUnitX tests ran and all passed (4 fixtures x 5 tests = 20)' (($rc -eq 0) -and ($txt -match 'Tests Passed\s*:\s*20') -and ($txt -match 'Tests Failed\s*:\s*0') -and ($txt -match 'Tests Errored\s*:\s*0')) "(rc $rc) $($txt.Substring([Math]::Max(0, $txt.Length - 400)))"
    }
  }

  Write-Host 'INT-FIX-A TWO GENERATED UNITS IN ONE USES LIST' -ForegroundColor Cyan
  $haveTwo = (Test-Path (Join-Path $WorkDir 'GenEnumsA.pas')) -and (Test-Path (Join-Path $WorkDir 'GenEnumsB.pas'))
  Check 'T-0 the harness wrote GenEnumsA.pas and GenEnumsB.pas' $haveTwo
  if ($haveTwo) {
    $okT = Invoke-Dcc (Join-Path $Fix 'TwoUnits.dpr') $WorkDir
    Check 'T-1 both units compile in one program (dcc64, no error)' $okT (Get-Errors 'TwoUnits')
    if ($okT) {
      $o5 = & { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'TwoUnits.exe') 2>&1 | ForEach-Object { "$_" } }
      Check 'T-2 each unit raises its OWN range exception class (two distinct classes)' (($LASTEXITCODE -eq 0) -and (($o5 -join "`n") -match 'TWOUNITS OK')) ($o5 -join ' ')
    }
  }
  if ($Exe) {
    Write-Host 'E4 THE VERB repo enum-gen' -ForegroundColor Cyan
    $Exe = (Resolve-Path $Exe).Path
    $genOut = Join-Path $WorkDir 'cli\Orm3Enums.pas'
    New-Item -ItemType Directory (Split-Path $genOut) | Out-Null
    $o3 = & { $ErrorActionPreference = 'Continue'; & $Exe repo enum-gen --in (Join-Path $Fix 'candidates.json') --legacy (Join-Path $Fix 'Legacy.pas') --output $genOut 2>&1 | ForEach-Object { "$_" } }
    $rc3 = $LASTEXITCODE
    Check 'V-1 exit 0, the unit and its Tests unit are written' (($rc3 -eq 0) -and (Test-Path $genOut) -and (Test-Path ($genOut -replace '\.pas$', 'Tests.pas'))) "(rc $rc3) $($o3 -join ' ')"
    Check 'V-2 the report names TTktVerd as skipped and the out-of-set Z=1' ((($o3 -join "`n") -match 'skipped FIELD:VERDICT') -and (($o3 -join "`n") -match 'OUT OF SET.*Z=1')) ($o3 -join ' ')
    $same = (Test-Path $genOut) -and ((Get-Content $genOut -Raw) -eq ((Get-Content (Join-Path $WorkDir 'GenEnums.pas') -Raw) -replace 'GenEnums', 'Orm3Enums'))
    Check 'V-3 the verb writes the same code as the library' $same
    $o4 = & { $ErrorActionPreference = 'Continue'; & $Exe repo enum-gen --in (Join-Path $Fix 'Legacy.pas') 2>&1 | ForEach-Object { "$_" } }
    Check 'V-4 an input that is not enum-candidates/1 is exit 1' ($LASTEXITCODE -eq 1) ($o4 -join ' ')
  } else {
    Write-Host '  [SKIP] no -Exe: the verb section (V-1..V-4) did not run; INT wires the verb' -ForegroundColor Yellow
  }
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v164-enumgen-$PID*") -and (Test-Path -LiteralPath $WorkDir)) {
    if ($script:Failed) { Write-Host "scratch folder kept: $WorkDir" } else { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: scratch folder kept: $WorkDir" } }
  }
}
if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
