# drag-lint 1.67 TAILS167 R5: typeat/hover must not answer with ANOTHER routine's parameter or local.
#
# Bug: TTypeAtResolver.Resolve -> FindTypeAnywherePreferringUses took ANY symbol of the name in the
# hovering file's own unit, so a parameter of routine First named Item answered `Item.BetaField` inside
# routine Second (whose own Item is a TBeta): the member was looked up on TAlpha, not found, and the
# owner-type floor reported TAlpha. Same for a unit variable shadowed in the lookup by another routine's
# parameter, for a bare token (`Pos` -> First.Pos), for an outer routine's local seen from a nested
# routine, and for a routine's own parameter on its interface declaration line.
#
# Fix: a param / local candidate counts only when it belongs to a routine enclosing the position (the
# innermost routine whose body spans the line, and its enclosing routines; on a declaration line, the
# routine declared there), and those in-scope params / locals are tried first.
#
# Checks r1..r6 FAIL on the pre-fix engine (RED); c1..c5 are positive controls that pass on both.
#
# Usage: pwsh -File tests/autotest/run_v167_TAILS167_typeat_param_scope.ps1 [-Exe <path>]
[CmdletBinding()]
param(
    [string] $Exe = '',
    [string] $WorkDir = "$env:TEMP\drag-lint-tails167-typeat-$PID"
)
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # DRAGLINT_EXE, this tree's dll-win64, else its Debug build
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Pass = 0
$script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
    $status = if ($Ok) {'PASS'} else {'FAIL'}
    $color  = if ($Ok) {'Green'} else {'Red'}
    Write-Host ("  [{0}] {1} {2}" -f $status, $Name, $(if ($Ok) {''} else {$Detail})) -ForegroundColor $color
    if ($Ok) { $script:Pass++ } else { $script:Fail++; $script:Failed = $true }
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$srcDir = Join-Path $WorkDir 'src'
[IO.Directory]::CreateDirectory($srcDir) | Out-Null

# The by-name lookup orders same-named rows by qualified name: HijackFixture.First.Gadget sorts before
# HijackFixture.Gadget (a parameter answers before the unit var), HijackFixture.Shade sorts before
# HijackFixture.Zeta.Shade (the unit var answers before the routine's own parameter). Both orders are covered.
$pas = Join-Path $srcDir 'HijackFixture.pas'
$fixture = @'
unit HijackFixture;

interface

type
  TAlpha = class
  public
    AlphaField: Integer;
  end;

  TBeta = class
  public
    BetaField: Integer;
  end;

var
  Shade: TAlpha;

procedure First(Item: TAlpha; Gadget: TAlpha; Pos: TAlpha); { decl-first }
procedure Second(Item: TBeta); { decl-second }
procedure Third;
procedure Outer;
procedure Zeta(Shade: TBeta);

implementation

var
  Gadget: TBeta;

procedure First(Item: TAlpha; Gadget: TAlpha; Pos: TAlpha);
begin
  Item.AlphaField := 1; { first-item }
  Gadget.AlphaField := Length(Pos.ClassName); { first-gadget }
end;

procedure Second(Item: TBeta);
var
  Probe: TBeta;
begin
  Item.BetaField := 2; { second-item }
  Probe := Item; { second-bare }
end;

procedure Third;
begin
  Gadget.BetaField := 3; { third-gadget }
  if Gadget <> nil then Gadget.BetaField := Pos('a', 'abc'); { third-bare }
end;

procedure Outer;
var
  Item: TBeta;

  procedure Inner;
  begin
    Item.BetaField := 4; { inner-item }
  end;

begin
  Inner;
end;

procedure Zeta(Shade: TBeta);
begin
  Shade.BetaField := 5; { zeta-shade }
end;

end.
'@
[IO.File]::WriteAllText($pas, ($fixture -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
$lines = [IO.File]::ReadAllLines($pas)

$db = Join-Path $WorkDir 'h.sqlite'
$idxOut = & { $ErrorActionPreference = 'Continue'; & $Exe index $srcDir --db $db 2>&1 | ForEach-Object { "$_" } }
Check 'index fixture exits 0' ($LASTEXITCODE -eq 0) (($idxOut | Select-Object -Last 1))

# Hover the token on the line carrying the marker; the column is the token's 2nd character.
function TypeAt([string]$Marker, [string]$Token) {
    $idx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Contains("{ $Marker }")) { $idx = $i; break } }
    if ($idx -lt 0) { return "MARKER-NOT-FOUND $Marker" }
    $col = $lines[$idx].IndexOf($Token) + 2
    $ln = $idx + 1
    return (& { $ErrorActionPreference = 'Continue'; & $Exe typeat "${pas}:${ln}:${col}" --db $db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
}
function IsResolved([string]$Out, [string]$QName) {
    return ($Out -match ('Resolved:\s+' + [regex]::Escape($QName) + '\s*(\r|\n|$)'))
}

# --- RED: another routine's parameter / local must not answer ---
$o = TypeAt 'second-item' 'BetaField'
Check 'r1 Second: Item.BetaField -> TBeta.BetaField (not First.Item: TAlpha)' (IsResolved $o 'HijackFixture.TBeta.BetaField') $o
$o = TypeAt 'third-gadget' 'BetaField'
Check 'r2 Third: Gadget.BetaField -> unit var Gadget: TBeta (not First.Gadget)' (IsResolved $o 'HijackFixture.TBeta.BetaField') $o
$o = TypeAt 'third-bare' 'Pos('
Check 'r3 Third: bare Pos is not First.Pos' (($o -match 'Token:\s+Pos') -and -not ($o -match 'HijackFixture\.First\.Pos')) $o
$o = TypeAt 'inner-item' 'BetaField'
Check 'r4 Inner: Item.BetaField -> Outer local Item: TBeta' (IsResolved $o 'HijackFixture.TBeta.BetaField') $o
$o = TypeAt 'decl-second' 'Item'
Check 'r5 Second declaration line: Item -> Second.Item' (IsResolved $o 'HijackFixture.Second.Item') $o
$o = TypeAt 'zeta-shade' 'BetaField'
Check 'r6 Zeta: own param Shade: TBeta shadows unit var Shade: TAlpha (sorts first by name)' (IsResolved $o 'HijackFixture.TBeta.BetaField') $o

# --- controls: the routine's OWN param / local and the unit var still resolve ---
$o = TypeAt 'first-item' 'AlphaField'
Check 'c1 First: own param Item.AlphaField -> TAlpha.AlphaField' (IsResolved $o 'HijackFixture.TAlpha.AlphaField') $o
$o = TypeAt 'second-bare' 'Item;'
Check 'c2 Second: bare Item -> Second.Item' (IsResolved $o 'HijackFixture.Second.Item') $o
$o = TypeAt 'third-bare' 'Gadget'
Check 'c3 Third: bare Gadget -> unit var HijackFixture.Gadget' (IsResolved $o 'HijackFixture.Gadget') $o
$o = TypeAt 'decl-first' 'Item'
Check 'c4 First declaration line: Item -> First.Item' (IsResolved $o 'HijackFixture.First.Item') $o
$o = TypeAt 'first-gadget' 'AlphaField'
Check 'c5 First: own param Gadget shadows unit var -> TAlpha.AlphaField' (IsResolved $o 'HijackFixture.TAlpha.AlphaField') $o

Write-Host ''
Write-Host ("PASS={0} FAIL={1}" -f $script:Pass, $script:Fail)
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  if (Test-Path -LiteralPath $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
