# run_v162_fp_with2.ps1 -- lane v162 FP-WITH2: with-hides-outer-symbol names EVERY hidden name of a with block.
#
#   m1  a with block hiding three names -> still ONE finding, message ends "(+2 more: B, C)"
#   m2  control: a with block hiding one name (used twice) -> ONE finding, NO "(+" suffix
#   m3  control: a with block hiding two names -> "(+1 more: B)"
#
# Usage: pwsh -File run_v162_fp_with2.ps1 -Exe <drag-lint.exe>
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v162-fpwith2-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false; $script:Passed = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $n) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory -Force $src | Out-Null
function Emit([string]$name, [string]$text) {
  [IO.File]::WriteAllText((Join-Path $src $name), (($text -replace "`r`n", "`n") -replace "`n", "`r`n"), [Text.Encoding]::ASCII)
}

Emit 'uFpWith2.pas' @'
unit uFpWith2;
interface
type
  TFpBox = class
  public
    A: Integer;
    B: Integer;
    C: Integer;
  end;
procedure Three(Box: TFpBox);
procedure OneTwice(Box: TFpBox);
procedure Two(Box: TFpBox);
implementation
procedure Three(Box: TFpBox);
var A, B, C: Integer;
begin
  with Box do
  begin
    A:= 1;
    B:= 2;
    A:= 3;
    C:= 4;
  end;
end;
procedure OneTwice(Box: TFpBox);
var A: Integer;
begin
  with Box do
  begin
    A:= 1;
    A:= 2;
  end;
end;
procedure Two(Box: TFpBox);
var A, B: Integer;
begin
  with Box do
  begin
    A:= 1;
    B:= 2;
  end;
end;
end.
'@

$db = Join-Path $WorkDir 'fpwith2.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$raw = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --json 2>$null }) -join "`n"
$s = $raw.IndexOf('['); $e = $raw.LastIndexOf(']')
$all = @()
if ($s -ge 0 -and $e -gt $s) { $all = @((ConvertFrom-Json $raw.Substring($s, $e - $s + 1) | ForEach-Object { $_ })) }
Write-Host ("  raw: {0} findings" -f $all.Count)
$w = @($all | Where-Object { $_.rule -eq 'with-hides-outer-symbol' -and $_.file_path -like '*uFpWith2.pas' })
function LineOf([string]$Needle) {
  $i = 0
  foreach ($l in [IO.File]::ReadAllLines((Join-Path $src 'uFpWith2.pas'))) { $i++; if ($l.Contains($Needle)) { return $i } }
  throw "needle not found: $Needle"
}
$tLine = (LineOf 'var A, B, C') ; $oLine = (LineOf 'var A: Integer'); $wLine = (LineOf 'var A, B: Integer')
$fT = @($w | Where-Object { $_.start_line -gt $tLine -and $_.start_line -lt $oLine })
$fO = @($w | Where-Object { $_.start_line -gt $oLine -and $_.start_line -lt $wLine })
$fW = @($w | Where-Object { $_.start_line -gt $wLine })
Write-Host ("  Three: {0}  OneTwice: {1}  Two: {2}" -f $fT.Count, $fO.Count, $fW.Count)
Check 'm1 three hidden names: ONE finding' ($fT.Count -eq 1) ("got " + $fT.Count)
Check 'm1b message names the other two' ($fT.Count -eq 1 -and $fT[0].message -match '\(\+2 more: B, C\)') ($fT | ForEach-Object { $_.message })
Check 'm2 control: one name used twice: ONE finding' ($fO.Count -eq 1) ("got " + $fO.Count)
Check 'm2b control: ... and no suffix' ($fO.Count -eq 1 -and $fO[0].message -notmatch '\(\+') ($fO | ForEach-Object { $_.message })
Check 'm3 control: two hidden names: (+1 more: B)' ($fW.Count -eq 1 -and $fW[0].message -match '\(\+1 more: B\)') ($fW | ForEach-Object { $_.message })

Write-Host ("`nv162 FP-WITH2: {0} passed, {1}" -f $script:Passed, $(if ($script:Failed) { 'FAILED' } else { 'ALL GREEN' }))
if ($script:Failed) { exit 1 }
} finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
