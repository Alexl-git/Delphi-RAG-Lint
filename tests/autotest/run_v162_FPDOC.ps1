<#
  run_v162_FPDOC.ps1 -- 1.62 FP-DOC lane.
  (1) missing-doc skips Get<X>/Set<X> of an UNDOCUMENTED property X (the property gets its own finding).
      CONTROLS: the property itself still fires; a Get<Y> with no property Y still fires.
  (2) method-pascalcase skips a lowercase-start `<component><Event>(Sender: TObject)` handler
      (fixture tests\lint\method-pascalcase-ide-handler.pas; setPAR1(val: Integer) still fires).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-fpdoc162-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false; $script:Passed = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $n) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$src = Join-Path $WorkDir 'fpdoc162.pas'
$db  = Join-Path $WorkDir 'fpdoc162.sqlite'
$lines = @(
  'unit fpdoc162;', '', 'interface', '', 'type',
  '  /// <summary>Holder.</summary>',
  '  THolder = class',
  '  public',
  '    function GetBare: Integer;',
  '    procedure SetBare(const Value: Integer);',
  '    function GetOrphan: Integer;',
  '    property Bare: Integer read GetBare write SetBare;',
  '  protected',
  '    property Hidden: Integer read GetHidden;',
  '  public',
  '    function GetHidden: Integer;',
  '  end;', '',
  'implementation', '',
  'function THolder.GetBare: Integer;', 'begin', '  Result:= 0;', 'end;', '',
  'procedure THolder.SetBare(const Value: Integer);', 'begin', 'end;', '',
  'function THolder.GetOrphan: Integer;', 'begin', '  Result:= 0;', 'end;', '',
  'function THolder.GetHidden: Integer;', 'begin', '  Result:= 0;', 'end;', '', 'end.')
[IO.File]::WriteAllText($src, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
function RowsOf([string]$o) { $r = @(); try { $r = @(($o | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $r = @() }; return ,$r }
function At($rows, [string]$rule, [int]$line) { @($rows | Where-Object { $_.rule -eq $rule -and $_.start_line -eq $line }) }
Push-Location $WorkDir
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $WorkDir --db $db --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $la = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --json --enable missing-doc --library-db none 2>$null } | Out-String)
  $rows = RowsOf $la
  Check 'SANITY: lint-all JSON parsed' ($rows.Count -ge 1) $la
  Check 'D1: GetBare (accessor of undocumented property) not missing-doc' (@(At $rows 'missing-doc' 9).Count -eq 0) $la
  Check 'D1: SetBare (accessor of undocumented property) not missing-doc' (@(At $rows 'missing-doc' 10).Count -eq 0) $la
  Check 'D1+ CONTROL: the undocumented property Bare itself still missing-doc' (@(At $rows 'missing-doc' 12).Count -ge 1) $la
  Check 'D1+ CONTROL: GetOrphan (no property Orphan) still missing-doc' (@(At $rows 'missing-doc' 11).Count -ge 1) $la
  Check 'D1b: public GetHidden of a PROTECTED undocumented property still missing-doc (property never reported)' (@(At $rows 'missing-doc' 16).Count -ge 1) $la
} finally { Pop-Location }
# D3: a DFM-bound handler in a non-published section is exempt; an unbound one is not (index dfm-prop facts)
$d3 = Join-Path $WorkDir 'dfm'; New-Item -ItemType Directory -Force $d3 | Out-Null
$pas3 = @('unit dfmh;', 'interface', 'type', '  TFrmX = class', '  public',
  '    procedure handleClick(Sender: TObject);', '    procedure notBound(Sender: TObject);', '  end;', '', 'implementation', '',
  'procedure TFrmX.handleClick(Sender: TObject); begin end;', 'procedure TFrmX.notBound(Sender: TObject); begin end;', '', 'end.')
[IO.File]::WriteAllText((Join-Path $d3 'dfmh.pas'), (($pas3 -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
$dfm3 = @('object FrmX: TFrmX', '  Left = 0', '  OnClick = handleClick', 'end')
[IO.File]::WriteAllText((Join-Path $d3 'dfmh.dfm'), (($dfm3 -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
$db3 = Join-Path $WorkDir 'dfmh.sqlite'
Push-Location $d3
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $d3 --db $db3 --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $la3 = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db3 --json --library-db none 2>$null } | Out-String)
  $rows3 = RowsOf $la3
  Check 'D3 SANITY: lint-all JSON parsed' ($rows3.Count -ge 1) $la3
  Check 'D3: DFM-bound handleClick (public section) not method-pascalcase' (@(At $rows3 'method-pascalcase' 6).Count -eq 0) $la3
  Check 'D3 CONTROL: unbound notBound(Sender: TObject) still method-pascalcase' (@(At $rows3 'method-pascalcase' 7).Count -ge 1) $la3
} finally { Pop-Location }
$out = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $PSScriptRoot '..\lint\run_lint_tests.ps1') -Exe $Exe -Filter 'method-pascalcase-ide-handler*' 2>&1 | ForEach-Object { "$_" } } | Out-String
Check 'D2: method-pascalcase IDE handler fixture (negatives + setPAR1 control)' ($LASTEXITCODE -eq 0) $out
Write-Host ("{0} PASS" -f $script:Passed)
if (-not $script:Failed -and (Test-Path $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:Failed) { exit 1 }