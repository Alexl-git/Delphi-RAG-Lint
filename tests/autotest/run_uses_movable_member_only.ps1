# Guard (1.65 FP165 a): uses-movable-to-implementation must not fire on a unit the file reaches ONLY
# through a member of one of its types (`GS.KName`, GS declared in another unit). Member access needs
# no uses entry, so the entry is dead -- unused-unit-in-uses owns it; "move it down" was the wrong
# diagnosis (ORM3 CLIENT uMain.ViewModel.pas:24 IuMicObject: 224 of 251 findings had this shape).
# Fixture tests\lint-project\uses-movable-member-only:
#   uA.pas:6 uK -- only GS.KName in the implementation           -> movable SILENT, unused-unit-in-uses FIRES
#   uP.pas:6 uK -- the implementation declares X: TK             -> movable FIRES (positive control)
#   uQ.pas:6 uH -- the implementation calls the helper S.Twice   -> movable FIRES (a helper needs scope)
# Usage: pwsh -File tests/autotest/run_uses_movable_member_only.ps1 [-Exe <path>]
[CmdletBinding()]
param([string]$Exe = '',
      [string]$WorkDir = "$env:TEMP\drag-lint-umo-$PID")
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\g8-common.ps1"
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$rule = 'uses-movable-to-implementation'
try {
  $fx = New-G8Scratch 'uses-movable-member-only' $WorkDir
  $db = Join-Path $WorkDir 'fx.sqlite'
  Check 'index exits 0' ((Invoke-G8Index $Exe $fx $db) -eq 0)
  $f = @(Get-G8Findings $Exe $db $rule | ForEach-Object { $_ })
  $u = @(Get-G8Findings $Exe $db 'unused-unit-in-uses' | ForEach-Object { $_ })
  Show-G8Findings $f
  function At($rows, $file, $line) { @($rows | Where-Object { $_.file_path -match "$file\.pas$" -and [int]$_.start_line -eq $line }).Count }
  Check 'member-only: uK on uA.pas:6 is NOT movable' ((At $f 'uA' 6) -eq 0)
  Check 'member-only: unused-unit-in-uses owns uA.pas:6' ((At $u 'uA' 6) -eq 1)
  Check 'positive: uK on uP.pas:6 is movable (TK named in the implementation)' ((At $f 'uP' 6) -eq 1)
  Check 'positive: uH on uQ.pas:6 is movable (helper member needs the unit in scope)' ((At $f 'uQ' 6) -eq 1)
  Check 'exactly two movable findings' ($f.Count -eq 2)
} finally { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }