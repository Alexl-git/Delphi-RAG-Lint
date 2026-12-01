#Requires -Version 7.3
<#
  run_v162_FR3MENU.ps1 -- FR3-MENU (drag-lint 1.62): the Write to Grid diff dialog wired into the Field Repository menu, and
  the lookup-source report row.

  M  tests\plugin\gridrepo\GridRepoModelTests.dpr (built with build\_build_plugin_gridrepo_tests_local.bat): the pure
     helpers of the wiring -- GridExistingColumns, GridColumnsOfSelection, GridColumnsArg (cases C1-C6) -- and the 1.60 cases
  S  source anchors that cannot be built without ToolsAPI: dclDragLintWizard.dpk and .dproj list both GridPropDiff units;
     GridPlan (write-grid) reads the designer selection or PickGridColumns, passes the SAME --columns to the dry run and the
     apply run (it is part of the plan id), asks through ConfirmGridPropDiff; row 16 lookup-source is registered

  A MISSING toolchain or test exe is a FAIL, never a skip. Parameters: -Repo (default: two levels above this script)
#>
[CmdletBinding()]
param([string]$Repo = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$n, [bool]$ok, [string]$d = '') {
  Write-Host ("[{0}] {1} {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n, $(if ($ok) { '' } else { $d }))
  if (-not $ok) { $script:Failed = $true }
}
Write-Host '== v162 FR3-MENU ==' -ForegroundColor Cyan
$work = Join-Path $env:TEMP "drag-lint-v162-fr3menu-$PID"
try {
  [IO.Directory]::CreateDirectory($work) | Out-Null
  $bat = Join-Path $Repo 'build\_build_plugin_gridrepo_tests_local.bat'
  $log = Join-Path $work 'build.log'
  & cmd.exe /c "`"$bat`" `"$work`" > `"$log`" 2>&1"
  $built = (Get-Content -LiteralPath $log -Raw) -match 'BUILD_EXITCODE=0'
  Check 'M0 GridRepoModelTests builds' $built (Get-Content -LiteralPath $log -Tail 5 | Out-String)
  $exe = Join-Path $work 'GridRepoModelTests.exe'
  if ($built -and (Test-Path -LiteralPath $exe)) {
    $out = & { $ErrorActionPreference = 'Continue'; & $exe 2>&1 } | Out-String
    Check 'M1 every case passes (C1-C6 included)' (($LASTEXITCODE -eq 0) -and ($out -match 'fail=0') -and ($out -match 'PASS C6')) $out
  }
  $plug = Join-Path $Repo 'src\delphi-plugin'
  $cmd = [IO.File]::ReadAllText((Join-Path $plug 'DragLint.Plugin.Cmd.FieldRepo.pas'))
  $dpk = [IO.File]::ReadAllText((Join-Path $plug 'dclDragLintWizard.dpk'))
  $dpj = [IO.File]::ReadAllText((Join-Path $plug 'dclDragLintWizard.dproj'))
  Check 'S1 dpk lists Model and Form' (($dpk -match "GridPropDiff\.Model in 'DragLint\.Plugin\.GridPropDiff\.Model\.pas'") -and ($dpk -match "GridPropDiff\.Form in 'DragLint\.Plugin\.GridPropDiff\.Form\.pas' \{GridPropDiffForm\}"))
  Check 'S2 dproj lists Model and Form' (($dpj -match 'Include="DragLint\.Plugin\.GridPropDiff\.Model\.pas"') -and ($dpj -match 'Include="DragLint\.Plugin\.GridPropDiff\.Form\.pas"'))
  Check 'S3 write-grid asks through ConfirmGridPropDiff' ($cmd -match 'ConfirmGridPropDiff\(pOutput, pPlan\)')
  Check 'S4 no selection -> PickGridColumns over the existing columns' ($cmd -match 'PickGridColumns\(Existing, Chosen\)')
  Check 'S5 dry run and apply run carry the same --columns' (($cmd -match 'GridArgs\(SUB_WRITE_GRID, Form\.Dfm, View, True\) \+ Columns') -and ($cmd -match 'GridArgs\(SUB_WRITE_GRID, pForm\.Dfm, pView, False\) \+ pColumns'))
  Check 'S6 the lookup-source row is registered' ($cmd -match "RegisterRow\('field-repository-16-lookup-source', 'Lookup Sources of This Form\.\.\.', True, InvokeLookupSource\)")
  Check 'S7 lookup-source is a report: no --select, no --apply' ($cmd -notmatch "SUB_LOOKUP_SOURCE[^\r\n]*(--apply|SelectArg)")
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
if ($script:Failed) { Write-Host 'FR3MENU: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'FR3MENU: PASS' -ForegroundColor Green
