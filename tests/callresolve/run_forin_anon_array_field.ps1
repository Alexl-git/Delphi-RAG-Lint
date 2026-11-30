<#
  run_forin_anon_array_field.ps1 -- a for-in over a CLASS FIELD declared with an
  anonymous array type (`FItems: array of Integer`) binds its three implied
  members (GetEnumerator / MoveNext / Current) to the for-in intrinsics.
  Lane G79 (1.61, plan row E6 b; PROBE2-EXT repro fx\src\uFx.pas:43).

  THE GAP: ForInIntrinsicTarget took the iterable's declared type from a local /
  parameter of that name, else from TypeReceiver's text. TypeReceiver reaches a
  NAMED type only, so a field whose type is written in place (`array of X`,
  `array[0..2] of X`) left no type text and the three refs stayed unbound.

  THE RULE: a plain-identifier iterable that is not a local is looked up as a
  field of the enclosing class chain (own class, then ancestors); its stored
  signature is the declared type. Negative controls: a field of a class type
  WITH a project GetEnumerator binds the project methods, not the intrinsic; a
  field of a class type WITHOUT one stays unbound with no external target.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-forin-anon-field-$PID"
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

Write-Ascii (Join-Path $WorkDir 'ufaf.pas') @'
unit ufaf;

interface

type
  TEnum = class
    function MoveNext: Boolean;
    function GetCurrent: Integer;
    property Current: Integer read GetCurrent;
  end;

  TEnumBag = class
    function GetEnumerator: TEnum;
  end;

  TPlain = class
    Tag: Integer;
  end;

  TBase = class
  protected
    FItems: array of Integer;
  end;

  TOwner = class(TBase)
  private
    FNames: array[0..2] of string;
    FBag  : TEnumBag;
    FPlain: TPlain;
  public
    procedure RunOwnDyn;
    procedure RunOwnStatic;
    procedure RunInherited;
    procedure RunBag;
    procedure RunPlain;
  end;

implementation

function TEnum.MoveNext: Boolean; begin Result := False; end;
function TEnum.GetCurrent: Integer; begin Result := 0; end;
function TEnumBag.GetEnumerator: TEnum; begin Result := nil; end;

procedure TOwner.RunOwnDyn;
var
  I: Integer;
begin
  for I in FItems do
    if I > 0 then Exit;
end;

procedure TOwner.RunOwnStatic;
var
  S: string;
begin
  for S in FNames do
    if S <> '' then Exit;
end;

procedure TOwner.RunInherited;
var
  I: Integer;
begin
  for I in FItems do
    if I < 0 then Exit;
end;

procedure TOwner.RunBag;
var
  I: Integer;
begin
  for I in FBag do
    if I > 0 then Exit;
end;

procedure TOwner.RunPlain;
var
  I: Integer;
begin
  for I in FPlain do
    if I > 0 then Exit;
end;

end.
'@

$db = Join-Path $WorkDir 'faf.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $WorkDir --db $db --quiet 2>&1 | ForEach-Object { "$_" } } | Out-Null
if (-not (Test-Path $db)) { Write-Host "FATAL: index produced no DB" -ForegroundColor Red; exit 2 }

# sql --json rows are POSITIONAL: 0 enclosing routine, 1 member name, 2 bound
# symbol's qualified name ('' when NULL), 3 external_target, 4 external_kind.
$q = @"
SELECT enc.name, r.name_text, coalesce(s.qualified_name, ''), coalesce(r.external_target, ''), coalesce(r.external_kind, '')
FROM refs r
JOIN symbols enc ON enc.id = r.enclosing_symbol_id
LEFT JOIN symbols s ON s.id = r.symbol_id
WHERE r.kind IN ('call', 'member-access') AND r.name_text IN ('GetEnumerator', 'MoveNext', 'Current')
"@
$raw  = & { $ErrorActionPreference = 'Continue'; & $Exe sql --db $db --query $q --json 2>$null } | Out-String
$rows = @(($raw | ConvertFrom-Json | ForEach-Object { $_ }).rows)
Check 'fixture produced 15 implied for-in refs' ($rows.Count -eq 15) "rows=$($rows.Count)"

function Of($from) { @($rows | Where-Object { $_[0] -eq $from }) }
function Intrinsic($from) {
  $r = Of $from
  $ok = ($r.Count -eq 3) -and (@($r | Where-Object { $_[4] -eq 'intrinsic' -and $_[3] -like 'System.@intrinsic.ForIn.*' }).Count -eq 3)
  Check "$from binds GetEnumerator/MoveNext/Current to the for-in intrinsics" $ok (($r | ForEach-Object { "$($_[1])=$($_[3])" }) -join ' ')
}

Intrinsic 'RunOwnDyn'
Intrinsic 'RunOwnStatic'
Intrinsic 'RunInherited'

$bag = Of 'RunBag'
Check 'RunBag (class with a project GetEnumerator) binds the project methods, no intrinsic' `
  (($bag.Count -eq 3) -and (@($bag | Where-Object { $_[2] -like 'ufaf.T*' -and $_[3] -eq '' }).Count -eq 3)) `
  (($bag | ForEach-Object { "$($_[1])=$($_[2])$($_[3])" }) -join ' ')

$plain = Of 'RunPlain'
Check 'RunPlain (class without GetEnumerator) stays unbound, no external target' `
  (($plain.Count -ge 1) -and (@($plain | Where-Object { $_[2] -ne '' -or $_[3] -ne '' }).Count -eq 0)) `
  (($plain | ForEach-Object { "$($_[1])=$($_[2])$($_[3])" }) -join ' ')

if ($script:Failed) { Write-Host 'run_forin_anon_array_field: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_forin_anon_array_field: PASS' -ForegroundColor Green
exit 0
} finally {
  if (Test-Path $WorkDir) { try { [System.IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
