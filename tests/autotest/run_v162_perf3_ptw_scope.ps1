#Requires -Version 7
<#
  run_v162_perf3_ptw_scope.ps1 -- PERF3.1 (1.62): `lint <file>` plans only the
  file's own routines for parameter-type-too-wide.

  MEASURED (PERF3, ORM3 CLIENT copy, the IDE live-lint command shape):
  parameter-type-too-wide took 30-44 s of every single-file lint, because
  CollectParamTooWide ran the narrow-param planner over EVERY routine of the
  index (one file read per routine) and `lint <file>` then dropped all but the
  file's findings. A finding is anchored at its routine's own file and the
  planner decides each routine independently, so scoping the routine scan to
  the file gives the same findings for it.

  P1  POSITIVE CONTROL: lint uA.pas reports UseA's parameter (TDerived -> TBase).
  P2  lint uA.pas does NOT report uB's UseB, and plans only uA's routines
      (profile 'parameter-type-too-wide: <n> routine(s) planned' = 1).
  P3  lint-all reports both and plans every routine with a parameter (2).
  Run from a NEUTRAL CWD, pwsh 7.
#>
[CmdletBinding()]
param(
  [string]$Exe      = '',
  [string]$RulesDir = '',
  [string]$WorkDir  = "C:\TEMP\draglint_perf3_ptw_$PID"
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

Write-Ascii (Join-Path $proj 'uBase.pas') @'
unit uBase;

interface

type
  TBase = class
  public
    procedure Ping;
  end;

  TDerived = class(TBase)
  public
    procedure Pong;
  end;

implementation

procedure TBase.Ping;
begin
end;

procedure TDerived.Pong;
begin
end;

end.
'@
foreach ($n in 'A', 'B') {
  Write-Ascii (Join-Path $proj "u$n.pas") @"
unit u$n;

interface

uses
  uBase;

procedure Use$n(p: TDerived);

implementation

procedure Use$n(p: TDerived);
begin
  p.Ping;
end;

end.
"@
}

try {
  Push-Location $WorkDir
  $db  = Join-Path $WorkDir 'ptw.sqlite'
  $idx = & { $ErrorActionPreference = 'Continue'; & $exePath index $proj --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'SANITY: fixture indexed' ($LASTEXITCODE -eq 0) $idx

  function Run-Lint([string[]]$al) {
    $env:DRAGLINT_PROFILE = '1'
    $o = & { $ErrorActionPreference = 'Continue'; & $exePath @al 2>&1 | ForEach-Object { "$_" } } | Out-String
    $env:DRAGLINT_PROFILE = $null
    $o
  }
  function Planned($text) { if ($text -match 'parameter-type-too-wide:\s+(\d+) routine\(s\) planned') { [int]$Matches[1] } else { -1 } }

  $a = Run-Lint @('lint', (Join-Path $proj 'uA.pas'), '--db', $db, '--rules-dir', $rules, '--rule', 'parameter-type-too-wide')
  Check 'P1  CONTROL: lint uA.pas reports UseA p (TDerived -> TBase)' ($a -match 'Parameter p of \S*UseA is declared TDerived') ($a -split "`n" | Where-Object { $_ -match 'parameter-type' } | Select-Object -First 3 | Out-String)
  Check 'P2  lint uA.pas does not report UseB' ($a -notmatch 'UseB') ''
  $pa = Planned $a
  Check "P2b lint uA.pas plans only uA's routines ($pa)" ($pa -eq 1) 'profile line "parameter-type-too-wide: <n> routine(s) planned" missing or not 1'

  $all = Run-Lint @('lint-all', '--db', $db, '--rules-dir', $rules, '--rule', 'parameter-type-too-wide')
  Check 'P3  lint-all reports UseA and UseB' (($all -match 'Parameter p of \S*UseA') -and ($all -match 'Parameter p of \S*UseB')) ''
  $pl = Planned $all
  Check "P3b lint-all plans every routine with a parameter ($pl)" ($pl -eq 2) ''
}
finally {
  Pop-Location
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
if ($script:fail) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'RESULT: PASS' -ForegroundColor Green; exit 0 }
