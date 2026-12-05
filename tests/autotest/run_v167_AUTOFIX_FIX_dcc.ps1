<#
  run_v167_AUTOFIX_FIX_dcc.ps1 -- lane v167 AUTOFIX-FIX: three shipped autofixes wrote wrong code. This runner
  applies each fix to a scratch copy of its decline case and then BUILDS AND RUNS the bytes the engine left
  behind ("a dry run proves the plan, never the bytes"):

    else-after-exit         tests\autofix\declines\else-after-exit\inlinevar.pas: unwrapping the else block moves
                            an inline managed variable into the enclosing block -> it is finalized after 'after'
                            instead of before (the output changes).
    missing-const-param     tests\fixtures\v167\AUTOFIXFIX\cases\missing-const-param\intfimpl.pas: const on an interface
                            implementation -> E2211, the unit no longer compiles.
    method-could-be-static  tests\autofix\declines\method-could-be-static\dunitxattr.pas: DUnitX [Test] / [TestCase]
                            methods. MEASURED: DUnitX of Delphi 13 still runs them after the 1.66 fix made them
                            `class ... static` (tests=4 passed=4 both times), so this case is a GUARD, not a RED:
                            the decline of attributed members is policy (RTTI surface).
    identical-then-else     tests\autofix\declines\identical-then-else\inlinevar.pas: when the block fixer declines (a line
                            left of the branch start), the single-statement fallback unwrapped the begin..end and an
                            inline managed variable outlived it (output in|after|released).

  Per case, in a scratch folder (the case unit + its harness program from tests\fixtures\v167\AUTOFIXFIX):
    1. BASELINE (positive control of the harness): the unfixed unit builds and the program prints the expected text.
    2. lint --file <unit> --fix --fix-rule <id> --apply --no-backup (with the case's .config.json).
    3. the program builds again from the bytes on disk and prints the SAME text.
  RED on a 1.66 engine: step 3 fails for else-after-exit (output in|after|released), missing-const-param
  (F2063 / E2211) and identical-then-else (in|after|released); method-could-be-static passes there too.
  Positive controls of the fixers themselves (a case each fixer must still fix, compiled with dcc64):
  tests\autofix\run_fix_fixtures.ps1 -Filter <id> -Compile.

  Needs dcc64: SKIPs (exit 0) when rsvars.bat is missing. Counts dcc32/dcc64 before every build and waits for a
  free slot (at most 3 compilers on the machine).
  Usage: run_v167_AUTOFIX_FIX_dcc.ps1 [-Exe <drag-lint.exe>] [-Rsvars <rsvars.bat>] [-KeepScratch]
  Exit 0 = every check passed; 1 = a check failed; 2 = setup error.
#>
param(
  [string]$Exe    = '',
  [string]$Rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat',
  [switch]$KeepScratch
)
# Defaults that need the script path are resolved HERE, not in param() (Windows PowerShell 5 -File quirk).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'
$script:pass = 0; $script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else {
    $script:fail++; Write-Host "[FAIL] $Name" -ForegroundColor Red
    if ($Detail) { Write-Host ('       ' + $Detail) }
  }
}
if (-not (Test-Path $Rsvars)) { Write-Host "SKIP: no rsvars.bat ($Rsvars)" -ForegroundColor Yellow; exit 0 }
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe  = (Resolve-Path $Exe).Path
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$Tmp  = Join-Path $env:TEMP ('v167_autofixfix_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null

$MaxDcc = 3
$SlotWaitSeconds = 30
$SlotWaitTries = 20
function Wait-DccSlot {
  for ($i = 0; $i -lt $SlotWaitTries; $i++) {
    $n = @(Get-Process dcc32, dcc64 -ErrorAction SilentlyContinue).Count
    if ($n -lt $MaxDcc) { return $true }
    Start-Sleep -Seconds $SlotWaitSeconds
  }
  return $false
}

# Builds <Prog>.dpr in $Dir and runs it; returns @{ Ok; Out; Log }.
function Build-AndRun([string]$Dir, [string]$Prog) {
  if (-not (Wait-DccSlot)) { return @{ Ok = $false; Out = ''; Log = 'no free dcc slot' } }
  $log = & { $ErrorActionPreference = 'Continue'; cmd /c "call `"$Rsvars`" >nul && cd /d `"$Dir`" && dcc64 -B -Q -NSSystem;Winapi -U`"$Dir`" -E`"$Dir`" -NU`"$Dir`" `"$Prog.dpr`"" 2>&1 | ForEach-Object { "$_" } } | Out-String
  $exe = Join-Path $Dir "$Prog.exe"
  if (($log -match '\) Error: E\d+|Fatal: F\d+') -or -not (Test-Path $exe)) {
    return @{ Ok = $false; Out = ''; Log = (($log -split "`n" | Where-Object { $_ -match 'Error|Fatal' } | Select-Object -First 3) -join ' | ') }
  }
  $out = & { $ErrorActionPreference = 'Continue'; & $exe 2>&1 | ForEach-Object { "$_".Trim() } | Where-Object { $_ -ne '' } }
  [IO.File]::Delete($exe)
  return @{ Ok = $true; Out = (@($out) -join '|'); Log = '' }
}

$Cases = @(
  @{ Id = 'else-after-exit';        Case = 'inlinevar';  Prog = 'EaeInlineProg'; Expect = 'in|released|after|1|2|0' },
  @{ Id = 'missing-const-param';    Case = 'intfimpl';   Prog = 'McpIntfProg';   Expect = 'hello x|HELLO x' },
  @{ Id = 'method-could-be-static'; Case = 'dunitxattr'; Prog = 'McsDunitxProg'; Expect = 'tests=4 passed=4' },
  @{ Id = 'identical-then-else';    Case = 'inlinevar';  Prog = 'ItvInlineProg'; Expect = 'in|released|after' }
)
try {
  foreach ($c in $Cases) {
    $tag  = "$($c.Id)/$($c.Case)"
    $src  = Join-Path $Repo "tests\autofix\declines\$($c.Id)"
    # 1.67 INT: a case whose rule no longer fires (FP-F1: missing-const-param skips interface implementations) left
    # tests\autofix\declines (its positive control could not hold) and lives beside the harness programs.
    if (-not (Test-Path (Join-Path $src "$($c.Case).pas"))) { $src = Join-Path $Repo "tests\fixtures\v167\AUTOFIXFIX\cases\$($c.Id)" }
    $dir  = Join-Path $Tmp $c.Case
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    $unit = Join-Path $dir "$($c.Case).pas"
    [IO.File]::Copy((Join-Path $src "$($c.Case).pas"), $unit, $true)
    [IO.File]::Copy((Join-Path $Repo "tests\fixtures\v167\AUTOFIXFIX\$($c.Prog).dpr"), (Join-Path $dir "$($c.Prog).dpr"), $true)
    $cfg = @()
    $cfgPath = Join-Path $src "$($c.Case).config.json"
    if (Test-Path $cfgPath) { $cfg = @('--config', $cfgPath) }

    $b = Build-AndRun $dir $c.Prog
    Check "${tag}: baseline builds and prints '$($c.Expect)' (harness positive control)" ($b.Ok -and $b.Out -eq $c.Expect) "built=$($b.Ok) out='$($b.Out)' $($b.Log)"

    Push-Location $dir
    try {
      $fx = & { $ErrorActionPreference = 'Continue'; & $Exe lint --file $unit --fix --fix-rule $c.Id --apply --no-backup @cfg 2>&1 | ForEach-Object { "$_" } } | Out-String
    } finally { Pop-Location }
    $summary = ($fx -split "`n" | Where-Object { $_ -match '^autofix' } | Select-Object -First 1)

    $a = Build-AndRun $dir $c.Prog
    Check "${tag}: the bytes left by --fix --apply still build" $a.Ok "$summary $($a.Log)"
    Check "${tag}: ... and print the same '$($c.Expect)'" ($a.Ok -and $a.Out -eq $c.Expect) "out='$($a.Out)' $summary"
  }
} finally {
  if (-not $KeepScratch) { try { [IO.Directory]::Delete($Tmp, $true) } catch { Write-Host "note: scratch not deleted: $Tmp" } }
  else { Write-Host "scratch kept: $Tmp" }
}
Write-Host ("run_v167_AUTOFIX_FIX_dcc: {0} passed, {1} failed" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 }
exit 0