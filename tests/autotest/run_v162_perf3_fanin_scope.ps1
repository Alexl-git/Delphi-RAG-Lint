#Requires -Version 7
<#
  run_v162_perf3_fanin_scope.ps1 -- PERF3.1 (1.62): `lint <file>` scans only the
  classes that CAN couple to the file's classes when it computes fan-in.

  MEASURED (PERF3, ORM3 CLIENT copy, the IDE live-lint command shape): a 2 KB
  unit with no class spent 11-12 s in ComputeAllFanIn on every keystroke-lint,
  because fan-in / instability are ON in the ORM3 config and ComputeAllFanIn
  walked every class of the project (GetReferencesFromFile + ResolveTypeCategory
  per class) although `lint <file>` reads Ca only for the file's own classes.

  A source class adds +1 to a target only through a type_use ref whose name is
  the target's name, so `lint <file>` now asks the store once
  (FindRefsNamingInFiles) which files hold such a ref and scans only their
  classes. lint-all (AOnlyFileId = 0) is unchanged.

  F1  POSITIVE CONTROL: lint uHub.pas --enable fan-in still reports THub with
      Ca 21 (21 classes in uUsers hold a THub).
  F2  the profile says how many source classes were scanned: fewer than every
      class (uOther's 6 classes never name THub), and at least uUsers' 21.
  F3  a file with no class scans 0 source classes (and reports nothing).
  F4  lint-all still scans every class (fan-in parity is pinned by
      DLTester DLT.T4ds2.LintFileClassMetricsParity).
  Run from a NEUTRAL CWD, pwsh 7.
#>
[CmdletBinding()]
param(
  [string]$Exe      = '',
  [string]$RulesDir = '',
  [string]$WorkDir  = "C:\TEMP\draglint_perf3_fanin_$PID"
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

Write-Ascii (Join-Path $proj 'uHub.pas') @'
unit uHub;

interface

type
  THub = class
  end;

implementation

end.
'@
$users = (1..21 | ForEach-Object { "  TU$($_) = class`n  public`n    F: THub;`n  end;" }) -join "`n"
Write-Ascii (Join-Path $proj 'uUsers.pas') @"
unit uUsers;

interface

uses
  uHub;

type
$users

implementation

end.
"@
$others = (1..6 | ForEach-Object { "  TO$($_) = class`n  public`n    N: Integer;`n  end;" }) -join "`n"
Write-Ascii (Join-Path $proj 'uOther.pas') @"
unit uOther;

interface

type
$others

implementation

end.
"@
Write-Ascii (Join-Path $proj 'uEmpty.pas') @'
unit uEmpty;

interface

function Nothing: Integer;

implementation

function Nothing: Integer;
begin
  Result:= 0;
end;

end.
'@

try {
  Push-Location $WorkDir
  $db  = Join-Path $WorkDir 'fi.sqlite'
  $idx = & { $ErrorActionPreference = 'Continue'; & $exePath index $proj --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'SANITY: fixture indexed' ($LASTEXITCODE -eq 0) $idx

  function Run-Lint([string[]]$al) {
    $env:DRAGLINT_PROFILE = '1'
    $o = & { $ErrorActionPreference = 'Continue'; & $exePath @al 2>&1 | ForEach-Object { "$_" } } | Out-String
    $env:DRAGLINT_PROFILE = $null
    $o
  }
  function Scanned($text) { if ($text -match 'fan-in sources\s+(\d+) of (\d+) class\(es\)') { @([int]$Matches[1], [int]$Matches[2]) } else { @(-1, -1) } }

  $hub = Run-Lint @('lint', (Join-Path $proj 'uHub.pas'), '--db', $db, '--rules-dir', $rules, '--enable', 'fan-in')
  Check 'F1  CONTROL: THub reported with Ca 21' ($hub -match 'THub is referenced by 21 other classes') ($hub -split "`n" | Where-Object { $_ -match 'fan-in|ComputeAllFanIn' } | Select-Object -First 4 | Out-String)
  $sc = Scanned $hub
  Check "F2  lint uHub.pas scans only classes that name THub ($($sc[0]) of $($sc[1]))" (($sc[0] -ge 21) -and ($sc[0] -lt $sc[1])) 'profile line "fan-in sources <n> of <m> class(es)" missing or not narrowed'

  $emp = Run-Lint @('lint', (Join-Path $proj 'uEmpty.pas'), '--db', $db, '--rules-dir', $rules, '--enable', 'fan-in')
  $se = Scanned $emp
  Check "F3  lint uEmpty.pas (no class) scans 0 source classes ($($se[0]) of $($se[1]))" ($se[0] -eq 0) 'profile line missing or non-zero'
  Check 'F3b lint uEmpty.pas reports no fan-in' ($emp -notmatch 'is referenced by \d+ other classes') ''

  $all = Run-Lint @('lint-all', '--db', $db, '--rules-dir', $rules, '--enable', 'fan-in')
  $sa = Scanned $all
  Check "F4  lint-all scans every class ($($sa[0]) of $($sa[1]))" (($sa[0] -gt 0) -and ($sa[0] -eq $sa[1])) ''
  Check 'F4b lint-all reports THub fan-in' ($all -match 'THub is referenced by 21 other classes') ''
}
finally {
  Pop-Location
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
if ($script:fail) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'RESULT: PASS' -ForegroundColor Green; exit 0 }
