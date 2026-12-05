<#
# dl:serial: copies rules\*.scm/*.json into the shared exe dir's rules\ folder (a rules-writer; two copies racing under -Jobs would read half-written files)
  run_v162_fp_with2b.ps1 -- lane v162 FP-WITH2.1b (PLAN-162 row 3 rest). Each row: negative fixture + positive control.
    h  large-magic-number   a row-helper call statement C(Tab, 'X', ftString, 40) is a table row, not a quantity
    i  unused-unit-in-uses  config key ide_required_units (prefix list; default cx,dx; a list REPLACES the default)
  Usage: pwsh -File run_v162_fp_with2b.ps1 -Exe <drag-lint.exe> [-Rows h,i]
#>
param(
  [string]$Exe = '',
  [string[]]$Rows = @('h', 'i'),
  [string]$WorkDir = "$env:TEMP\drag-lint-v162-fpwith2b-$PID"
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

if ($Rows -contains 'h') {
  Write-Host '== h  large-magic-number: row-helper-call table initialisers ==' -ForegroundColor Cyan
  $f = Join-Path $WorkDir 'uRow.pas'
  Write-Ascii $f @'
unit uRow;

interface

implementation

procedure Build(Tab: TObject; Buf: TObject);
var
  X: Integer;
begin
  C(Tab, 'Name', ftString, 4000);
  C(Tab, 'Note', ftString, 3000);
  Pad(Buf, 4000);
  X := Compute(5000);
  if Check(7000) then X := 1;
  Cache.Put('k', V, 86400);
  Sock.Connect('host', 8080);
  Exec('UPDATE T SET X = 1', 3600);
  if X > 0 then C(Tab, 'Code', ftString, 2000);
  FieldDefs.Add('Memo', ftMemo, 9000);
end;

end.
'@
  $n = @(Get-Findings @('lint', $f, '--json', '--rule', 'large-magic-number') | Where-Object { $_.rule -eq 'large-magic-number' } | ForEach-Object { [int]$_.start_line })
  Check 'h1 C(Tab, Name, ftString, 4000) silent' (-not ($n -contains 11)) "lines=$($n -join ',')"
  Check 'h2 C(Tab, Note, ftString, 3000) silent' (-not ($n -contains 12)) "lines=$($n -join ',')"
  Check 'h3 control: Pad(Buf, 4000) (no string arg) fires' ($n -contains 13) "lines=$($n -join ',')"
  Check 'h4 control: X := Compute(5000) fires' ($n -contains 14) "lines=$($n -join ',')"
  Check 'h5 control: if Check(7000) fires' ($n -contains 15) "lines=$($n -join ',')"
  # REVFIX-162A S3: a string argument alone is not a table row -- only a field-definition row (ftXxx) is.
  Check 'h6 control: Cache.Put(k, V, 86400) TTL fires' ($n -contains 16) "lines=$($n -join ',')"
  Check 'h7 control: Sock.Connect(host, 8080) fires' ($n -contains 17) "lines=$($n -join ',')"
  Check 'h8 control: Exec(sql, 3600) fires' ($n -contains 18) "lines=$($n -join ',')"
  Check 'h9 row after then: C(Tab, Code, ftString, 2000) silent' (-not ($n -contains 19)) "lines=$($n -join ',')"
  Check 'h10 FieldDefs.Add(Memo, ftMemo, 9000) silent' (-not ($n -contains 20)) "lines=$($n -join ',')"
}

if ($Rows -contains 'i') {
  Write-Host '== i  unused-unit-in-uses: ide_required_units config key ==' -ForegroundColor Cyan
  $d = Join-Path $WorkDir 'i'
  New-Item -ItemType Directory -Force -Path $d | Out-Null
  foreach ($u in 'cxGraphics', 'tmsFoo', 'UtilsX') {
    Write-Ascii (Join-Path $d "$u.pas") "unit $u;`ninterface`ntype T$u`_Stub = class end;`nimplementation`nend.`n"
  }
  Write-Ascii (Join-Path $d 'cxGrid.pas') "unit cxGrid;`ninterface`ntype TcxGrid = class end;`nimplementation`nend.`n"
  Write-Ascii (Join-Path $d 'uForm.pas') @'
unit uForm;
interface
uses cxGrid, cxGraphics, tmsFoo, UtilsX;
type TForm1 = class
  cxGrid1: TcxGrid;
end;
implementation
end.
'@
  Write-Ascii (Join-Path $d 'uForm.dfm') "object Form1: TForm1`n  object cxGrid1: TcxGrid`n  end`nend`n"
  $db = Join-Path $WorkDir 'i.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $cfg = Join-Path $WorkDir 'i-cfg.json'
  Write-Ascii $cfg '{ "ide_required_units": ["tms"] }'
  function Hit($Found, [string]$Unit) { @($Found | Where-Object { $_.rule -eq 'unused-unit-in-uses' -and $_.file_path -like '*\uForm.pas' -and $_.message -match [regex]::Escape($Unit) }).Count -gt 0 }
  $def = Get-Findings @('lint-all', '--db', $db, '--rule', 'unused-unit-in-uses', '--json')
  $cus = Get-Findings @('lint-all', '--db', $db, '--rule', 'unused-unit-in-uses', '--json', '--config', $cfg)
  Check 'i1 default: cxGraphics silent (fixed cx/dx prefixes)' (-not (Hit $def 'cxGraphics'))
  Check 'i2 default control: tmsFoo fires' (Hit $def 'tmsFoo')
  Check 'i3 default control: UtilsX fires' (Hit $def 'UtilsX')
  Check 'i4 key ["tms"]: tmsFoo silent' (-not (Hit $cus 'tmsFoo'))
  Check 'i5 key ["tms"] replaces the default: cxGraphics fires' (Hit $cus 'cxGraphics')
  Check 'i6 key ["tms"] control: UtilsX fires' (Hit $cus 'UtilsX')
}
if ($script:Failed) { Write-Host 'FAILED' -ForegroundColor Red; exit 1 }
Write-Host 'ALL PASS' -ForegroundColor Green
} finally { Remove-WorkDir $WorkDir }
