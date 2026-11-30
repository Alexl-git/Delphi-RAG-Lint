#Requires -Version 7.3
<#
  run_v161_TTOTA.ps1 -- TTOTA (1.61): apply a write-dfm change set to the form OPEN in the designer, in process.

  M  builds and runs tests\plugin\formapply\FormApplyTests.dpr: DragLint.Plugin.FormApply on a real TDataModule
     (pinned case count)
  S  source anchors of DragLint.Plugin.FormApplyOta (not buildable without ToolsAPI): the designer comes from
     INTAFormEditor.FormDesigner, IDesigner.Modified marks the module, and neither unit links Data.DB (the package
     does not require dbrtl: W1033)

  Usage: pwsh -File tests\plugin\run_v161_TTOTA.ps1 [-WorkDir <dir>]
#>
[CmdletBinding()]
param([string]$WorkDir = "$env:TEMP\drag-lint-v161-ttota-$PID")
. (Join-Path $PSScriptRoot '..\autotest\lib\WorkDirCleanup.ps1')
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$ErrorActionPreference = 'Continue'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:Failed = $true }
}
Write-Host '== in-process form apply ==' -ForegroundColor Cyan
$work = $WorkDir
[IO.Directory]::CreateDirectory($work) | Out-Null
try {
  $bat = Join-Path $Repo 'build\_build_plugin_formapply_tests_local.bat'
  $blog = Join-Path $work 'build.log'
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $work + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
  $bl = Get-Content -LiteralPath $blog -Raw
  Check 'M0 the tests build' (($bl -match 'MODEL_EXITCODE=0') -and ($bl -notmatch 'Error: E\d+')) (($bl -split "`n" | Select-String 'Error' | Select-Object -First 3) -join ' / ')
  $u = @(& { $ErrorActionPreference = 'Continue'; & (Join-Path $work 'FormApplyTests.exe') 2>&1 | ForEach-Object { "$_" } }); $uc = $LASTEXITCODE
  $u | Where-Object { $_ -cmatch '^(FAIL|EXCEPTION)' } | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
  Check "M1 tests ($($u | Select-Object -Last 1)), none skipped" (($uc -eq 0) -and (($u | Select-Object -Last 1) -eq 'Summary: pass=41 fail=0')) ($u | Select-Object -Last 1)
  $ota = [IO.File]::ReadAllText((Join-Path $Repo 'src\delphi-plugin\DragLint.Plugin.FormApplyOta.pas'))
  $core = [IO.File]::ReadAllText((Join-Path $Repo 'src\delphi-plugin\DragLint.Plugin.FormApply.pas'))
  Check 'S1 the designer comes from INTAFormEditor.FormDesigner' (($ota -match 'INTAFormEditor') -and ($ota -match '\.FormDesigner'))
  Check 'S2 IDesigner.Modified marks the module' ($ota -match 'VDesigner\.Modified;')
  Check 'S3 no Data.DB in either unit (the package does not require dbrtl)' (($ota + $core) -notmatch '(?m)^\s*Data\.DB\b')
} finally { Remove-WorkDir $work -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
if ($script:Failed) { Write-Host 'TTOTA: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'TTOTA: PASS' -ForegroundColor Green
exit 0
