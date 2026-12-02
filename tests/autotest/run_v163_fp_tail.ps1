<#
  run_v163_fp_tail.ps1 -- 1.63 FP-TAIL163 lane (PLAN-163 T5).
  (H) hardcoded-string (PROBE3 (b), ~50 % true on CLIENT): DUnit/DUnitX assertion calls, programmer-error
      exception constructors and `CodeLocation: ...` diagnostics are not UI text.
      Fixtures tests\lint\hardcoded-string-v163-excl.pas (negatives) and -pos.pas (positive controls).
  (D) method-pascalcase: a CLASS method the sibling DFM binds through a non-On* event property
      (AfterScroll / BeforePost: FP-DOC.1b read only On* rows) is exempt; a method named by a
      property that is not an event (Afterward = ...) and an unbound method still fire.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-fptail163-$PID"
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
function RowsOf([string]$o) { $r = @(); try { $r = @(($o | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $r = @() }; return ,$r }
function At($rows, [string]$rule, [int]$line) { @($rows | Where-Object { $_.rule -eq $rule -and $_.start_line -eq $line }) }

# H: hardcoded-string fixtures
$out = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $PSScriptRoot '..\lint\run_lint_tests.ps1') -Exe $Exe -Filter 'hardcoded-string-v163*' 2>&1 | ForEach-Object { "$_" } } | Out-String
Check 'H: hardcoded-string v163 fixtures (excl negatives + pos controls)' (($LASTEXITCODE -eq 0) -and ($out -match '2 pass / 0 fail')) $out

# D: non-On* DFM event bindings
$dd = Join-Path $WorkDir 'dfm'; New-Item -ItemType Directory -Force $dd | Out-Null
$pas = @('unit dmx;', 'interface', 'type', '  TDmX = class', '  public',
  '    procedure qryafterScroll(DataSet: TObject);',
  '    procedure checkBeforePost(DataSet: TObject);',
  '    procedure afterward(DataSet: TObject);',
  '    procedure notBound(DataSet: TObject);',
  '  end;', '', 'implementation', '',
  'procedure TDmX.qryafterScroll(DataSet: TObject); begin end;',
  'procedure TDmX.checkBeforePost(DataSet: TObject); begin end;',
  'procedure TDmX.afterward(DataSet: TObject); begin end;',
  'procedure TDmX.notBound(DataSet: TObject); begin end;', '', 'end.')
[IO.File]::WriteAllText((Join-Path $dd 'dmx.pas'), (($pas -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
$dfm = @('object DmX: TDmX', '  object qry: TFDQuery', '    AfterScroll = qryafterScroll', '    BeforePost = checkBeforePost',
  '    Afterward = afterward', '  end', 'end')
[IO.File]::WriteAllText((Join-Path $dd 'dmx.dfm'), (($dfm -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
$db = Join-Path $WorkDir 'dmx.sqlite'
Push-Location $dd
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $dd --db $db --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $la = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --json --library-db none 2>$null } | Out-String)
  $rows = RowsOf $la
  Check 'D SANITY: lint-all JSON parsed' ($rows.Count -ge 1) $la
  Check 'D1: AfterScroll-bound qryafterScroll not method-pascalcase' (@(At $rows 'method-pascalcase' 6).Count -eq 0) $la
  Check 'D2: BeforePost-bound checkBeforePost not method-pascalcase' (@(At $rows 'method-pascalcase' 7).Count -eq 0) $la
  Check 'D3 CONTROL: afterward named by non-event property Afterward still fires' (@(At $rows 'method-pascalcase' 8).Count -ge 1) $la
  Check 'D4 CONTROL: unbound notBound still fires' (@(At $rows 'method-pascalcase' 9).Count -ge 1) $la
} finally { Pop-Location }
Write-Host ("{0} PASS" -f $script:Passed)
if (-not $script:Failed -and (Test-Path $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:Failed) { exit 1 }