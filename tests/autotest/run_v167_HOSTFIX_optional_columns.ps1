<#
  run_v167_HOSTFIX_optional_columns.ps1 -- 1.67 HOSTFIX: the field-by-name-in-loop autofix
  (3a64bafb9) hoisted FieldByName on CONDITIONAL columns out of their guarded reads, so an older
  DB raised "Field '<x>' not found" (exit 3) where 1.66 answered:
    unit_uses.origin_path / include_line (selected only when HasUseOriginCols):
      FindUsersOfUnit     <- query unit-usage --unit U
      GetUnitUsesForFile  <- find-unit --name X --in F
    refs host_unbound (selected only when HasRefHostBindings): covered by
      run_v1511_INC2_per_host_bindings.ps1 (M checks on the v25 copy).

  Fixture tests\autotest\fixtures\v1511-INC2 (PhA uses PhU). A copy of the index loses the two
  unit_uses columns (DROP COLUMN through tests\DlSqlite.ps1) = the pre-N-06 shape.
  RED on the unfixed 1.67 build: both verbs exit 3 on the copy. pwsh 7.

  Usage: pwsh -File tests\autotest\run_v167_HOSTFIX_optional_columns.ps1 [-Exe <drag-lint.exe>]
#>
param([string]$Exe = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$exePath = (Resolve-Path $Exe).Path
. "$repo\tests\autotest\lib\HermeticEngine.ps1"; $exePath = Get-HermeticEngine $exePath
. (Join-Path $PSScriptRoot '..\DlSqlite.ps1')
Import-DlSqlite -Dll (Join-Path (Split-Path (Resolve-Path $Exe).Path -Parent) 'sqlite3.dll')

$script:pass = 0; $script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:fail++; Write-Host "[FAIL] $Name  ($Detail)" -ForegroundColor Red }
}
function Run([string[]]$CliArgs) {
  $o = (& { $ErrorActionPreference = 'Continue'; & $exePath @CliArgs 2>&1 | ForEach-Object { "$_" } } | Out-String)
  return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $o }
}

$fx      = Join-Path $repo 'tests\autotest\fixtures\v1511-INC2'
$scratch = Join-Path $env:TEMP "dl-v167-hostfix-$PID"
New-Item -ItemType Directory -Force $scratch | Out-Null
try {
  $db = Join-Path $scratch 'full.sqlite'
  $r = Run @('index', $fx, '--db', $db)
  Check 'index exit 0' ($r.Code -eq 0) "exit $($r.Code)"

  # positive control: the full index answers both verbs
  $r = Run @('query', 'unit-usage', '--unit', 'PhU', '--db', $db)
  Check 'control: unit-usage on the full index lists PhA' (($r.Code -eq 0) -and ($r.Out -match 'PhA\.pas')) "exit $($r.Code)"
  $r = Run @('find-unit', '--name', 'UProc', '--in', (Join-Path $fx 'PhA.pas'), '--db', $db)
  Check 'control: find-unit on the full index answers' (($r.Code -eq 0) -and ($r.Out -match 'PhU')) "exit $($r.Code)"

  $old = Join-Path $scratch 'no-origin-cols.sqlite'
  Copy-Item $db $old
  $rc = [DlSqlite]::Exec($old, 'DROP INDEX IF EXISTS idx_unit_uses_origin; ALTER TABLE unit_uses DROP COLUMN origin_path; ALTER TABLE unit_uses DROP COLUMN include_line;')
  Check 'the copy lost unit_uses.origin_path / include_line' ($rc -eq 0) "rc $rc"

  $r = Run @('query', 'unit-usage', '--unit', 'PhU', '--db', $old)
  Check 'FindUsersOfUnit: unit-usage on the copy answers (no Field not found)' (($r.Code -eq 0) -and ($r.Out -notmatch 'not found') -and ($r.Out -match 'PhA\.pas')) "exit $($r.Code)"
  $r = Run @('find-unit', '--name', 'UProc', '--in', (Join-Path $fx 'PhA.pas'), '--db', $old)
  Check 'GetUnitUsesForFile: find-unit on the copy answers (no Field not found)' (($r.Code -eq 0) -and ($r.Out -notmatch 'not found') -and ($r.Out -match 'PhU')) "exit $($r.Code)"
} finally {
  if (Test-Path $scratch) { [IO.Directory]::Delete($scratch, $true) }
}
Write-Host "run_v167_HOSTFIX_optional_columns: $($script:pass) pass, $($script:fail) fail"
exit ([int]($script:fail -gt 0))