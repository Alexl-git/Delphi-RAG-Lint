# run_v161_fp_with.ps1 -- lane v161 FP-WITH: noise cuts on two generated-code rules.
#
#   w1  with-hides-outer-symbol: ONE finding per with block (Assign shape: fID, ID, fName, Name hide)  (RED on 1.60: 4)
#   w2  the finding sits on the first hiding use line
#   w3  control: a real hide in another routine still fires once
#   w4  control: a nested with is its own block -> its own finding
#   d1  doc-placeholder: a generated unit (DB-RAD region, 3 placeholders) -> ONE finding with the count (RED on 1.60: 3)
#   d2  control: a hand-written unit with 2 placeholders keeps BOTH findings
#   d3  control: the real summary stays silent
#
# Usage: pwsh -File run_v161_fp_with.ps1 -Exe <drag-lint.exe>
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v161-fpwith-$PID"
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

# The ORM3 generated Assign shape: fID := ID inside `with Source as TFpRow do`.
Emit 'uFpWith.pas' @'
unit uFpWith;
interface
type
  TFpRow = class
  private
    fID  : Integer;
    fName: string;
  public
    procedure Assign(Source: TFpRow);
    procedure Other(Dest: TFpRow);
    procedure Nested(A, B: TFpRow);
    property ID  : Integer read fID write fID;
    property Name: string  read fName write fName;
  end;
implementation
procedure TFpRow.Assign(Source: TFpRow);
begin
  with Source as TFpRow do
  begin
    fID:= ID;
    fName:= Name;
  end;
end;
procedure TFpRow.Other(Dest: TFpRow);
begin
  with Dest as TFpRow do
    fID:= ID;
end;
procedure TFpRow.Nested(A, B: TFpRow);
begin
  with A as TFpRow do
    with B as TFpRow do
      fID:= 1;
end;
end.
'@

# A generated unit: DB-RAD regions, three template placeholders.
Emit 'iFpGen.pas' @'
unit iFpGen;
interface
type
  IFpGen = interface
    {$REGION 'DB-RAD 2'}
    function GetA: string;
    /// <summary>
    /// Summary here
    /// </summary>
    property A: string read GetA;
    function GetB: string;
    /// <summary>
    /// Summary here
    /// </summary>
    property B: string read GetB;
    function GetC: string;
    /// <summary>
    /// Summary here
    /// </summary>
    property C: string read GetC;
    {$ENDREGION 'DB-RAD 2'}
    /// <summary>Does a real thing.</summary>
    procedure Real;
  end;
implementation
end.
'@

# A hand-written unit with two placeholders: both must keep firing.
Emit 'uFpHand.pas' @'
unit uFpHand;
interface
/// <summary>Summary here ...</summary>
procedure HandOne;
/// <summary>Summary here ...</summary>
procedure HandTwo;
implementation
procedure HandOne;
begin
  HandTwo;
end;
procedure HandTwo;
begin
  HandOne;
end;
end.
'@

$db = Join-Path $WorkDir 'fpwith.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $src --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
$raw = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --json 2>$null }) -join "`n"
$s = $raw.IndexOf('['); $e = $raw.LastIndexOf(']')
$all = @()
if ($s -ge 0 -and $e -gt $s) { $all = @((ConvertFrom-Json $raw.Substring($s, $e - $s + 1) | ForEach-Object { $_ })) }
Write-Host ("  raw: {0} findings" -f $all.Count)
function For2([string]$rule, [string]$file) { @($all | Where-Object { $_.rule -eq $rule -and $_.file_path -like "*$file" }) }
function LineOf([string]$File, [string]$Needle) {
  $i = 0
  foreach ($l in [IO.File]::ReadAllLines((Join-Path $src $File))) { $i++; if ($l.Contains($Needle)) { return $i } }
  throw "needle not in ${File}: $Needle"
}

$w = @(For2 'with-hides-outer-symbol' 'uFpWith.pas')
$aLine = LineOf 'uFpWith.pas' 'fID:= ID;'
$otherLine = (LineOf 'uFpWith.pas' 'with Dest as') + 1
$nestLine = LineOf 'uFpWith.pas' 'fID:= 1;'
$inAssign = @($w | Where-Object { $_.start_line -ge $aLine - 2 -and $_.start_line -le $aLine + 2 })
Check 'w1 Assign with block: ONE finding (fID, ID, fName, Name all hide)' ($inAssign.Count -eq 1) ("got " + $inAssign.Count + " of " + $w.Count + " total")
Check 'w2 the one finding is on the first hiding line' ($inAssign.Count -eq 1 -and $inAssign[0].start_line -eq $aLine) ''
Check 'w3 control: a real hide in another routine fires once' (@($w | Where-Object { $_.start_line -eq $otherLine }).Count -eq 1) ("lines: " + (($w | ForEach-Object { $_.start_line }) -join ','))
Check 'w4 control: the nested with is its own finding' (@($w | Where-Object { $_.start_line -eq $nestLine }).Count -ge 1) ''

$g = @(For2 'doc-placeholder' 'iFpGen.pas')
Check 'd1 generated unit: ONE doc-placeholder finding' ($g.Count -eq 1) ("got " + $g.Count)
Check 'd1b and it carries the count' ($g.Count -eq 1 -and $g[0].message -match '\b3\b') ''
$h = @(For2 'doc-placeholder' 'uFpHand.pas')
Check 'd2 control: hand-written unit keeps both placeholder findings' ($h.Count -eq 2) ("got " + $h.Count)
$realLine = LineOf 'iFpGen.pas' 'procedure Real;'
Check 'd3 control: the real summary is silent' (@($g | Where-Object { $_.start_line -eq $realLine }).Count -eq 0) ''

Write-Host ("`nv161 FP-WITH: {0} passed, {1}" -f $script:Passed, $(if ($script:Failed) { 'FAILED' } else { 'ALL GREEN' }))
if ($script:Failed) { exit 1 }
} finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
