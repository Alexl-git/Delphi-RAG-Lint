<#
  run_v162_revfix_a.ps1 -- lane REVFIX-162A, S5 (FP-DOC.1b IsDfmBoundHandler).
    s5a  method-pascalcase over N units, each with one lowercase public method (the DFM lookup runs once per unit):
         lint-all time must grow ~linearly. Before the fix every unit walked EVERY file of the index
         (O(units x files)): 4x the units cost ~8x the time (measured 7.8x pre-fix, 2.6x after; 400 units 33.7 s -> 5.4 s).
    s5b  positive control of the lookup itself: a DFM-bound lowercase handler stays exempt, an unbound one fires
         (same shape as run_v162_FPDOC.ps1 D3, here on a project where the .dfm is NOT the first indexed file).
  Usage: pwsh -File run_v162_revfix_a.ps1 -Exe <drag-lint.exe> [-Small 100] [-Large 400] [-MaxRatio 5]
#>
param(
  [string]$Exe = '',
  [int]$Small = 100,
  [int]$Large = 400,
  [double]$MaxRatio = 5.0,
  [string]$WorkDir = "$env:TEMP\drag-lint-v162-revfixa-$PID"
)
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }; $c = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $Detail) -ForegroundColor $c
  if (-not $Ok) { $script:Failed = $true }
}
function Write-Ascii([string]$Path, [string]$Body) {
  [IO.File]::WriteAllText($Path, ($Body -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
}
function Get-Findings([string[]]$LintArgs) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @LintArgs 2>$null } | Out-String
  try { @($raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch { @() }
}
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: engine not found at $Exe" -ForegroundColor Red; exit 1 }
$Exe = (Resolve-Path $Exe).Path
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null

function Measure-Units([int]$N) {
  $d = Join-Path $WorkDir "n$N"
  New-Item -ItemType Directory -Force -Path $d | Out-Null
  for ($i = 0; $i -lt $N; $i++) {
    Write-Ascii (Join-Path $d "u$i.pas") "unit u$i;`ninterface`ntype`n  TC$i = class`n  public`n    procedure doIt$i;`n  end;`nimplementation`nprocedure TC$i.doIt$i;`nbegin`nend;`nend.`n"
  }
  $db = Join-Path $WorkDir "n$N.sqlite"
  & { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $db --library-db none 2>&1 | Out-Null }
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $f = Get-Findings @('lint-all', '--db', $db, '--rule', 'method-pascalcase', '--json')
  $sw.Stop()
  [pscustomobject]@{ N = $N; Ms = [Math]::Max(1, $sw.ElapsedMilliseconds); Count = @($f | Where-Object { $_.rule -eq 'method-pascalcase' }).Count }
}

Write-Host '== s5a  method-pascalcase scales linearly with the unit count ==' -ForegroundColor Cyan
$a = Measure-Units $Small
$b = Measure-Units $Large
$ratio = $b.Ms / $a.Ms
Check 's5a sanity: every lowercase method reported (small)' ($a.Count -eq $Small) "count=$($a.Count)"
Check 's5a sanity: every lowercase method reported (large)' ($b.Count -eq $Large) "count=$($b.Count)"
Check ("s5a {0}x units cost < {1}x time" -f ($Large / $Small), $MaxRatio) ($ratio -lt $MaxRatio) ("small={0}ms large={1}ms ratio={2:N1}" -f $a.Ms, $b.Ms, $ratio)

Write-Host '== s5b  the DFM lookup still finds the sibling .dfm ==' -ForegroundColor Cyan
$d = Join-Path $WorkDir 'dfm'
New-Item -ItemType Directory -Force -Path $d | Out-Null
Write-Ascii (Join-Path $d 'aaFirst.pas') "unit aaFirst;`ninterface`nimplementation`nend.`n"
Write-Ascii (Join-Path $d 'zzForm.pas') @'
unit zzForm;
interface
type
  TFrmZ = class
  public
    procedure handleClick(Sender: TObject);
    procedure notBound(Sender: TObject);
  end;
implementation
procedure TFrmZ.handleClick(Sender: TObject);
begin
end;
procedure TFrmZ.notBound(Sender: TObject);
begin
end;
end.
'@
Write-Ascii (Join-Path $d 'zzForm.dfm') "object FrmZ: TFrmZ`n  Left = 0`n  OnClick = handleClick`nend`n"
$db = Join-Path $WorkDir 'dfm.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $db --library-db none 2>&1 | Out-Null }
$rows = Get-Findings @('lint-all', '--db', $db, '--rule', 'method-pascalcase', '--json')
$lines = @($rows | Where-Object { $_.rule -eq 'method-pascalcase' -and $_.file_path -like '*zzForm.pas' } | ForEach-Object { [int]$_.start_line })
Check 's5b DFM-bound handleClick exempt' (-not ($lines -contains 6)) "lines=$($lines -join ',')"
Check 's5b CONTROL: unbound notBound reported' ($lines -contains 7) "lines=$($lines -join ',')"

if ($script:Failed) { Write-Host 'FAILED' -ForegroundColor Red; exit 1 }
Write-Host 'ALL PASS' -ForegroundColor Green
} finally { Remove-WorkDir $WorkDir }
