# run_v165_EXT165_STORE.ps1 -- 1.65 EXT165-STORE (lane EXT165-STORE): storage / emit facts.
#   X10  argout 'field' rows follow the extractor's own 'field' rows, whatever the field's visibility.
#        DataFlowFacts writes `F := P` as dst_kind 'field' for EVERY field of the routine's class
#        (unlabelled leading section, private, public, published); the HB3 argout pass
#        (PersistGlobalArgWrites) writes `Fill(F)` (var parameter) the same way. REV-163b read
#        FieldLineage.LoadFields' visibility filter (published / implicit-public = form component, a
#        ds_field_access ROOT kind) as the extractor's field set; it is not, so the pass must NOT drop
#        those fields. Pinned per visibility: the write row and the argout row both exist.
#        Negative twin: a const parameter writes no argout row.
#   X15  the resolve log line of the argout pass names what it counts: unit-variable AND Self-field
#        reads ("global arg-writes: N of M unit-variable / Self-field read(s) ...").
#
# Usage: pwsh -File tests/autotest/run_v165_EXT165_STORE.ps1 [-Exe <path>]
[CmdletBinding()]
param(
    [string] $Exe = '',
    [string] $WorkDir = "$env:TEMP\drag-lint-v165-ext165store-$PID"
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
# index a fixture dir; returns @(db, log text)
function IndexDir([string]$Name, [hashtable]$Files) {
    $dir = Join-Path $WorkDir $Name
    New-Item -ItemType Directory -Force $dir | Out-Null
    foreach ($k in $Files.Keys) { [IO.File]::WriteAllText((Join-Path $dir $k), ($Files[$k] -replace "`r?`n", "`r`n"), [Text.UTF8Encoding]::new($false)) }
    $db = Join-Path $WorkDir "$Name.sqlite"
    $log = (& { $ErrorActionPreference = 'Continue'; & $Exe index $dir --db $db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
    Check "index $Name exits 0" ($LASTEXITCODE -eq 0)
    return @($db, $log)
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
New-Item -ItemType Directory -Force $WorkDir | Out-Null

# ---- X10: argout field rows for every visibility ----
$x10src = @"
unit VisOut;

interface

type
  TVis = class
    FImp: Integer;
  private
    FPriv: Integer;
  public
    FPubl: Integer;
  published
    FPub: Integer;
    procedure Run(P: Integer);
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

procedure TVis.Run(P: Integer);
begin
  FImp := P;
  FPriv := P;
  FPubl := P;
  FPub := P;
  Fill(FImp);
  Fill(FPriv);
  Fill(FPubl);
  Fill(FPub);
  Peek(FPriv);
end;

end.
"@
$r10 = IndexDir 'x10' @{ 'VisOut.pas' = $x10src }
$x10 = $r10[0]
$w = Sql $x10 "select dst_name from data_flows where dst_kind = 'field' and src_kind = 'param' order by dst_name"
$a = Sql $x10 "select dst_name from data_flows where dst_kind = 'field' and src_kind = 'argout' and dst_index = 0 order by dst_name"
Check 'X10 positive control: Fill(FPriv) (private) -> argout field row' ($a -match '(?m)^FPriv\s*$') $a
foreach ($f in 'FImp', 'FPubl', 'FPub') {
    Check "X10 $f`: the extractor writes its 'field' row (F := P)" ($w -match "(?m)^$f\s*$") $w
    Check "X10 $f`: the argout pass writes its 'field' row too (same field set)" ($a -match "(?m)^$f\s*$") $a
}
$n = Sql $x10 "select count(*) from data_flows where dst_kind = 'field' and src_kind = 'argout'"
Check 'X10 negative twin: Peek(FPriv) (const) adds no row -- exactly 4 argout field rows' ($n -match '^\s*4\s*$') $n

# ---- X15: the argout log line counts field reads too ----
$line = ($r10[1] -split "`n" | Where-Object { $_ -match 'global arg-writes' }) -join ' '
Check 'X15 the log line exists (positive control)' ($line -ne '') $line
Check 'X15 the log line names unit-variable / Self-field reads' ($line -match 'global arg-writes: \d+ of \d+ unit-variable / Self-field read\(s\)') $line

# ---- PP filter (REQUEST EXT165-PP): include placeholders never reach the index ----
# A depth-0 {$I} standing after ',' gets the DLINC placeholder (IncludeUses.MarkUsesListIncludes) and one
# standing as an expression gets '0' fills (MarkBodyExprIncludes); both exist only so the host parses.
$fx = Join-Path $PSScriptRoot '..\fixtures\v165\ext165-store\dlinc'
$dbP = Join-Path $WorkDir 'dlinc.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $fx --db $dbP 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'PP index dlinc exits 0' ($LASTEXITCODE -eq 0)
$s = Sql $dbP "select kind, name from symbols where name like 'DLINC%'"
Check 'PP no DLINC placeholder symbol (enum member after a comma)' ($s -eq '') $s
$en = Sql $dbP "select name from symbols where kind = 'enum_value' order by name"
Check 'PP positive control: the real enum member clA stays' ($en -match '(?m)^clA\s*$') $en
$r = Sql $dbP "select kind, name_text, start_line from refs where name_text like 'DLINC%'"
Check 'PP no DLINC placeholder ref (argument after a comma)' ($r -eq '') $r
$d = Sql $dbP "select dst_kind, src_kind, src_name from data_flows where src_name like 'DLINC%' or dst_name like 'DLINC%'"
Check 'PP no data_flows row naming the placeholder' ($d -eq '') $d
$lit = Sql $dbP "select call_line, arg_index, lit_kind, value from call_literal_args order by call_line, arg_index"
Check 'PP no call_literal_args row for the placeholder' (-not ($lit -match 'DLINC')) $lit
Check 'PP no call_literal_args row for the 0 fill of Foo({$I two.inc}) (line 22)' (-not ($lit -match '(?m)^22\s')) $lit
Check 'PP positive control: Foo(7, ...) keeps its literal 7' ($lit -match '(?m)^21\s+0\s+number\s+7\s*$') $lit
Check 'PP positive control: Bar(0) keeps its real literal 0' ($lit -match '(?m)^25\s+0\s+number\s+0\s*$') $lit

Write-Host ''
Write-Host ("v165 EXT165-STORE: {0} pass, {1} fail" -f $script:Pass, $script:Fail)
if ($script:Fail -gt 0) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
}
