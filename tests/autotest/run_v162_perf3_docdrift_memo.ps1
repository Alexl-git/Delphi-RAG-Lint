#Requires -Version 7
<#
  run_v162_perf3_docdrift_memo.ps1 -- PERF3.1 (1.62): doc-drift reads each
  file ONCE, not once per documented declaration.

  MEASURED (PERF3, drag-lint's own index, DRAGLINT_PROFILE): ExistingDocFor was
  198 s of a 612 s `lint-all --rule doc-drift` -- 6,620 decls in 610 files, and
  every decl re-read its file, re-queried every symbol of the file and
  re-scanned its doc regions. TDocumenter.ExistingDocForSymbol now remembers
  the last file (keyed by store, path and last-write time).

  D1  POSITIVE CONTROL: the doc-drift phase examined the unit's documented decls
      (its ExistingDocFor profile line is printed).
  D2  the profile says ONE file read for the unit's 3 documented decls.
  Findings parity old vs new engine is measured on drag-lint's own index (PERF3
  REPORT-FINAL): the memo changes no answer.
  Run from a NEUTRAL CWD, pwsh 7.
#>
[CmdletBinding()]
param(
  [string]$Exe      = '',
  [string]$RulesDir = '',
  [string]$WorkDir  = "C:\TEMP\draglint_perf3_ddmemo_$PID"
)
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $RulesDir) { $RulesDir = "$PSScriptRoot\..\..\rules" }
$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check($n, $ok, $d) { Write-Host ("[{0}] {1}" -f (@('FAIL', 'PASS')[[int][bool]$ok]), $n) -ForegroundColor (@('Red', 'Green')[[int][bool]$ok]); if (-not $ok) { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:fail = $true } }
function Write-Ascii($p, $t) { [IO.File]::WriteAllText($p, (($t -replace "`r`n", "`n") -replace "`n", "`r`n"), [Text.Encoding]::ASCII) }

$exePath = (Resolve-Path $Exe).Path
$rules   = (Resolve-Path $RulesDir).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$proj = Join-Path $WorkDir 'proj'
New-Item -ItemType Directory -Path $proj -Force | Out-Null
$unit = Join-Path $proj 'uDocs.pas'
$body = @'
unit uDocs;

interface

/// <summary>Adds two numbers.</summary>
/// <param name="X">First.</param>
/// <param name="B">Second.</param>
/// <returns>The sum.</returns>
function Add(A, B: Integer): Integer;

/// <summary>Doubles a number.</summary>
/// <param name="A">The number.</param>
/// <returns>Twice A.</returns>
function Twice(A: Integer): Integer;

/// <summary>Negates a number.</summary>
/// <param name="A">The number.</param>
/// <returns>Minus A.</returns>
function Neg(A: Integer): Integer;

implementation

function Add(A, B: Integer): Integer;
begin
  Result:= A + B;
end;

function Twice(A: Integer): Integer;
begin
  Result:= A * 2;
end;

function Neg(A: Integer): Integer;
begin
  Result:= -A;
end;

end.
'@
Write-Ascii $unit $body

try {
  Push-Location $WorkDir
  $db  = Join-Path $WorkDir 'dd.sqlite'
  $idx = & { $ErrorActionPreference = 'Continue'; & $exePath index $proj --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'SANITY: fixture indexed' ($LASTEXITCODE -eq 0) $idx

  function Run-DocDrift {
    $env:DRAGLINT_PROFILE = '1'
    $o = & { $ErrorActionPreference = 'Continue'; & $exePath lint-all --db $db --rules-dir $rules --rule doc-drift 2>&1 | ForEach-Object { "$_" } } | Out-String
    $env:DRAGLINT_PROFILE = $null
    $o
  }
  $r1 = Run-DocDrift
  Check 'D1  CONTROL: the doc-drift phase ran ExistingDocFor' ($r1 -match 'ExistingDocFor\s+\d') ($r1 -split "`n" | Where-Object { $_ -match 'doc-drift|ExistingDoc' } | Select-Object -First 4 | Out-String)
  $reads = if ($r1 -match '(\d+) file read\(s\) for (\d+) decl\(s\)') { @([int]$Matches[1], [int]$Matches[2]) } else { @(-1, -1) }
  Check "D2  one file read for the unit's 3 documented decls ($($reads[0]) for $($reads[1]))" (($reads[0] -eq 1) -and ($reads[1] -eq 3)) 'profile "<n> file read(s) for <m> decl(s)" missing or not 1 for 3'
}
finally {
  Pop-Location
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
if ($script:fail) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'RESULT: PASS' -ForegroundColor Green; exit 0 }
