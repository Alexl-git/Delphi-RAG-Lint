<#
  run_unused_unit_in_uses.ps1 -- the rule must actually FIRE, must use the unit's
  EXPORT surface, and must not report registration units.

  Why this exists
  ---------------
  unused-unit-in-uses reported ZERO on every project it had ever run on. Three
  layers, diagnosed across two sessions:

    1. its "is this unit indexed?" gate queried a single PROJECT store. A
       project store cannot see System.IniFiles, so the gate answered False for
       every RTL/VCL import and the rule skipped it. The gate is load-bearing --
       removing it outright yields 208 findings on DataCopy, nearly all wrong --
       so the fix is to give it the LIBRARY store, not to delete it.
    2. it matched ANY symbol name, including implementation-section locals, so a
       loop counter named I inside a unit made every file that uses a variable I
       "reference" that unit. Only what a unit EXPORTS can keep an import alive.
    3. the generics gap, closed in session 40.

  This guard pins 1 and 2 with a two-database fixture, because a single-store
  test cannot distinguish "found it in the project" from "found it at all".

  What is checked
  ---------------
    * a genuinely dead import IS reported                    (the rule fires)
    * an import whose EXPORT is called is NOT reported       (no false positive)
    * an import referenced only by a name that the unit declares in its
      IMPLEMENTATION is STILL reported                       (layer 2)
    * a registration unit (dxSkin*) is NOT reported          (the FP family)

  The third is the one that separates this fix from the old behaviour: under the
  old stem match that file counted as a user of the unit and stayed silent.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_unused_unit_in_uses_$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
try {

$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$n, [bool]$ok, [string]$d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
function Write-Ascii([string]$Path, [string]$Body) {
  $norm = $Body -replace "`r`n", "`n" -replace "`n", "`r`n"
  [System.IO.File]::WriteAllText($Path, $norm, [System.Text.Encoding]::ASCII)
}

Write-Host '== unused-unit-in-uses ==' -ForegroundColor Cyan
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir -ErrorAction SilentlyContinue }
$lib = Join-Path $WorkDir 'lib'
$prj = Join-Path $WorkDir 'prj'
New-Item -ItemType Directory -Force -Path $lib | Out-Null
New-Item -ItemType Directory -Force -Path $prj | Out-Null

# --- the "library": exports ONE routine; declares Helper only in the impl -----
Write-Ascii (Join-Path $lib 'Far.Lib.pas') @'
unit Far.Lib;

interface

type
  { A GENERIC export. It is STORED under its declared name, TBox<T>, while a use
    site says TBox<Integer> -- so a literal match fires on neither side and the
    unit reads as unused. Measured on drag-lint's own source: 15 of 91 findings
    were System.Generics.Defaults in files that demonstrably call
    TComparer<T>.Construct. }
  TBox<T> = record
    Value: T;
  end;

procedure ExportedThing;

implementation

procedure HiddenHelper;
begin
end;

procedure ExportedThing;
begin
  HiddenHelper;
end;

end.
'@

# A registration unit: exports nothing anyone references, by design.
Write-Ascii (Join-Path $lib 'dxSkinFake.pas') @'
unit dxSkinFake;

interface

implementation

end.
'@

# --- the project ------------------------------------------------------------
# Uses the export -> must NOT be reported.
Write-Ascii (Join-Path $prj 'uGood.pas') @'
unit uGood;

interface

uses
  Far.Lib;

procedure Run;

implementation

procedure Run;
begin
  ExportedThing;
end;

end.
'@

# References only HiddenHelper, which the unit declares in its IMPLEMENTATION.
# Under the old any-symbol match this counted as usage and stayed silent.
Write-Ascii (Join-Path $prj 'uImplOnly.pas') @'
unit uImplOnly;

interface

uses
  Far.Lib;

procedure Go;

implementation

procedure HiddenHelper;
begin
end;

procedure Go;
begin
  HiddenHelper;
end;

end.
'@

# A registration import -> must NOT be reported.
Write-Ascii (Join-Path $prj 'uSkinUser.pas') @'
unit uSkinUser;

interface

uses
  dxSkinFake;

implementation

end.
'@

# Uses ONLY the generic export -> must NOT be reported.
Write-Ascii (Join-Path $prj 'uGeneric.pas') @'
unit uGeneric;

interface

uses
  Far.Lib;

procedure UseBox;

implementation

procedure UseBox;
var
  B: TBox<Integer>;
begin
  B.Value := 1;
end;

end.
'@

# --- side-effect units (finalization section, class constructor/destructor) ----
# Linked for their side effect exactly like an initialization unit; a host
# that references nothing from them must NOT be told the import is dead.
Write-Ascii (Join-Path $lib 'uFinalOnly.pas') @'
unit uFinalOnly;

interface

procedure FinalOnlyProc;

implementation

procedure FinalOnlyProc;
begin
end;

finalization
  FinalOnlyProc;

end.
'@
Write-Ascii (Join-Path $lib 'uClassCtor.pas') @'
unit uClassCtor;

interface

type
  TReg = class
    class constructor Create;
  end;

implementation

class constructor TReg.Create;
begin
end;

end.
'@
# NEGATIVE CONTROL: the words appear only in a comment and a string -> still dead.
Write-Ascii (Join-Path $lib 'uCommentedCtor.pas') @'
unit uCommentedCtor;

interface

procedure CommentedProc;

implementation

{ class constructor }
procedure CommentedProc;
begin
  // class destructor
  WriteLn('class destructor');
end;

end.
'@
# KIND-FOLLOWUP (1.41): the class ctor/dtor answer comes from the INDEX (kind constructor /
# destructor + is_class_method, extractor 1.29.0), not from re-reading the source. This unit's
# .pas is deleted after indexing: a source scan answers False and calls the import dead.
Write-Ascii (Join-Path $lib 'uClassDtorGone.pas') @'
unit uClassDtorGone;

interface

type
  TGone = class
    class destructor Destroy;
  end;

implementation

class destructor TGone.Destroy;
begin
end;

end.
'@
Write-Ascii (Join-Path $prj 'uHost.pas') @'
unit uHost;

interface

uses
  uFinalOnly, uClassCtor, uCommentedCtor, uClassDtorGone;

implementation

end.
'@

$libDb = Join-Path $WorkDir 'lib.sqlite'
$prjDb = Join-Path $WorkDir 'prj.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $lib --db $libDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
& { $ErrorActionPreference = 'Continue'; & $Exe index $prj --db $prjDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
[System.IO.File]::Delete((Join-Path $lib 'uClassDtorGone.pas'))   # KIND-FOLLOWUP: the index alone must answer

$rep = Join-Path $WorkDir 'rep.txt'
& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $prjDb --db $libDb --output $rep 2>&1 | ForEach-Object { "$_" } } | Out-Null
$out = if (Test-Path $rep) { Get-Content $rep -Raw } else { '' }
$uuiu = ($out -split "`n") | Where-Object { $_ -match 'unused-unit-in-uses' }

Check 'the rule produced any finding at all (it reported ZERO for months)' `
  ($uuiu.Count -gt 0) "count=$($uuiu.Count)"
Check 'a unit referenced only via an IMPLEMENTATION-section name IS reported' `
  (($uuiu -join "`n") -match 'uImplOnly[\s\S]{0,200}?Far\.Lib') "the export surface is what counts"
Check 'a unit whose EXPORT is called is NOT reported' `
  (-not (($uuiu -join "`n") -match 'uGood')) 'false positive on a live import'
Check 'a unit used ONLY through a GENERIC export is NOT reported' `
  (-not (($uuiu -join "`n") -match 'uGeneric')) 'TBox<T> declared vs TBox<Integer> used -- both sides need stripping'
Check 'a registration unit (dxSkin*) is NOT reported' `
  (-not (($uuiu -join "`n") -match 'dxSkinFake')) 'registration units export nothing by design'

Check 'a unit with only a FINALIZATION section is NOT reported' `
  (-not (($uuiu -join "`n") -match 'uFinalOnly')) 'linked for its side effect, like initialization'
Check 'a unit with a CLASS CONSTRUCTOR is NOT reported' `
  (-not (($uuiu -join "`n") -match 'uClassCtor')) 'class constructor runs at unit start-up'
Check 'NEGATIVE CONTROL: class ctor/dtor words only in a comment/string IS still reported' `
  (($uuiu -join "`n") -match 'uCommentedCtor') 'only a real class ctor/dtor declaration counts, never the words in a comment or string'
Check 'a unit whose CLASS DESTRUCTOR is known only to the index (source gone) is NOT reported' `
  (-not (($uuiu -join "`n") -match 'uClassDtorGone')) 'KIND-FOLLOWUP: kind + is_class_method, not a source scan'

Write-Host ''
if ($script:Failed) { Write-Host 'UNUSED-UNIT-IN-USES GUARD: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'UNUSED-UNIT-IN-USES GUARD: PASS' -ForegroundColor Green
exit 0
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @("$env:TEMP\draglint_unused_unit_in_uses_$PID")) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
