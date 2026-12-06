<#
  run_v167_REAL167_case_rename.ps1 -- a case-only rename is not a collision with itself.

  THE DEFECT (1.67 INTFIX, since fe460376d STORE-CASE): TRenameRefactoring.ConflictReason asked the
  index for a sibling named like the new name; the lookup is NOCASE, so renaming Station_Name to
  STATION_NAME found the symbol ITSELF and refused with "already exists in the same scope".
  THE FIX: a sibling that is the renamed symbol (same id) is not a collision.

  Cases: C1 case-only rename plans clean; C2 positive control: a different symbol of that name
  (Other_Name) is still refused; C3 positive control: a different symbol that differs only by case
  (OTHER_NAME vs Other_Name written as a separate const) is still refused.
  Exit code: 0 on full pass, 1 on any failure.
#>
[CmdletBinding()]
param([string]$Exe = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
$ErrorActionPreference = 'Stop'
$env:DRAGLINT_RENAME_TEST_UNGATED = '1'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  $c = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $Detail) -ForegroundColor $c
  if (-not $Ok) { $script:Failed = $true }
}
Write-Host '== case-only rename: not a collision with itself ==' -ForegroundColor Cyan
$Exe = (Resolve-Path $Exe).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ("draglint-real167-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $work | Out-Null
try {
  $src = "unit uCaseRen;`r`n`r`ninterface`r`n`r`nconst`r`n  Station_Name = 2;`r`n  Other_Name = 3;`r`n`r`nfunction Total: Integer;`r`n`r`nimplementation`r`n`r`nfunction Total: Integer;`r`nbegin`r`n  Result:= Station_Name + Other_Name;`r`nend;`r`n`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $work 'uCaseRen.pas'), $src, [Text.Encoding]::ASCII)
  $dpr = Join-Path $work 'CaseRen.dpr'
  [IO.File]::WriteAllText($dpr, "program CaseRen;`r`nuses`r`n  uCaseRen in 'uCaseRen.pas';`r`nbegin`r`nend.`r`n", [Text.Encoding]::ASCII)
  $db = Join-Path $work 'cr.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $dpr --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  function Plan([string]$To) {
    (& { $ErrorActionPreference = 'Continue'; & $Exe rename --kind symbol --name uCaseRen.Station_Name --to $To --plan --db $db 2>&1 | ForEach-Object { "$_" } } | Out-String)
  }
  $o1 = Plan 'STATION_NAME'
  Check 'C1 Station_Name -> STATION_NAME plans without "already exists"' (($o1 -notmatch 'already exists') -and ($o1 -notmatch 'refused \[')) $o1.Trim()
  $o2 = Plan 'Other_Name'
  Check 'C2 positive control: Station_Name -> Other_Name (a different symbol) is refused' ($o2 -match 'already exists') $o2.Trim()
  $o3 = Plan 'OTHER_NAME'
  Check 'C3 positive control: Station_Name -> OTHER_NAME (case-variant of a different symbol) is refused' ($o3 -match 'already exists') $o3.Trim()
} finally {
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
