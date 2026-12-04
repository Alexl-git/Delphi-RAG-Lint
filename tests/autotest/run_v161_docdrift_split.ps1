<#
  run_v161_docdrift_split.ps1 -- 1.61 DOCDRIFT (PLAN-161 row 14).

  Pins two things:

  A. THE SPLIT. doc-drift now means "a HUMAN-written doc disagrees with the
     code". Engine-written text that is merely behind the index (a managed
     facts block, a marked <summary>) is reported under its own id,
     doc-engine-refresh, at `info`. 1.60 FP-NOISE sampled ORM3 doc-drift: 0 of
     10 came from a code change.
       S1  a stale managed facts block       -> doc-engine-refresh, NOT doc-drift
       S2  a <returns> on a procedure        -> doc-drift, NOT doc-engine-refresh
       S3  `rules --json` lists the id: documentation / info / default ON
       S4  `--fix --apply --fix-rule doc-engine-refresh` clears S1
       S5  after the fix the block is current (no finding of either id)
       M1  (v163 REV-MISC) an old dl:ok doc-drift marker does not cover it: the
           finding comes back on the marked line (the migration is visible)
       M2  re-marked dl:ok doc-engine-refresh covers it (M1's positive control)

  B. THE "Called from" FILE-NAME CASE FLIP (PROBE2-EXT REPORT-A row e). The
     renderer prints ExtractFileName(files.path), and the stored spelling follows
     the index argument's spelling, so `(uCaller.pas)` vs `(UCALLER.PAS)` flips
     between index runs. A case-only file-name difference is not drift.
       C1  file name re-cased in a WINDOWED list (7 callers, cap 5; the window
           branch of BlockDrifted byte-compares) -> no finding of either id
       C2  POSITIVE CONTROL: a routine name changed in the same entry
                                               -> doc-engine-refresh (the
           compare did not simply go blind)
       C0  SANITY: the freshly documented unit reports neither id

  Run from a NEUTRAL CWD, pwsh 7. Exit 0 = all PASS.
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$script:fail = $false
$script:npass = 0
$script:nfail = 0
function Check([string]$n, [bool]$ok, [string]$d = '') {
  if ($ok) { Write-Host "[PASS] $n" -ForegroundColor Green; $script:npass++ }
  else { Write-Host "[FAIL] $n" -ForegroundColor Red; if ($d) { Write-Host "       $d" -ForegroundColor DarkGray }; $script:fail = $true; $script:nfail++ }
}
function Write-Ascii([string]$p, [string]$t) {
  [System.IO.File]::WriteAllText($p, (($t -replace "`r`n", "`n") -replace "`n", "`r`n"), [System.Text.Encoding]::ASCII)
}

$exePath = (Resolve-Path $Exe).Path
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) "draglint_v161_docdrift_$PID"
if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
$work = Join-Path $scratch 'src'
[void](New-Item -ItemType Directory -Path $work -Force)
$db = Join-Path $scratch 'split.sqlite'
$target = Join-Path $work 'uTarget.pas'
$caller = Join-Path $work 'uCaller.pas'

Write-Ascii $target @'
unit uTarget;

interface

type
  /// <summary>Holds the routines under test.</summary>
  TTarget = class
  public
    /// <summary>Does the work.</summary>
    procedure Work;
    /// <summary>Does nothing useful.</summary>
    procedure Plain;
  end;

implementation

procedure TTarget.Work;
begin
end;

procedure TTarget.Plain;
begin
end;

end.
'@

Write-Ascii $caller @'
unit uCaller;

interface

/// <summary>Calls the target (1).</summary>
procedure Drive1;
/// <summary>Calls the target (2).</summary>
procedure Drive2;
/// <summary>Calls the target (3).</summary>
procedure Drive3;
/// <summary>Calls the target (4).</summary>
procedure Drive4;
/// <summary>Calls the target (5).</summary>
procedure Drive5;
/// <summary>Calls the target (6).</summary>
procedure Drive6;
/// <summary>Calls the target (7).</summary>
procedure Drive7;

implementation

uses uTarget;

procedure Drive1;
var
  T: TTarget;
begin
  T := TTarget.Create;
  try
    T.Work;
  finally
    T.Free;
  end;
end;

procedure Drive2;
var
  T: TTarget;
begin
  T := TTarget.Create;
  try
    T.Work;
  finally
    T.Free;
  end;
end;

procedure Drive3;
var
  T: TTarget;
begin
  T := TTarget.Create;
  try
    T.Work;
  finally
    T.Free;
  end;
end;

procedure Drive4;
var
  T: TTarget;
begin
  T := TTarget.Create;
  try
    T.Work;
  finally
    T.Free;
  end;
end;

procedure Drive5;
var
  T: TTarget;
begin
  T := TTarget.Create;
  try
    T.Work;
  finally
    T.Free;
  end;
end;

procedure Drive6;
var
  T: TTarget;
begin
  T := TTarget.Create;
  try
    T.Work;
  finally
    T.Free;
  end;
end;

procedure Drive7;
var
  T: TTarget;
begin
  T := TTarget.Create;
  try
    T.Work;
  finally
    T.Free;
  end;
end;

end.
'@

function Run([string[]]$a) {
  & { $ErrorActionPreference = 'Continue'; & $exePath @a 2>&1 | ForEach-Object { "$_" } } | Out-String
}
function Reindex { $null = Run @('index', $work, '--db', $db) }
function LintRows {
  $o = & { $ErrorActionPreference = 'Continue'; & $exePath lint $target --db $db --project-rules --json 2>$null } | Out-String
  try { return , @(ConvertFrom-Json $o | ForEach-Object { $_ }) } catch { Write-Host "unparsable lint output: $o"; return , @() }
}
# lint --json is a bare array with rule / start_line / message (no symbol field): select by message.
function RowsOf($rows, [string]$rule, [string]$like) { @($rows | Where-Object { $_.rule -eq $rule -and $_.message -like $like }) }
$FACTS = '*managed facts block*'
$RET = '*documented <returns> but the routine returns no value*'
function Brief($rows) { (@($rows | ForEach-Object { "$($_.rule)@$($_.start_line):$($_.message)" }) -join ' | ') }

Push-Location ([System.IO.Path]::GetTempPath())
try {
  Reindex
  $null = Run @('document', '--unit', $target, '--db', $db, '--apply', '--no-backup')
  Reindex
  # The human error is added AFTER document --apply: the writer drops a <returns> on a procedure.
  $txt = [System.IO.File]::ReadAllText($target).Replace("    /// <summary>Does nothing useful.</summary>
", "    /// <summary>Does nothing useful.</summary>
    /// <returns>A value a procedure cannot return.</returns>
")
  [System.IO.File]::WriteAllText($target, $txt, [System.Text.Encoding]::ASCII)
  Reindex
  Check 'SETUP: document --apply wrote a Called from entry for Work' ($txt -match 'Called from: uCaller\.Drive\d \(uCaller\.pas\)') $txt
  # Seven callers over a cap of five: the list is a WINDOW, which BlockDrifted byte-compares -- the path the case flip reached.
  Check 'SETUP: the Called from list is a window (+N more)' ($txt -match 'Called from: [^<]*\(\+\d+ more\)') $txt
  Check 'SETUP: the human <returns> on Plain is in place' ($txt -match '<returns>A value a procedure') $txt

  # --- C0 sanity: freshly documented, nothing stale ----------------------------
  $r = LintRows
  Check 'C0 fresh block: no doc-engine-refresh' ((RowsOf $r 'doc-engine-refresh' '*').Count -eq 0) (Brief $r)
  Check 'C0 fresh block: no facts-block doc-drift' ((RowsOf $r 'doc-drift' $FACTS).Count -eq 0) (Brief $r)

  # --- S2: human-written <returns> on a procedure stays doc-drift --------------
  Check 'S2 <returns> on a procedure is doc-drift' ((RowsOf $r 'doc-drift' $RET).Count -ge 1) (Brief $r)
  Check 'S2 <returns> on a procedure is NOT doc-engine-refresh' ((RowsOf $r 'doc-engine-refresh' $RET).Count -eq 0) (Brief $r)

  # --- C1: case-only file-name flip is not drift --------------------------------
  [System.IO.File]::WriteAllText($target, $txt.Replace('(uCaller.pas)', '(UCALLER.PAS)'), [System.Text.Encoding]::ASCII)
  Reindex
  $r = LintRows
  Check 'C1 file-name case flip: no doc-engine-refresh' ((RowsOf $r 'doc-engine-refresh' '*').Count -eq 0) (Brief $r)
  Check 'C1 file-name case flip: no facts-block doc-drift' ((RowsOf $r 'doc-drift' $FACTS).Count -eq 0) (Brief $r)

  # --- C2 / S1: a real content change in the entry IS stale ---------------------
  [System.IO.File]::WriteAllText($target, $txt.Replace('uCaller.Drive1 (uCaller.pas)', 'uCaller.Gone (uCaller.pas)'), [System.Text.Encoding]::ASCII)
  Reindex
  $r = LintRows
  $er = RowsOf $r 'doc-engine-refresh' '*'
  Check 'C2/S1 stale facts block is doc-engine-refresh' ($er.Count -ge 1) (Brief $r)
  Check 'S1 doc-engine-refresh severity is info' ($er.Count -ge 1 -and $er[0].severity -eq 'info') (Brief $er)
  Check 'S1 stale facts block is NOT doc-drift (facts message)' ((RowsOf $r 'doc-drift' $FACTS).Count -eq 0) (Brief $r)

  # --- M1 / M2 (v163 REV-MISC, REV-161 should-fix 5): the split's MIGRATION is visible ---------
  # No alias: a `dl:ok doc-drift` marker that used to cover a stale facts block no longer covers it,
  # and the reviewer is TOLD by the finding itself coming back on the marked line (the CHANGELOG 1.61
  # migration line says re-mark it). Re-marked as doc-engine-refresh it covers it. NOT asserted: a
  # review-marker-unused on the old marker -- the finding sits on a /// line, and MarkerBearingLines
  # (ReviewMarker.pas) never treats a /// line as marker-bearing for the unused reporter, by design.
  $stale = [System.IO.File]::ReadAllText($target)
  $erLine = if ($er.Count -ge 1) { [int]$er[0].start_line } else { 0 }
  function With-Marker([string]$rule) {
    $ls = $stale -split "`r`n"
    $ls[$erLine - 1] = $ls[$erLine - 1] + "  // dl:ok $rule -- REVIEWED 2026-12-01 v163 REV-MISC: migration control"
    [System.IO.File]::WriteAllText($target, ($ls -join "`r`n"), [System.Text.Encoding]::ASCII)
    Reindex
    return , (LintRows)
  }
  $r = With-Marker 'doc-drift'
  Check 'M1 an old dl:ok doc-drift marker does NOT cover doc-engine-refresh (finding stays)' ((@($r | Where-Object { $_.rule -eq 'doc-engine-refresh' -and $_.start_line -eq $erLine })).Count -ge 1) "line $erLine :: $(Brief $r)"
  # M2 is M1's positive control: the same line, the same marker shape, only the rule id differs.
  $r = With-Marker 'doc-engine-refresh'
  Check 'M2 re-marked dl:ok doc-engine-refresh covers it (no finding on the line)' ((@($r | Where-Object { $_.rule -eq 'doc-engine-refresh' -and $_.start_line -eq $erLine })).Count -eq 0) "line $erLine :: $(Brief $r)"
  [System.IO.File]::WriteAllText($target, $stale, [System.Text.Encoding]::ASCII)
  Reindex

  # --- S3: the catalogue ---------------------------------------------------------
  $rj = & { $ErrorActionPreference = 'Continue'; & $exePath rules --json --rule doc-engine-refresh 2>$null } | Out-String
  $cat = $null
  try { $cat = @(($rj | ConvertFrom-Json | ForEach-Object { $_ }).rules) | Where-Object { $_.id -eq 'doc-engine-refresh' } | Select-Object -First 1 } catch { }
  Check 'S3 rules --json lists doc-engine-refresh' ($null -ne $cat) $rj
  Check 'S3 category documentation, default severity info, ON, fixable' ($null -ne $cat -and $cat.category -eq 'documentation' -and $cat.default_severity -eq 'info' -and $cat.default_enabled -and $cat.fixable) $rj

  # --- S4 / S5: the fix clears it --------------------------------------------------
  $fo = Run @('lint', $target, '--db', $db, '--project-rules', '--fix', '--fix-rule', 'doc-engine-refresh', '--apply', '--no-compile-gate', '--no-backup')
  $after = [System.IO.File]::ReadAllText($target)
  Check 'S4 --fix-rule doc-engine-refresh rewrote the block' (($after -notmatch 'uCaller\.Gone') -and ($after -match 'uCaller\.Drive1 ')) $fo
  Reindex
  $r = LintRows
  Check 'S5 after the fix: no doc-engine-refresh' ((RowsOf $r 'doc-engine-refresh' '*').Count -eq 0) (Brief $r)
  Check 'S5 after the fix: the human doc-drift on Plain is untouched' ((RowsOf $r 'doc-drift' $RET).Count -ge 1) (Brief $r)
}
finally {
  Pop-Location
  try { [System.IO.Directory]::Delete($scratch, $true) } catch { }
}
Write-Host ("{0} pass, {1} fail" -f $script:npass, $script:nfail)
if ($script:fail) { exit 1 } else { exit 0 }
