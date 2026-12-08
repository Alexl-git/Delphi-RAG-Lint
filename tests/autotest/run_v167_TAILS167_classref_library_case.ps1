# drag-lint 1.67 TAILS167 R6: a LIBRARY `class of` parameter type is recognised in any spelling.
#
# TDispatchResolver.IsClassRefTypeName asks the project DB case-insensitively, then each library
# store with FindSymbolsByExactName, and caches the answer under the LOWER-CASED name. The exact
# lookup retries NOCASE only when no row at all is spelled exactly, so:
#   * a library row spelled exactly like the parameter's type text but of another kind (here a
#     parameter named tlibbaseclass) makes the lookup answer "not a class-ref";
#   * under --case-sensitive the retry never runs;
# and in both cases the cached False then also hides the correctly spelled TLibBaseClass met later
# (one cache entry for every spelling). classref_args then loses both library rows.
#
# r1..r2 FAIL on the pre-fix engine (RED); c1..c4 are positive controls.
#
# Usage: pwsh -File tests/autotest/run_v167_TAILS167_classref_library_case.ps1 [-Exe <path>]
[CmdletBinding()]
param(
    [string] $Exe = '',
    [string] $WorkDir = "$env:TEMP\drag-lint-tails167-classref-$PID"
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
function Save([string]$Path, [string]$Text) {
    [IO.Directory]::CreateDirectory((Split-Path $Path)) | Out-Null
    [IO.File]::WriteAllText($Path, ($Text -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
}
function Run([string[]]$CliArgs) {
    return (& { $ErrorActionPreference = 'Continue'; & $Exe @CliArgs 2>&1 | ForEach-Object { "$_" } }) -join "`n"
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
[IO.Directory]::CreateDirectory($WorkDir) | Out-Null

$libUnit = @'
unit LibUnit;

interface

type
  TLibBase = class
  public
    constructor Create; virtual;
  end;
  TLibBaseClass = class of TLibBase;
{COLLIDE-DECL}
implementation
{COLLIDE-IMPL}
constructor TLibBase.Create;
begin
end;

end.
'@
Save "$WorkDir\lib\LibUnit.pas" ($libUnit.Replace('{COLLIDE-DECL}', '').Replace('{COLLIDE-IMPL}', ''))
# The colliding library: a routine parameter spelled exactly like the lower-case type text.
Save "$WorkDir\libcoll\LibUnit.pas" ($libUnit.Replace('{COLLIDE-DECL}', "`nprocedure Probe(tlibbaseclass: Integer);`n").Replace('{COLLIDE-IMPL}', "`nprocedure Probe(tlibbaseclass: Integer);`nbegin`nend;`n"))

# The lower-case spelling is declared (so met) FIRST: id order is the resolver's order.
Save "$WorkDir\proj\ProjUnit.pas" @'
unit ProjUnit;

interface

uses
  LibUnit;

type
  TMine = class(TLibBase)
  public
    constructor Create; override;
  end;
  TLocalBase = class
  end;
  TLocalBaseClass = class of TLocalBase;
  TLocalMine = class(TLocalBase)
  end;

procedure MakeLibLower(AClass: tlibbaseclass);
procedure MakeLib(AClass: TLibBaseClass);
procedure MakeLocal(AClass: TLocalBaseClass);
procedure Run;

implementation

constructor TMine.Create;
begin
  inherited Create;
end;

procedure MakeLibLower(AClass: tlibbaseclass);
begin
  AClass.Create;
end;

procedure MakeLib(AClass: TLibBaseClass);
begin
  AClass.Create;
end;

procedure MakeLocal(AClass: TLocalBaseClass);
begin
end;

procedure Run;
begin
  MakeLibLower(TMine);
  MakeLib(TMine);
  MakeLocal(TLocalMine);
end;

end.
'@

foreach ($l in 'lib', 'libcoll') {
    $o = Run @('index', "$WorkDir\$l", '--db', "$WorkDir\$l.sqlite")
    Check "index library fixture $l exits 0" ($LASTEXITCODE -eq 0) $o
}

# One project index per case; returns the classref-args count and the parameter types of the rows.
function ProjectRun([string]$Tag, [string]$Lib, [string[]]$Extra) {
    $db = "$WorkDir\p-$Tag.sqlite"
    $o = Run (@('index', "$WorkDir\proj", '--db', $db, '--library-db', "$WorkDir\$Lib.sqlite") + $Extra)
    $n = -1
    if ($o -match 'classref-args=(\d+)') { $n = [int]$Matches[1] }
    $rows = Run @('sql', '--query', 'SELECT p.signature FROM classref_args ca JOIN symbols p ON p.id = ca.param_symbol_id ORDER BY p.signature', '--db', $db)
    return [pscustomobject]@{ Count = $n; Rows = $rows; Out = $o }
}
function HasRow($R, [string]$Sig) { return ($R.Rows -cmatch ('(?m)^' + [regex]::Escape($Sig) + '\s*$')) }

# --- RED: the lower-case spelling met first must not hide the library class-ref ---
$r = ProjectRun 'coll' 'libcoll' @()
Check 'r1 colliding library row: classref-args=3' ($r.Count -eq 3) ("count=$($r.Count)`n$($r.Rows)")
Check 'r1 colliding library row: rows for tlibbaseclass AND TLibBaseClass' ((HasRow $r 'tlibbaseclass') -and (HasRow $r 'TLibBaseClass')) $r.Rows
Check 'c1 colliding library row: the project class-ref row stays' (HasRow $r 'TLocalBaseClass') $r.Rows
$r = ProjectRun 'cs' 'lib' @('--case-sensitive')
Check 'r2 --case-sensitive: classref-args=3' ($r.Count -eq 3) ("count=$($r.Count)`n$($r.Rows)")
Check 'r2 --case-sensitive: rows for tlibbaseclass AND TLibBaseClass' ((HasRow $r 'tlibbaseclass') -and (HasRow $r 'TLibBaseClass')) $r.Rows
Check 'c2 --case-sensitive: the project class-ref row stays' (HasRow $r 'TLocalBaseClass') $r.Rows

# --- controls: default flags, plain library (passes before and after) ---
$r = ProjectRun 'plain' 'lib' @()
Check 'c3 plain library: classref-args=3' ($r.Count -eq 3) ("count=$($r.Count)`n$($r.Out)")
Check 'c4 plain library: rows for tlibbaseclass, TLibBaseClass, TLocalBaseClass' ((HasRow $r 'tlibbaseclass') -and (HasRow $r 'TLibBaseClass') -and (HasRow $r 'TLocalBaseClass')) $r.Rows

Write-Host ''
Write-Host ("PASS={0} FAIL={1}" -f $script:Pass, $script:Fail)
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  if (Test-Path -LiteralPath $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
