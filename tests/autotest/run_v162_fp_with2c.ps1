<#
# dl:serial: copies rules\*.scm/*.json into the shared exe dir's rules\ folder (a rules-writer; two copies racing under -Jobs would read half-written files)
  run_v162_fp_with2c.ps1 -- lane v162 FP-WITH2.2 (PLAN-162 row 4): noise-audit changes, each shape measured on a 25-site
  sample per rule per real DB (REPORT-FINAL.2.md). Each row: negative fixture + positive control.
    m  magic-literal      hex literal, long-precision float (coefficient), a literal in a call that also passes a
                          string literal (INI default / row helper), a literal in a layout-property assignment
    s  hardcoded-string   SQL fragments (SQL.Add receiver, "x AS y" select lists, bind-parameter lists), ReadBoolean /
                          WriteBoolean key calls, DbgLog calls are not UI text
  Usage: pwsh -File run_v162_fp_with2c.ps1 -Exe <drag-lint.exe> [-Rows m,s]
#>
param(
  [string]$Exe = '',
  [string[]]$Rows = @('m', 's'),
  [string]$WorkDir = "$env:TEMP\drag-lint-v162-fpwith2c-$PID"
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
$rulesDst = Join-Path (Split-Path $Exe -Parent) 'rules'
New-Item -ItemType Directory -Force -Path $rulesDst | Out-Null
$rulesSrc = (Resolve-Path (Join-Path $PSScriptRoot '..\..\rules')).Path
Copy-Item (Join-Path $rulesSrc '*.scm') $rulesDst -Force
Copy-Item (Join-Path $rulesSrc '*.json') $rulesDst -Force

if ($Rows -contains 'm') {
  Write-Host '== m  magic-literal: hex, coefficient floats, string-bearing calls, layout assignments ==' -ForegroundColor Cyan
  $f = Join-Path $WorkDir 'uMagic.pas'
  Write-Ascii $f @'
unit uMagic;

interface

implementation

procedure Run(Ini, Lbl, R: TObject; var P, Q: Double);
var
  C, V, YIn: Integer;
begin
  C := Rect(R, $00FFFF80);
  P := 15.9056225126211695515 + P * Q;
  V := Ini.ReadInteger('CMM', 'Column', 37);
  AddBtn(66, 'Set R', SetRClick);
  Lbl.Top := YIn + 13;
  Width := 900 + 7;
  V := Rect(R, 77);
  Q := Q * 0.375;
  V := Pad(R, 91);
  YIn := YIn + 29;
  V := V + $FF;
end;

end.
'@
  $n = @(Get-Findings @('lint', $f, '--json', '--rule', 'magic-literal', '--enable', 'magic-literal') | Where-Object { $_.rule -eq 'magic-literal' } | ForEach-Object { [int]$_.start_line })
  Check 'm1 hex $00FFFF80 silent' (-not ($n -contains 11)) "lines=$($n -join ',')"
  Check 'm2 15.9056225126211695515 (coefficient) silent' (-not ($n -contains 12)) "lines=$($n -join ',')"
  Check 'm3 ReadInteger(sec, key, 37) default silent' (-not ($n -contains 13)) "lines=$($n -join ',')"
  Check 'm4 AddBtn(66, Set R, ...) row helper silent' (-not ($n -contains 14)) "lines=$($n -join ',')"
  Check 'm5 Lbl.Top := YIn + 13 (layout property) silent' (-not ($n -contains 15)) "lines=$($n -join ',')"
  Check 'm6 Width := 900 + 7 (layout property) silent' (-not ($n -contains 16)) "lines=$($n -join ',')"
  Check 'm7 control: Rect(R, 77) fires' ($n -contains 17) "lines=$($n -join ',')"
  Check 'm8 control: Q * 0.375 fires' ($n -contains 18) "lines=$($n -join ',')"
  Check 'm9 control: Pad(R, 91) fires' ($n -contains 19) "lines=$($n -join ',')"
  Check 'm10 control: YIn := YIn + 29 fires' ($n -contains 20) "lines=$($n -join ',')"
  Check 'm11 control: short hex $FF still fires (v161 FP-SCOPE)' ($n -contains 21) "lines=$($n -join ',')"
}

if ($Rows -contains 's') {
  Write-Host '== s  hardcoded-string: SQL fragments, ReadBoolean / WriteBoolean keys, DbgLog ==' -ForegroundColor Cyan
  $f = Join-Path $WorkDir 'uText.pas'
  Write-Ascii $f @'
unit uText;

interface

implementation

procedure Run(Ini, Q: TObject);
var
  sTmp: string;
begin
  Ini.ReadBoolean('OGP Smartscope', 'UseUtf8 option', False);
  Ini.WriteBoolean('OGP Smartscope', 'UseUtf8 option', True);
  DbgLog('Resolve account: lookup failed for the user');
  Q.SQL.Add('  NAME AS NAME,  NOTES AS NOTES');
  Q.Params.Add('  ID AS ID,  RCOUNT AS RCOUNT,  STATIONID AS STATIONID');
  Q.Params.Add('  VALUES (:FWORK, :ID, :REASON)');
  sTmp := 'BALLOONX AS BALLOONX, BALLOONY AS BALLOONY, DPAGE AS DPAGE';
  Q.Execute('Compensation groups save failed for this group');
  ShowMessage('Compensation groups save failed for this group');
end;

end.
'@
  $n = @(Get-Findings @('lint', $f, '--json', '--rule', 'hardcoded-string', '--enable', 'hardcoded-string') | Where-Object { $_.rule -eq 'hardcoded-string' } | ForEach-Object { [int]$_.start_line })
  Check 's1 ReadBoolean keys silent' (-not ($n -contains 11)) "lines=$($n -join ',')"
  Check 's2 WriteBoolean keys silent' (-not ($n -contains 12)) "lines=$($n -join ',')"
  Check 's3 DbgLog text silent' (-not ($n -contains 13)) "lines=$($n -join ',')"
  Check 's4 Q.SQL.Add select-list silent' (-not ($n -contains 14)) "lines=$($n -join ',')"
  Check 's5 select-list "x AS y" outside SQL.Add silent' (-not ($n -contains 15)) "lines=$($n -join ',')"
  Check 's6 bind-parameter list silent' (-not ($n -contains 16)) "lines=$($n -join ',')"
  Check 's7 sTmp := select-list silent' (-not ($n -contains 17)) "lines=$($n -join ',')"
  Check 's8 control: Q.Execute text fires' ($n -contains 18) "lines=$($n -join ',')"
  Check 's9 control: ShowMessage fires' ($n -contains 19) "lines=$($n -join ',')"
}
if ($script:Failed) { Write-Host 'FAILED' -ForegroundColor Red; exit 1 }
Write-Host 'ALL PASS' -ForegroundColor Green
} finally { Remove-WorkDir $WorkDir }
