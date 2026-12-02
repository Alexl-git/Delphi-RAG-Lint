# run_v163_FOLD_FLOW.ps1 -- 1.63 FOLD-FLOW (lane FOLD-FLOW): two data_flows emit facts.
#   F1   a class-field SOURCE row (src_kind 'field') carries the position of the field read it came from:
#        src_line / src_col = the read (bare `F` or `Self.F`), through a local too (the read site, not the use).
#        Before 1.63 every field source row had src_line = src_col = 0.
#        Negative twin: a unit-variable source (src_kind 'global') keeps src_line 0 (contract unchanged).
#        Positive control: a 'ref' source keeps its own position; the LK-PROOF reader shape
#        (src_line = mention line AND src_name = field) now finds the field mention directly.
#   F11  HB3 argout extended (post-bind calls pass, PersistGlobalArgWrites):
#        - a QUALIFIED unit variable `U.G` passed to a var / out parameter of a resolved project routine
#          gets the 'global' row a bare `G` gets;
#        - a class FIELD of Self (bare `F` or `Self.F`, the field of the routine's class or an ancestor)
#          passed to a var / out parameter gets a dst_kind 'field' row (dst_index = the argument position =
#          the pass's mark, src_kind 'argout', src_line / src_col = the call ref, src_name = the callee).
#        Negative twins: a const parameter, a field of ANOTHER object (`B.FCount`), a by-value parameter
#        write no row; a re-index re-derives each row once.
#
# Usage: pwsh -File tests/autotest/run_v163_FOLD_FLOW.ps1 [-Exe <path>]
[CmdletBinding()]
param(
    [string] $Exe = '',
    [string] $WorkDir = "$env:TEMP\drag-lint-v163-foldflow-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Pass = 0; $script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
    if ($Ok) { $script:Pass++; Write-Host "  [PASS] $Name" -ForegroundColor Green }
    else     { $script:Fail++; Write-Host "  [FAIL] $Name  $Detail" -ForegroundColor Red }
}
function Sql([string]$Db, [string]$Q) { ((& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $Db --query $Q 2>&1 | ForEach-Object { "$_" } }) | Where-Object { $_ -notmatch '^\(loaded' -and $_ -notmatch 'row\(s\) in' -and $_.Trim() -ne '' } | Select-Object -Skip 2) -join "`n" }
function IndexDir([string]$Name, [hashtable]$Files) {
    $dir = Join-Path $WorkDir $Name
    New-Item -ItemType Directory -Force $dir | Out-Null
    foreach ($k in $Files.Keys) { [IO.File]::WriteAllText((Join-Path $dir $k), ($Files[$k] -replace "`r?`n", "`r`n"), [Text.UTF8Encoding]::new($false)) }
    $db = Join-Path $WorkDir "$Name.sqlite"
    & { $ErrorActionPreference = 'Continue'; & $Exe index $dir --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
    Check "index $Name exits 0" ($LASTEXITCODE -eq 0)
    return $db
}
# 1-based line of the first fixture line containing $Marker, and the 1-based column of $Token on it
function Pos([string]$Text, [string]$Marker, [string]$Token) {
    $lines = $Text -split "`r?`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Contains($Marker)) { return @(($i + 1), ($lines[$i].IndexOf($Token) + 1)) }
    }
    throw "marker not found: $Marker"
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
New-Item -ItemType Directory -Force $WorkDir | Out-Null

# ---- F1: field source rows carry the read position ----
$f1src = @"
unit FfSrc;

interface

type
  TFoo = class
    FQuery: TObject;
    FName: string;
    FCount: Integer;
    procedure Use(A: TObject);
    function GetName: string;
    procedure Run;
  end;

var
  GVal: string;

procedure Take(const S: string);

implementation

procedure Take(const S: string);
begin
end;

procedure TFoo.Use(A: TObject);
begin
end;

function TFoo.GetName: string;
begin
  Result := '';
end;

procedure TFoo.Run;
var
  S: string;
begin
  Use(FQuery); { m-direct }
  S := FName; { m-local }
  Take(S); { m-use }
  Take(Self.FName); { m-self }
  Take(GVal); { m-global }
  Take(GetName); { m-ref }
end;

end.
"@
$x1 = IndexDir 'f1' @{ 'FfSrc.pas' = $f1src }
$pD = Pos $f1src 'm-direct' 'FQuery'
$pL = Pos $f1src 'm-local'  'FName'
$pU = Pos $f1src 'm-use'    'Take'
$pS = Pos $f1src 'm-self'   'FName'
$pG = Pos $f1src 'm-global' 'GVal'
$pR = Pos $f1src 'm-ref'    'GetName'
$r = Sql $x1 "select dst_name, dst_line, src_kind, src_name, src_line, src_col, via_local from data_flows where dst_kind='arg' and coalesce(val_class,'')='' order by dst_line, src_kind"
Check "F1 Use(FQuery) -> field source at the read $($pD[0]):$($pD[1])" ($r -match "(?m)^Use\s+$($pD[0])\s+field\s+FQuery\s+$($pD[0])\s+$($pD[1])\s+0\s*$") $r
Check "F1 S := FName; Take(S) -> field source at the READ $($pL[0]):$($pL[1]), via_local 1" ($r -match "(?m)^Take\s+$($pU[0])\s+field\s+FName\s+$($pL[0])\s+$($pL[1])\s+1\s*$") $r
Check "F1 Take(Self.FName) -> field source at FName $($pS[0]):$($pS[1])" ($r -match "(?m)^Take\s+$($pS[0])\s+field\s+FName\s+$($pS[0])\s+$($pS[1])\s+0\s*$") $r
Check 'F1 no field source row keeps src_line 0' (-not ($r -match '(?m)^\S+\s+\d+\s+field\s+\S+\s+0\s+0\s')) $r
Check 'F1 negative twin: Take(GVal) global source keeps src_line 0' ($r -match "(?m)^Take\s+$($pG[0])\s+global\s+GVal\s+0\s+0\s+0\s*$") $r
Check "F1 positive control: Take(GetName) ref source keeps its position $($pR[0]):$($pR[1])" ($r -match "(?m)^Take\s+$($pR[0])\s+ref\s+GetName\s+$($pR[0])\s+$($pR[1])\s+0\s*$") $r
# the LK-PROOF LookupFacts reader shape: a field mention found by src_line = the mention line
$lk = Sql $x1 "select dst_kind, dst_name from data_flows where src_line = $($pD[0]) and src_name = 'FQuery' collate nocase and dst_kind in ('write','arg')"
Check 'F1 LK-PROOF reader shape: src_line = mention line finds arg:Use for FQuery' ($lk -match '(?m)^arg\s+Use\s*$') $lk
$lkOld = Sql $x1 "select dst_kind, dst_name from data_flows where (src_line = $($pD[0]) or (src_line = 0 and dst_line = $($pD[0]))) and src_name = 'FQuery' collate nocase and dst_kind in ('write','arg')"
Check 'F1 LK-PROOF fallback shape (src_line = 0 OR ...) still finds it' ($lkOld -match '(?m)^arg\s+Use\s*$') $lkOld

# ---- F11: argout of a qualified U.G and of a field ----
$gsrc = @"
unit HbG;

interface

var
  GCount: Integer;

implementation

end.
"@
$f11src = @"
unit HbOut2;

interface

uses
  HbG;

type
  TBase = class
    FInh: Integer;
  end;

  TBar = class(TBase)
    FCount: Integer;
    FAny: Integer;
    procedure Run(B: TBar);
  end;

procedure Fill(var A: Integer);
procedure Peek(const A: Integer);

implementation

procedure Fill(var A: Integer);
begin
  A := 1;
end;

procedure Peek(const A: Integer);
begin
end;

procedure TBar.Run(B: TBar);
begin
  Fill(HbG.GCount); { m-qual }
  Fill(GCount); { m-bare }
  Fill(FCount); { m-field }
  Fill(Self.FAny); { m-self }
  Fill(FInh); { m-inh }
  Peek(FCount); { m-const }
  Fill(B.FCount); { m-other }
end;

end.
"@
$x11 = IndexDir 'f11' @{ 'HbG.pas' = $gsrc; 'HbOut2.pas' = $f11src }
$qQ = Pos $f11src 'm-qual'  'GCount'; $cQ = Pos $f11src 'm-qual' 'Fill'
$qB = Pos $f11src 'm-bare'  'GCount'; $cB = Pos $f11src 'm-bare' 'Fill'
$qF = Pos $f11src 'm-field' 'FCount'; $cF = Pos $f11src 'm-field' 'Fill'
$qS = Pos $f11src 'm-self'  'FAny';   $cS = Pos $f11src 'm-self' 'Fill'
$qI = Pos $f11src 'm-inh'   'FInh';   $cI = Pos $f11src 'm-inh'  'Fill'
$qC = Pos $f11src 'm-const' 'FCount'
$qO = Pos $f11src 'm-other' 'FCount'
$g = Sql $x11 "select dst_kind, dst_line, dst_col, dst_index, dst_name, src_index, src_line, src_col, src_name from data_flows where src_kind='argout' and dst_kind in ('global','field') order by dst_line"
Check "F11 positive control: Fill(GCount) bare -> global at $($qB[0]):$($qB[1])" ($g -match "(?m)^global\s+$($qB[0])\s+$($qB[1])\s+0\s+GCount\s+0\s+$($cB[0])\s+$($cB[1])\s+Fill\s*$") $g
Check "F11 Fill(HbG.GCount) qualified -> global GCount at $($qQ[0]):$($qQ[1])" ($g -match "(?m)^global\s+$($qQ[0])\s+$($qQ[1])\s+0\s+GCount\s+0\s+$($cQ[0])\s+$($cQ[1])\s+Fill\s*$") $g
Check "F11 Fill(FCount) -> field FCount at $($qF[0]):$($qF[1]) <- argout 0 of Fill" ($g -match "(?m)^field\s+$($qF[0])\s+$($qF[1])\s+0\s+FCount\s+0\s+$($cF[0])\s+$($cF[1])\s+Fill\s*$") $g
Check "F11 Fill(Self.FAny) -> field FAny at $($qS[0]):$($qS[1])" ($g -match "(?m)^field\s+$($qS[0])\s+$($qS[1])\s+0\s+FAny\s+0\s+$($cS[0])\s+$($cS[1])\s+Fill\s*$") $g
Check "F11 Fill(FInh) (ancestor's field) -> field FInh at $($qI[0]):$($qI[1])" ($g -match "(?m)^field\s+$($qI[0])\s+$($qI[1])\s+0\s+FInh\s+0\s+$($cI[0])\s+$($cI[1])\s+Fill\s*$") $g
Check 'F11 negative twin: Peek(FCount) (const) writes no row' (-not ($g -match "(?m)^\S+\s+$($qC[0])\s")) $g
Check 'F11 negative twin: Fill(B.FCount) (another object) writes no field row' (-not ($g -match "(?m)^\S+\s+$($qO[0])\s")) $g
$own = Sql $x11 "select count(*) from data_flows d join symbols s on s.id = d.owner_id where d.dst_kind='field' and d.src_kind='argout' and s.name='TBar'"
Check 'F11 the field rows carry the owning class TBar (owner_id)' ($own -match '^\s*3\s*$') $own
& { $ErrorActionPreference = 'Continue'; & $Exe index (Join-Path $WorkDir 'f11') --db $x11 --force-reparse 2>&1 | ForEach-Object { "$_" } } | Out-Null
$n = Sql $x11 "select count(*) from data_flows where src_kind='argout' and dst_kind in ('global','field') and dst_index >= 0"
Check 'F11 a re-index re-derives the rows once (5, not 10)' ($n -match '^\s*5\s*$') $n

# ---- VU pin: value-use through a field-source hop (Charts.Q.ValueFlow HopSql) ----
# HopSql unions a BOUND arm (src_kind 'ref', joined by src_line/src_col) and a NAME arm (src_kind 'field').
# Now that field rows carry src_line > 0 the arms must still not both return one row: a single read is
# one hop with no "N rows" note. Positive control: two reads into one argument ARE two rows ("2 rows").
$vusrc = @"
unit FfUse;

interface

type
  TFoo = class
    FV: string;
    procedure RunOnce;
    procedure RunTwice;
  end;

procedure Take(const S: string);

implementation

procedure Take(const S: string);
begin
end;

procedure TFoo.RunOnce;
begin
  Take(FV); { m-once }
end;

procedure TFoo.RunTwice;
begin
  Take(FV + FV); { m-twice }
end;

end.
"@
$xv = IndexDir 'vu' @{ 'FfUse.pas' = $vusrc }
$lO = (Pos $vusrc 'm-once' 'FV')[0]; $lT = (Pos $vusrc 'm-twice' 'FV')[0]
$askOut = Join-Path $WorkDir 'vu-ask'
$env:DRAGLINT_ASK_REPORT = Join-Path $WorkDir 'no-such-Ask-Report.ps1'
& { $ErrorActionPreference = 'Continue'; & $Exe ask value-use --target FfUse.TFoo.FV --db $xv --plain --out-root $askOut 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'VU value-use exits 0' ($LASTEXITCODE -eq 0)
$meta = @(Get-ChildItem $askOut -Recurse -Filter 'meta.json' -ErrorAction SilentlyContinue)
$em = if ($meta.Count) { (Get-Content -Raw $meta[0].FullName | ConvertFrom-Json | ForEach-Object { $_ }).emitter } else { $null }
$dot = if ($meta.Count) { Get-Content -Raw (Join-Path $meta[0].DirectoryName 'graph.dot') } else { '' }
Check 'VU two hops, one per routine (Rows=2, Step1=2)' (($null -ne $em) -and ($em.Rows -eq 2) -and ($em.Step1 -eq 2)) "Rows=$($em.Rows) Step1=$($em.Step1)"
$once = [regex]::Match($dot, "TITLE=""Take\(S\) -- FfUse\.pas:$lO -- [^""]*""").Value
$twice = [regex]::Match($dot, "TITLE=""Take\(S\) -- FfUse\.pas:$lT -- [^""]*""").Value
Check "VU a single read (line $lO) is ONE row: no duplicate from the two HopSql arms" (($once -ne '') -and ($once -notmatch '\d+ rows')) $once
Check "VU positive control: two reads (line $lT) say 2 rows" ($twice -match ', 2 rows') $twice

Write-Host ''
Write-Host ("v163 FOLD-FLOW: {0} pass, {1} fail" -f $script:Pass, $script:Fail)
if ($script:Fail -gt 0) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
}
