<#
  run_v161_fp_scope.ps1 -- v161 FP-SCOPE (plan row 13): five false-positive scopes from the 1.60 ORM3
  FP-NOISE true-rate table (requests 2-8). Each row has a NEGATIVE fixture (the false positive goes
  silent) and a POSITIVE control (the true case still fires), so no check can pass with the rule off.

    a  param-name-prefix       a digit right after an accepted prefix (A32Bit, p1Value) is no violation
    b  unused-unit-in-uses     a DevExpress cx*/dx* unit in a unit whose sibling .dfm instantiates a
                               Tcx*/Tdx* component is IDE-required (the IDE re-adds it) -- not reported
    c  unused-global           an interface symbol of a Type Library import unit (Foo_TLB.pas) is not reported
    d  large-magic-number      layout arguments (SetBounds / Rect / Point ...) and indexed table cells
                               (Tab[3, 4] := 37814080) are not reported
    e  magic-literal           hex / float / zero-padded 0 and 1 are not reported; neither is a field default
                               assigned in a method named Initialize

  Usage: pwsh -File tests\autotest\run_v161_fp_scope.ps1 [-Exe <drag-lint.exe>] [-Rows a,b,c,d,e]
  Exit code: 0 on full pass, 1 on any failure.
#>
# dl:serial: re-stages <exe-dir>\rules (the catalogue every other runner reads) before it lints
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string[]]$Rows  = @('a', 'b', 'c', 'd', 'e'),
  [string]$WorkDir = (Join-Path ([IO.Path]::GetTempPath()) ("draglint-v161-fpscope-" + [Guid]::NewGuid().ToString('N')))
)
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  $c = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $Detail) -ForegroundColor $c
  if (-not $Ok) { $script:Failed = $true }
}
function Write-Ascii([string]$Path, [string]$Body) {
  [IO.File]::WriteAllText($Path, ($Body -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
}
# lint --json is a bare ARRAY; the position field is start_line.
function Get-Findings([string[]]$LintArgs) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @LintArgs 2>$null } | Out-String
  try { @($raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch { @() }
}
function Lines($Found, [string]$Rule) { @($Found | Where-Object { $_.rule -eq $Rule } | ForEach-Object { [int]$_.start_line }) }

if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: engine not found at $Exe" -ForegroundColor Red; exit 1 }
$Exe = (Resolve-Path $Exe).Path
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null

# The external rules load from <exe-dir>\rules: stage the repo copy first (as tests\lint\run_lint_tests.ps1 does).
$rulesDst = Join-Path (Split-Path $Exe -Parent) 'rules'
New-Item -ItemType Directory -Force -Path $rulesDst | Out-Null
$rulesSrc = (Resolve-Path (Join-Path $PSScriptRoot '..\..\rules')).Path
Copy-Item (Join-Path $rulesSrc '*.scm') $rulesDst -Force
Copy-Item (Join-Path $rulesSrc '*.json') $rulesDst -Force

# ---------------------------------------------------------------- a
if ($Rows -contains 'a') {
  Write-Host '== a  param-name-prefix: a digit after the prefix ==' -ForegroundColor Cyan
  $f = Join-Path $WorkDir 'uPnp.pas'
  Write-Ascii $f @'
unit uPnp;

interface

procedure Bits(A32Bit: Integer);
procedure Pair(p1Value: Integer; A2: Integer);
procedure Bad(Count: Integer);
procedure WrongCase(P1: Integer);
procedure NoPrefix(Z1: Integer);

implementation

procedure Bits(A32Bit: Integer);
begin
end;

procedure Pair(p1Value: Integer; A2: Integer);
begin
end;

procedure Bad(Count: Integer);
begin
end;

procedure WrongCase(P1: Integer);
begin
end;

procedure NoPrefix(Z1: Integer);
begin
end;

end.
'@
  $n = Lines (Get-Findings @('lint', $f, '--json', '--rule', 'param-name-prefix')) 'param-name-prefix'
  Check 'a1 A32Bit (digit after prefix A) is silent' (-not ($n -contains 5) -and (-not ($n -contains 13))) "lines=$($n -join ',')"
  Check 'a2 p1Value and A2 are silent' ((-not ($n -contains 6)) -and (-not ($n -contains 17))) "lines=$($n -join ',')"
  Check 'a3 control: Count (no prefix) still fires' ($n -contains 7) "lines=$($n -join ',')"
  Check 'a4 control: P1 (capital P is not the prefix p) still fires' ($n -contains 8) "lines=$($n -join ',')"
  Check 'a5 control: Z1 still fires' ($n -contains 9) "lines=$($n -join ',')"
}

# ---------------------------------------------------------------- d
if ($Rows -contains 'd') {
  Write-Host '== d  large-magic-number: layout arguments and table cells ==' -ForegroundColor Cyan
  $f = Join-Path $WorkDir 'uLmn.pas'
  Write-Ascii $f @'
unit uLmn;

interface

implementation

uses Classes, Types;

var
  GTab: array[0..9, 0..9] of Integer;

procedure Layout(L: TComponent; AY: Integer);
var
  R: TRect;
  X: Integer;
begin
  L.SetBounds(8, AY + 3, 210, 17);
  R := Rect(10, 20, 310, 417);
  GTab[3, 4] := 37814080;
  GTab[5, 6] := 33619872;
  X := 86400;
  L.SetBounds(8, Compute(5000), 210, 17);
end;

end.
'@
  $n = Lines (Get-Findings @('lint', $f, '--json', '--rule', 'large-magic-number')) 'large-magic-number'
  Check 'd1 SetBounds(8, AY + 3, 210, 17): 210 silent' (-not ($n -contains 17)) "lines=$($n -join ',')"
  Check 'd2 Rect(10, 20, 310, 417): 310 / 417 silent' (-not ($n -contains 18)) "lines=$($n -join ',')"
  Check 'd3 table cells GTab[3, 4] := 37814080 silent' ((-not ($n -contains 19)) -and (-not ($n -contains 20))) "lines=$($n -join ',')"
  Check 'd4 control: X := 86400 still fires' ($n -contains 21) "lines=$($n -join ',')"
  Check 'd5 control: Compute(5000) nested in SetBounds still fires' ($n -contains 22) "lines=$($n -join ',')"
}

# ---------------------------------------------------------------- e
if ($Rows -contains 'e') {
  Write-Host '== e  magic-literal: 0 / 1 in hex and float forms, Initialize defaults ==' -ForegroundColor Cyan
  $f = Join-Path $WorkDir 'uMl.pas'
  Write-Ascii $f @'
unit uMl;

interface

type
  TRec = class
  private
    fDATASOURCE: Integer;
    fCRATE: Double;
    fSTATIONTYPE: Integer;
    FTotal: Integer;
  public
    procedure Initialize;
    procedure Other;
  end;

implementation

procedure Forms(var X: Double; var Y: Integer);
begin
  X := 0.0;
  X := 1.0;
  Y := $0;
  Y := $01;
  Y := 00;
  X := 1.5;
  Y := $FF;
end;

procedure TRec.Initialize;
var
  Tmp: Integer;
begin
  fDATASOURCE := 200;
  fCRATE := 1.5;
  fSTATIONTYPE := $10;
  FTotal := 200 + 3;
  Tmp := 300;
end;

procedure TRec.Other;
begin
  fDATASOURCE := 200;
end;

end.
'@
  $n = Lines (Get-Findings @('lint', $f, '--json', '--rule', 'magic-literal', '--enable', 'magic-literal')) 'magic-literal'
  Check 'e1 0.0 / 1.0 silent' ((-not ($n -contains 21)) -and (-not ($n -contains 22))) "lines=$($n -join ',')"
  Check 'e2 $0 / $01 / 00 silent' ((-not ($n -contains 23)) -and (-not ($n -contains 24)) -and (-not ($n -contains 25))) "lines=$($n -join ',')"
  Check 'e3 control: 1.5 and $FF still fire' (($n -contains 26) -and ($n -contains 27)) "lines=$($n -join ',')"
  Check 'e4 Initialize field defaults (200, 1.5, $10) silent' ((-not ($n -contains 34)) -and (-not ($n -contains 35)) -and (-not ($n -contains 36))) "lines=$($n -join ',')"
  Check 'e5 control: part of an rhs (200 + 3) and a local (300) in Initialize still fire' (($n -contains 37) -and ($n -contains 38)) "lines=$($n -join ',')"
  Check 'e6 control: the same default outside Initialize still fires' ($n -contains 43) "lines=$($n -join ',')"
}

# ---------------------------------------------------------------- b
if ($Rows -contains 'b') {
  Write-Host '== b  unused-unit-in-uses: IDE-required DevExpress units of a DFM unit ==' -ForegroundColor Cyan
  $d = Join-Path $WorkDir 'b'
  New-Item -ItemType Directory -Force -Path $d | Out-Null
  Write-Ascii (Join-Path $d 'cxGraphics.pas') @'
unit cxGraphics;
interface
type TcxBitmapStub = class end;
implementation
end.
'@
  Write-Ascii (Join-Path $d 'cxGrid.pas') @'
unit cxGrid;
interface
type TcxGrid = class end;
implementation
end.
'@
  Write-Ascii (Join-Path $d 'UtilsX.pas') @'
unit UtilsX;
interface
type TUtilStub = class end;
implementation
end.
'@
  # DFM unit with a Tcx component: cxGraphics is IDE-required; UtilsX is a plain unused import.
  Write-Ascii (Join-Path $d 'uForm.pas') @'
unit uForm;
interface
uses cxGrid, cxGraphics, UtilsX;
type TForm1 = class
  cxGrid1: TcxGrid;
end;
implementation
end.
'@
  Write-Ascii (Join-Path $d 'uForm.dfm') @'
object Form1: TForm1
  object cxGrid1: TcxGrid
  end
end
'@
  # DFM unit WITHOUT any Tcx/Tdx component: cxGraphics stays an unused import.
  Write-Ascii (Join-Path $d 'uPlainForm.pas') @'
unit uPlainForm;
interface
uses cxGraphics;
type TForm2 = class
  Panel1: TObject;
end;
implementation
end.
'@
  Write-Ascii (Join-Path $d 'uPlainForm.dfm') @'
object Form2: TForm2
  object Panel1: TObject
  end
end
'@
  # No DFM at all: cxGraphics stays an unused import.
  Write-Ascii (Join-Path $d 'uNoDfm.pas') @'
unit uNoDfm;
interface
uses cxGraphics;
implementation
end.
'@
  $db = Join-Path $WorkDir 'b.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $fb = Get-Findings @('lint-all', '--db', $db, '--rule', 'unused-unit-in-uses', '--json')
  $u = @($fb | Where-Object { $_.rule -eq 'unused-unit-in-uses' })
  function Hit([string]$File, [string]$Unit) { @($u | Where-Object { $_.file_path -like "*\$File" -and $_.message -match [regex]::Escape($Unit) }).Count -gt 0 }
  Check 'b1 cxGraphics in uForm (sibling dfm instantiates TcxGrid) is silent' (-not (Hit 'uForm.pas' 'cxGraphics')) "findings=$($u.Count)"
  Check 'b2 control: UtilsX in uForm still fires' (Hit 'uForm.pas' 'UtilsX') "findings=$($u.Count)"
  Check 'b3 control: cxGraphics in a DFM unit with no Tcx/Tdx component still fires' (Hit 'uPlainForm.pas' 'cxGraphics') "findings=$($u.Count)"
  Check 'b4 control: cxGraphics in a unit with no DFM still fires' (Hit 'uNoDfm.pas' 'cxGraphics') "findings=$($u.Count)"
}

# ---------------------------------------------------------------- c
if ($Rows -contains 'c') {
  Write-Host '== c  unused-global: Type Library import units ==' -ForegroundColor Cyan
  $d = Join-Path $WorkDir 'c'
  New-Item -ItemType Directory -Force -Path $d | Out-Null
  Write-Ascii (Join-Path $d 'Foo_TLB.pas') @'
unit Foo_TLB;

// ************************************************************************ //
// WARNING
// -------
// The types declared in this file were generated from data read from a
// Type Library. If this type library is explicitly or indirectly (via
// another type library referring to this type library) re-imported, or the
// 'Refresh' command of the Type Library Editor activated while editing the
// Type Library, the contents of this file will be regenerated and all
// manual modifications will be lost.
// ************************************************************************ //

interface

const
  FooMajorVersion = 1;
  FooMinorVersion = 0;

implementation

end.
'@
  Write-Ascii (Join-Path $d 'Plain.pas') @'
unit Plain;

interface

const
  PlainMajorVersion = 1;
  PlainMinorVersion = 0;

implementation

end.
'@
  $db = Join-Path $WorkDir 'c.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $fc = Get-Findings @('lint-all', '--db', $db, '--rule', 'unused-global', '--json')
  $g = @($fc | Where-Object { $_.rule -eq 'unused-global' })
  $tlb   = @($g | Where-Object { $_.file_path -like '*\Foo_TLB.pas' }).Count
  $plain = @($g | Where-Object { $_.file_path -like '*\Plain.pas' }).Count
  Check 'c1 interface consts of Foo_TLB.pas (Type Library import) are silent' ($tlb -eq 0) "tlb=$tlb"
  Check 'c2 control: interface consts of an ordinary unit still fire (2)' ($plain -eq 2) "plain=$plain total=$($g.Count)"
}

if ($script:Failed) { Write-Host "FAIL (work dir kept: $WorkDir)" -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
} finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
