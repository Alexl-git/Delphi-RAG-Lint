<#
  run_overload_exact_var_type.ps1 -- a same-arity overload set is decided by the
  EXACT declared type of a plain-identifier argument, also when that type is a
  built-in family type (string, Integer, Int64, Double, Boolean, Byte).
  Lane G79 (1.61, plan row E5, done-rule Q161-2 A).

  THE GAP (PROBE2-EXT, 1.60 DB copies)
  --------------------------------------------------------------------------------
  ORM3's TABZMemoryStream (COMMON\MStreams.pas) declares ~18 one-argument
  overloads of WriteB / Read (string, TStringList, TBytes, Boolean, Byte, Word,
  SmallInt, Integer, Cardinal, Int64, Single, Double, TDateTime, ...; most with a
  defaulted ALittleEndian). Every generated object's Writer / Reader calls
  `AStream.WriteB(fAREA)` / `AStream.read(fID)` with a FIELD of a family type.
  3,853 CLIENT and 3,856 SERVER call refs stayed symbol_id NULL with an
  'ambiguous' edge: VariableArgShape typed the argument (asStrVar / asIntVar) but
  kept its type key only for a type OUTSIDE the families, so
  NarrowByExactArgTypes had nothing to compare and the shape table alone cannot
  separate Integer from Int64 or string from TStringList (afMaybe).

  THE RULE: when exactly one candidate's parameter type equals the argument's
  declared type at every position where the candidates differ, that candidate
  wins -- Delphi's overload resolution always prefers an exact match. No exact
  match (an alias, ShortString vs string, an expression) leaves the site
  'ambiguous' exactly as before; the negative controls below pin that.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-overload-exact-var-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [System.IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null

function Write-Ascii([string]$Path, [string]$Body) {
  $norm = $Body -replace "`r`n", "`n" -replace "`n", "`r`n"
  [System.IO.File]::WriteAllText($Path, $norm, [System.Text.Encoding]::ASCII)
}

# The MStreams shape: an interface AND a class both declaring the overload set,
# the class methods marked overload, callers typed as the CLASS.
Write-Ascii (Join-Path $WorkDir 'xstreams.pas') @'
unit xstreams;

interface

uses
  System.Classes;

type
  IXStream = interface
    ['{7B1C2D3E-1111-4222-8333-444455556677}']
    function WriteB(const S: string): Boolean; overload;
    function WriteB(const S: TStringList): Boolean; overload;
    function WriteB(const ABool: Boolean): Boolean; overload;
    function WriteB(const A8Bit: Byte): Boolean; overload;
    function WriteB(const A32Bit: Integer; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const A64Bit: Int64; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const ADouble: Double; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const ADT: TDateTime; const ALittleEndian: Boolean = True): Boolean; overload;
    function Read(var S: string): Boolean; overload;
    function Read(var A32Bit: Integer; const ALittleEndian: Boolean = True): Boolean; overload;
    function Read(var A64Bit: Int64; const ALittleEndian: Boolean = True): Boolean; overload;
  end;

  TXStream = class(TMemoryStream, IXStream)
  public
    function WriteB(const S: string): Boolean; overload;
    function WriteB(const S: TStringList): Boolean; overload;
    function WriteB(const ABool: Boolean): Boolean; overload;
    function WriteB(const A8Bit: Byte): Boolean; overload;
    function WriteB(const A32Bit: Integer; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const A64Bit: Int64; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const ADouble: Double; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const ADT: TDateTime; const ALittleEndian: Boolean = True): Boolean; overload;
    function Read(var S: string): Boolean; overload;
    function Read(var A32Bit: Integer; const ALittleEndian: Boolean = True): Boolean; overload;
    function Read(var A64Bit: Int64; const ALittleEndian: Boolean = True): Boolean; overload;
  end;

implementation

function TXStream.WriteB(const S: string): Boolean; begin Result := True; end;
function TXStream.WriteB(const S: TStringList): Boolean; begin Result := True; end;
function TXStream.WriteB(const ABool: Boolean): Boolean; begin Result := True; end;
function TXStream.WriteB(const A8Bit: Byte): Boolean; begin Result := True; end;
function TXStream.WriteB(const A32Bit: Integer; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.WriteB(const A64Bit: Int64; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.WriteB(const ADouble: Double; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.WriteB(const ADT: TDateTime; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.Read(var S: string): Boolean; begin Result := True; end;
function TXStream.Read(var A32Bit: Integer; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.Read(var A64Bit: Int64; const ALittleEndian: Boolean): Boolean; begin Result := True; end;

end.
'@

# One routine per call site, so each assertion names its site by the enclosing
# routine. Fields (the ORM3 shape), a local and a parameter are the positives;
# ShortString (no exact overload), an alias (TMyInt) and an expression are the
# negative controls that must stay ambiguous.
Write-Ascii (Join-Path $WorkDir 'xobj.pas') @'
unit xobj;

interface

uses
  System.Classes, xstreams;

type
  TMyInt = type Integer;

  TXObj = class
  private
    fAREA  : string;
    fID    : Int64;
    fCount : Integer;
    fOn    : Boolean;
    fTiny  : Byte;
    fRate  : Double;
    fWhen  : TDateTime;
    fShort : ShortString;
    fMine  : TMyInt;
  public
    function WStr(AStream: TXStream): Boolean;
    function WI64(AStream: TXStream): Boolean;
    function WInt(AStream: TXStream): Boolean;
    function WBool(AStream: TXStream): Boolean;
    function WByte(AStream: TXStream): Boolean;
    function WDbl(AStream: TXStream): Boolean;
    function WDate(AStream: TXStream): Boolean;
    function WLocal(AStream: TXStream): Boolean;
    function WParam(AStream: TXStream; const ANum: Integer): Boolean;
    function RStr(AStream: TXStream): Boolean;
    function RI64(AStream: TXStream): Boolean;
    function NegShort(AStream: TXStream): Boolean;
    function NegAlias(AStream: TXStream): Boolean;
    function NegExpr(AStream: TXStream): Boolean;
  end;

implementation

function TXObj.WStr(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fAREA);
end;

function TXObj.WI64(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fID);
end;

function TXObj.WInt(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fCount);
end;

function TXObj.WBool(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fOn);
end;

function TXObj.WByte(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fTiny);
end;

function TXObj.WDbl(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fRate);
end;

function TXObj.WDate(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fWhen);
end;

function TXObj.WLocal(AStream: TXStream): Boolean;
var
  LName: string;
begin
  LName := 'x';
  Result := AStream.WriteB(LName);
end;

function TXObj.WParam(AStream: TXStream; const ANum: Integer): Boolean;
begin
  Result := AStream.WriteB(ANum);
end;

function TXObj.RStr(AStream: TXStream): Boolean;
begin
  Result := AStream.read(fAREA);
end;

function TXObj.RI64(AStream: TXStream): Boolean;
begin
  Result := AStream.read(fID);
end;

function TXObj.NegShort(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fShort);
end;

function TXObj.NegAlias(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fMine);
end;

function TXObj.NegExpr(AStream: TXStream): Boolean;
begin
  Result := AStream.WriteB(fCount + 1);
end;

end.
'@

$db = Join-Path $WorkDir 'xovl.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $WorkDir --db $db --quiet 2>&1 | ForEach-Object { "$_" } } | Out-Null
if (-not (Test-Path $db)) { Write-Host "FATAL: index produced no DB" -ForegroundColor Red; exit 2 }

# sql --json rows are POSITIONAL arrays: 0 enclosing routine, 1 callee name,
# 2 edge confidence, 3 target signature, 4 ref symbol_id is NULL (1/0).
$q = @"
SELECT enc.name, r.name_text, coalesce(ce.confidence, ''), coalesce(tgt.signature, ''), (r.symbol_id IS NULL)
FROM refs r
JOIN symbols enc ON enc.id = r.enclosing_symbol_id
LEFT JOIN call_edges ce ON ce.ref_id = r.id
LEFT JOIN symbols tgt ON tgt.id = ce.target_symbol_id
WHERE r.kind = 'call' AND r.name_text IN ('WriteB', 'read')
"@
$raw  = & { $ErrorActionPreference = 'Continue'; & $Exe sql --db $db --query $q --json 2>$null } | Out-String
$rows = @(($raw | ConvertFrom-Json | ForEach-Object { $_ }).rows)
Check 'fixture produced call rows' ($rows.Count -ge 14) "rows=$($rows.Count)"

function Site($from) { @($rows | Where-Object { $_[0] -eq $from }) | Select-Object -First 1 }
function CertainTo($from, $pattern) {
  $r = Site $from
  $ok = ($null -ne $r) -and ($r[2] -eq 'certain') -and ($r[3] -match $pattern) -and ([int]$r[4] -eq 0)
  Check "$from binds $pattern, certain, ref bound" $ok "conf=$($r[2]) sig=$($r[3]) nullsym=$($r[4])"
}
function StaysAmbiguous($from, $why) {
  $r = Site $from
  $ok = ($null -ne $r) -and ($r[2] -eq 'ambiguous') -and ([int]$r[4] -eq 1)
  Check "$from stays ambiguous ($why)" $ok "conf=$($r[2]) sig=$($r[3]) nullsym=$($r[4])"
}

CertainTo 'WStr'   'S: string'
CertainTo 'WI64'   'Int64'
CertainTo 'WInt'   'Integer'
CertainTo 'WBool'  'ABool: Boolean'
CertainTo 'WByte'  'Byte'
CertainTo 'WDbl'   'Double'
CertainTo 'WDate'  'TDateTime'
CertainTo 'WLocal' 'S: string'
CertainTo 'WParam' 'Integer'
CertainTo 'RStr'   'var S: string'
CertainTo 'RI64'   'Int64'
StaysAmbiguous 'NegShort' 'ShortString has no exact overload'
StaysAmbiguous 'NegAlias' 'a distinct type alias has no exact overload'
StaysAmbiguous 'NegExpr'  'an expression argument has no declared type'

if ($script:Failed) { Write-Host 'run_overload_exact_var_type: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_overload_exact_var_type: PASS' -ForegroundColor Green
exit 0
} finally {
  if (Test-Path $WorkDir) { try { [System.IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
