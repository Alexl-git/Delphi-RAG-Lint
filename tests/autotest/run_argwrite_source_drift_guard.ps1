<#
  run_argwrite_source_drift_guard.ps1 -- v163 HOTFIX-RANGE: a source edited DURING the resolve pass must not kill it.

  PersistGlobalArgWrites (Storage.SQLite, 1.52 EXTGAPS2 + 1.63 FOLD-FLOW F11) re-reads every candidate's source
  from DISK, minutes after the parse and after the stale-file prescan. Its nested SelfReceiver indexed
  Text[ACol - 1] with no bound, so a field read whose line got SHORTER on disk in that window raised
  "ERangeError: Range check error" and rolled the whole calls pass back (1.63.0-alpha, 2026-12-02: a lane edited
  CallResolver.pas while its worktree was indexing; FATAL "[call-edge capture] shape=whole-db written=142097").

  D1  the engine reaches gate 'argwrites' (DRAGLINT_TEST_GATE_argwrites, Core.ControlChannel.TestGate) -- the
      seam the guard needs; without it D2-D4 prove nothing.
  D2  with uA.pas's long field-read line shortened AT the gate, the index exits 0 and prints no Range check error
      (RED on 4f026dab0).
  D3  POSITIVE CONTROL: uB.pas (untouched) still gets its data_flows 'field' / 'argout' row for Bump(FCount).
  D4  CONTROL RUN without the gate writes the same uB row (the drift run lost nothing it should keep).

  Hermetic: the fixture is generated under -WorkDir (7-bit ASCII, CRLF).
  Usage: pwsh -File tests\autotest\run_argwrite_source_drift_guard.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-argwrite-drift-$PID",
  [switch]$KeepWorkDir
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false; $script:Passed = 0; $script:FailCount = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $n) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { $script:FailCount++; if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Ascii = [Text.Encoding]::ASCII
function Put([string]$Path, [string[]]$Lines) { [IO.File]::WriteAllText($Path, (($Lines -join "`r`n") + "`r`n"), $Ascii) }

$LongRead = '  Result :=' + (' ' * 60) + 'FValue;'
$UA = @('unit uA;', '', 'interface', '', 'type', '  TFoo = class', '  private', '    FValue: Integer;', '  public',
        '    function Get: Integer;', '  end;', '', 'implementation', '', 'function TFoo.Get: Integer;', 'begin',
        $LongRead, 'end;', '', 'end.')
$UB = @('unit uB;', '', 'interface', '', 'type', '  TBar = class', '  private', '    FCount: Integer;', '  public',
        '    procedure Go;', '  end;', '', 'procedure Bump(var X: Integer);', '', 'implementation', '',
        'procedure Bump(var X: Integer);', 'begin', '  Inc(X);', 'end;', '', 'procedure TBar.Go;', 'begin',
        '  Bump(FCount);', 'end;', '', 'end.')
$Dpr = @('program Fx;', '', 'uses', "  uA in 'uA.pas',", "  uB in 'uB.pas';", '', 'begin', 'end.')

function New-Fixture([string]$Dir) {
  New-Item -ItemType Directory -Force $Dir | Out-Null
  Put (Join-Path $Dir 'uA.pas') $UA; Put (Join-Path $Dir 'uB.pas') $UB; Put (Join-Path $Dir 'Fx.dpr') $Dpr
}
function FieldRows([string]$Db) {
  $o = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $Db --json --query "SELECT dst_name FROM data_flows WHERE dst_kind = 'field' AND src_kind = 'argout'" 2>$null } | Out-String)
  $j = $null; try { $j = $o | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  if (-not $j) { return , @() }
  return , @($j.rows | ForEach-Object { $_[0] })   # rows are POSITIONAL arrays
}
function Run-Index([string]$Dir, [string]$Gate) {
  $Db = Join-Path $Dir 'fx.sqlite'
  $Err = Join-Path $Dir 'idx.err'; $Out = Join-Path $Dir 'idx.log'
  $Saved = $env:DRAGLINT_TEST_GATE_argwrites
  try {
    $env:DRAGLINT_TEST_GATE_argwrites = $Gate
    $P = Start-Process -FilePath $Exe -ArgumentList @('index', $Dir, '--db', $Db) -RedirectStandardOutput $Out `
           -RedirectStandardError $Err -WindowStyle Hidden -PassThru; $null = $P.Handle
  } finally { $env:DRAGLINT_TEST_GATE_argwrites = $Saved }
  $Reached = $false
  if ($Gate) {
    $Mark = Join-Path $Gate 'argwrites.reached'
    $Sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not (Test-Path $Mark) -and -not $P.HasExited -and $Sw.Elapsed.TotalSeconds -lt 120) { Start-Sleep -Milliseconds 100 }
    $Reached = Test-Path $Mark
    if ($Reached) {
      # the drift: the field-read line gets SHORTER than the column the index recorded for FValue
      Put (Join-Path $Dir 'uA.pas') ($UA | ForEach-Object { if ($_ -eq $LongRead) { '  Result := 0;' } else { $_ } })
    }
    [IO.File]::WriteAllText((Join-Path $Gate 'argwrites.go'), 'go', $Ascii)
  }
  if (-not $P.WaitForExit(180000)) { $P.Kill($true) }
  [pscustomobject]@{ Exit = $P.ExitCode; Err = [IO.File]::ReadAllText($Err); Db = $Db; Reached = $Reached }
}

Write-Host "run_argwrite_source_drift_guard -- exe $Exe"
New-Item -ItemType Directory -Force $WorkDir | Out-Null
try {
  $Drift = Join-Path $WorkDir 'drift'; New-Fixture $Drift
  $GateDir = Join-Path $WorkDir 'gate'; New-Item -ItemType Directory -Force $GateDir | Out-Null
  $R = Run-Index $Drift $GateDir
  Check 'D1 the engine reached gate argwrites (seam present)' $R.Reached
  $Range = $R.Err -match 'Range check error'
  Check 'D2 a source shortened at the gate does not kill the pass (exit 0, no Range check error)' (($R.Exit -eq 0) -and -not $Range) `
    ("exit=$($R.Exit); " + (($R.Err -split "`n" | Select-String 'FATAL|Range|failing') -join ' | '))
  $Rows = FieldRows $R.Db
  Check 'D3 POSITIVE CONTROL: untouched uB keeps its field argout row (FCount)' ($Rows -contains 'FCount') "rows: $($Rows -join ',')"

  $Ctl = Join-Path $WorkDir 'control'; New-Fixture $Ctl
  $C = Run-Index $Ctl ''
  $CRows = FieldRows $C.Db
  Check 'D4 CONTROL (no gate): exit 0 and the same FCount row' (($C.Exit -eq 0) -and ($CRows -contains 'FCount')) "exit=$($C.Exit) rows: $($CRows -join ',')"
}
finally {
  if (-not $KeepWorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
Write-Host ("run_argwrite_source_drift_guard: {0} passed, {1} failed" -f $script:Passed, $script:FailCount)
if ($script:Failed) { exit 1 } else { exit 0 }
