<#
  run_rename_preview_refusals.ps1 -- build and run RenamePreviewTests.dpr (E-IDE-PREVIEW-APPLY).

  Rename Symbol's Preview enables Apply only when the dry run exited 0 AND printed no
  `refused [` note: the apply refuses (exit 2, nothing written) whenever one is printed.

  RED, measured 2026-11-08 on base b036f2cb: COMPILE ERROR E2003 undeclared identifier
  'DLRenamePreviewRefusals'. GREEN after the fix: 5 passed, 0 failed.

  Usage: pwsh -File tests\plugin\run_rename_preview_refusals.ps1
#>
[CmdletBinding()]
param(
  [string]$Dpr     = '',
  # -Exe <RenamePreviewTests.exe>: run this prebuilt test exe and skip the dcc64 build (a lane with no free dcc slot).
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-rename-preview-build-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Dpr) { $Dpr = "$PSScriptRoot\..\RenamePreviewTests.dpr" }
$ErrorActionPreference = 'Stop'

if (-not (Test-Path $Dpr)) { Write-Host "FATAL: dpr not found: $Dpr" -ForegroundColor Red; exit 2 }
$Dpr     = (Resolve-Path $Dpr).Path
$DprDir  = Split-Path $Dpr -Parent
$DprName = Split-Path $Dpr -Leaf

if ($Exe) {
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: -Exe not found: $Exe" -ForegroundColor Red; exit 2 }
  $exe = (Resolve-Path -LiteralPath $Exe).Path
} else {
  $rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
  if (-not (Test-Path $rs)) { Write-Host "FATAL: rsvars not found: $rs" -ForegroundColor Red; exit 2 }

  $plugin = (Resolve-Path "$PSScriptRoot\..\..\src\delphi-plugin").Path
  $core   = (Resolve-Path "$PSScriptRoot\..\..\src\core").Path
  $DcuDir = Join-Path $WorkDir 'dcu'
  [System.IO.Directory]::CreateDirectory($DcuDir) | Out-Null

  $bat = Join-Path $WorkDir 'build.bat'
  $lines = @(
    '@echo off',
    ('call "{0}"' -f $rs),
    ('cd /d "{0}"' -f $DprDir),
    ('dcc64 -B -U"{0};{1}" -E"{2}" -N0"{3}" {4}' -f $plugin, $core, $WorkDir, $DcuDir, $DprName),
    'echo BUILD_EXITCODE=%ERRORLEVEL%'
  )
  [System.IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [System.Text.Encoding]::ASCII)

  $buildLog = Join-Path $WorkDir 'build.log'
  Start-Process cmd.exe -ArgumentList "/c","`"$bat`"" `
    -RedirectStandardOutput $buildLog -RedirectStandardError "$buildLog.err" `
    -NoNewWindow -Wait | Out-Null
  $buildOut = Get-Content $buildLog -Raw
  if ($buildOut -notmatch 'BUILD_EXITCODE=0') {
    Write-Host 'FATAL: compile failed' -ForegroundColor Red
    ($buildOut -split "`r?`n") | Where-Object { $_ -match 'Error|Fatal|BUILD_EXITCODE' } | ForEach-Object { Write-Host $_ }
    exit 2
  }

  $exe = Join-Path $WorkDir ([System.IO.Path]::GetFileNameWithoutExtension($DprName) + '.exe')
  if (-not (Test-Path $exe)) { Write-Host "FATAL: exe not produced: $exe" -ForegroundColor Red; exit 2 }
}

$out = & { $ErrorActionPreference = 'Continue'; & $exe 2>&1 | ForEach-Object { "$_" } } | Out-String
$rc  = $LASTEXITCODE
Write-Host $out.TrimEnd()

try { [System.IO.Directory]::Delete($WorkDir, $true) } catch { }

if ($rc -ne 0) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
if ($out -notmatch '(\d+) passed, 0 failed') {
  Write-Host 'FAIL: no pass/fail summary in output' -ForegroundColor Red; exit 1
}
Write-Host 'PASS' -ForegroundColor Green
exit 0
