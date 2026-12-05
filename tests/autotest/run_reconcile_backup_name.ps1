<#
  run_reconcile_backup_name.ps1 -- reconcile-project must not call a LIVE unit stale because
  its NAME contains "backup" (RECONCILE-BACKUP-NAME-FP: DRagLint.Convert.Backup).
  A backup-shaped name (uCache_BACKUP) must still be stale: that is the positive control.
  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$fail = $false
function Check($n, $ok) { Write-Host ("  [{0}] {1}" -f $(if ($ok) {'PASS'} else {'FAIL'}), $n) -ForegroundColor $(if ($ok) {'Green'} else {'Red'}); if (-not $ok) { $script:fail = $true } }
. "$PSScriptRoot\lib\HermeticEngine.ps1"; $Exe = Get-HermeticEngine $Exe   # 152 HG1: no machine drag-lint.json
$exeSrc = (Resolve-Path $Exe).Path; $exeSrcDir = Split-Path -Parent $exeSrc
$w = "$env:TEMP\draglint_recon_nm_$PID"
[IO.Directory]::CreateDirectory($w) | Out-Null
# Hermetic engine copy with NO drag-lint.json (the copy has none): the deployed drag-lint.json carries "*BACKUP*" in
# indexes.exclude, and reconcile-project feeds indexes.exclude in as extra stale globs (a second,
# separate source of the same false positive; see the lane report). This test pins the BUILT-IN glob.
$eng = "$w\eng"; [IO.Directory]::CreateDirectory($eng) | Out-Null; $engExe = Join-Path $eng 'drag-lint.exe'
Copy-Item $exeSrc $engExe -Force
Get-ChildItem $exeSrcDir -Filter '*.dll' | ForEach-Object { Copy-Item $_.FullName "$eng\$($_.Name)" -Force }
if (Test-Path "$exeSrcDir\rules") { Copy-Item "$exeSrcDir\rules" "$eng\rules" -Recurse -Force }
$Exe = $engExe
function Put($n, $t) { [IO.File]::WriteAllText("$w\$n", ($t -replace "`r?`n","`r`n"), [Text.Encoding]::ASCII) }
Put 'App.dpr' "program App;`nuses`n  uMain in 'uMain.pas';`nbegin`nend.`n"
Put 'App.dproj' "<?xml version=`"1.0`" encoding=`"utf-8`"?>`n<Project xmlns=`"http://schemas.microsoft.com/developer/msbuild/2003`">`n  <ItemGroup>`n    <DCCReference Include=`"uMain.pas`"/>`n  </ItemGroup>`n</Project>`n"
Put 'uMain.pas' "unit uMain;`ninterface`nuses Conv.Backup, uCache_BACKUP;`nimplementation`nend.`n"
Put 'Conv.Backup.pas' "unit Conv.Backup;`ninterface`nimplementation`nend.`n"
Put 'uCache_BACKUP.pas' "unit uCache_BACKUP;`ninterface`nimplementation`nend.`n"
Push-Location C:\TEMP
try {
  $rep = & { $ErrorActionPreference = 'Continue'; & $Exe reconcile-project "$w\App.dpr" 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'both units reach the report as MISSING (scenario fires)' (($rep -match 'MISSING[\s\S]*Conv\.Backup') -and ($rep -match 'MISSING[\s\S]*uCache_BACKUP'))
  $stale = if ($rep -match '(?s)STALE.*?(?=SUGGESTED|\z)') { $Matches[0] } else { '' }
  Check 'a backup-shaped name stays STALE (positive control)' ($stale -match 'uCache_BACKUP')
  Check 'a live unit whose name merely contains Backup is NOT stale' (($stale -ne '') -and -not ($stale -match 'Conv\.Backup'))
} finally { Pop-Location; [IO.Directory]::Delete($w, $true) }
if ($fail) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }