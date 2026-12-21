<#
  stage-pipemod.ps1 -EngineDir <dir> [-Config Debug] -- stages the SHIPPED data modules (1.67 PIPEMOD, SPEC-PIPEMOD
  section 9) beside an engine, from their build outputs (build\build_pipemod_all.bat builds them first):

    src\tools\data-modules\firebird\Win64\<Config>\dl-data-firebird.exe -> <dir>\modules\dl-data-firebird.exe
    src\tools\data-modules\csv\Win64\<Config>\dl-data-csv.exe           -> <dir>\modules\dl-data-csv.exe
    src\tools\data-modules\excel\Win64\<Config>\dl-data-excel.exe       -> <dir>\modules\dl-data-excel.exe
    src\tools\data-modules\paradox\Win32\<Config>\dl-data-paradox.exe   -> <dir>\modules\x86\dl-data-paradox.exe

  Each copy goes through stage-engine.ps1 (plain copy first; on a lock it names the holder, stops only processes
  running THAT module image and retries), then the whole folder is checked with Test-PipeModLayout -RequireAll.
  The test-only dl-data-fake.exe is never staged. A target under third_party\dll-win32\ or third_party\dll\ is
  REFUSED (exit 2): those folders win bare-name resolution ahead of dll-win64\ (the retired-Win32-engine trap).
  Exit 0 staged and valid, 1 failed, 2 refused.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)] [string] $EngineDir,
  [string] $Config = 'Debug',
  [string] $Repo = ''
)
$ErrorActionPreference = 'Stop'
if (-not $Repo) { $Repo = Join-Path $PSScriptRoot '..' }
$Repo = [IO.Path]::GetFullPath($Repo)
$EngineDir = [IO.Path]::GetFullPath($EngineDir)
. (Join-Path $PSScriptRoot 'PipeModLayout.ps1')

foreach ($d in 'third_party\dll-win32', 'third_party\dll') {
  $bad = [IO.Path]::GetFullPath((Join-Path $Repo $d)).TrimEnd('\')
  if (($EngineDir.TrimEnd('\') -ieq $bad) -or $EngineDir.StartsWith($bad + '\', [StringComparison]::OrdinalIgnoreCase)) {
    Write-Host "REFUSED: $EngineDir is a 32-bit engine folder; data modules go beside the Win64 engine only" -ForegroundColor Red
    exit 2
  }
}
if (-not (Test-Path -LiteralPath $EngineDir -PathType Container)) { Write-Host "ERROR: no engine folder $EngineDir" -ForegroundColor Red; exit 1 }

$stageEngine = Join-Path $PSScriptRoot 'stage-engine.ps1'
foreach ($m in @(Get-PipeModShipped)) {
  $src = Get-PipeModBuildOutput $Repo $m $Config
  if (-not (Test-Path -LiteralPath $src -PathType Leaf)) { Write-Host "ERROR: not built: $src (run build\build_pipemod_all.bat)" -ForegroundColor Red; exit 1 }
  $mach = Get-PeMachine $src
  if ($mach -ne $m.Machine) { Write-Host "ERROR: $src is $mach, expected $($m.Machine)" -ForegroundColor Red; exit 1 }
  $dst = Join-Path $EngineDir $m.Rel
  [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
  & pwsh -NoProfile -File $stageEngine -FreshExe $src -Target $dst
  if ($LASTEXITCODE -ne 0) { Write-Host "ERROR: failed to stage $dst" -ForegroundColor Red; exit 1 }
}
$problems = @(Test-PipeModLayout -EngineDir $EngineDir -RequireAll)
if ($problems.Count) {
  Write-Host "ERROR: the module layout of $EngineDir is not valid:" -ForegroundColor Red
  foreach ($p in $problems) { Write-Host "  $p" -ForegroundColor Red }
  exit 1
}
Write-Host ("OK: staged {0} data module(s) into {1}\modules (x64) and modules\x86 (x86)" -f @(Get-PipeModShipped).Count, $EngineDir)
exit 0
