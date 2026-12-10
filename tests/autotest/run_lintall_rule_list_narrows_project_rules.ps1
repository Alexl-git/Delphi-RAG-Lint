<#
  run_lintall_rule_list_narrows_project_rules.ps1 -- TAILS168E item 1.
  `lint-all --rule a,b` narrowed the per-file checkers (v1511 B16) but handed the PROJECT-rules pass ''
  whenever the list named two or more project rules (LintSubRule returns '' for Hits <> 1), so every
  project rule ran and only the report was filtered. The pass is now handed the listed project ids.
  OBSERVABLE: DRAGLINT_DEBUG prints `[project-rule] <id>` for each project rule block that runs.
  Every "did not run" assertion has a positive control (the named rules DO run; a bare run runs many).
  Run from a NEUTRAL CWD, pwsh 7.
#>
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-rulelist-project-$PID"
)
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
. (Join-Path $PSScriptRoot 'exe-hint.ps1')
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' })
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir }
New-Item -ItemType Directory $WorkDir | Out-Null
$srcDir = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $srcDir | Out-Null
$unit = "unit uPl;`r`ninterface`r`ntype`r`n  TPl = class`r`n  public`r`n    procedure NeverCalled;`r`n  end;`r`nimplementation`r`nprocedure TPl.NeverCalled;`r`nbegin`r`nend;`r`nend.`r`n"
[System.IO.File]::WriteAllText((Join-Path $srcDir 'uPl.pas'), $unit, [System.Text.Encoding]::ASCII)
$manifest = Join-Path $WorkDir 'manifest.drag-lint.json'
$mtext = '{' + [char]10 +
  '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },' + [char]10 +
  '  "indexes": { "outDir": "out", "sections": [ { "name": "SecPl", "db": "pl.sqlite", "include": ["src"] } ] }' + [char]10 +
  '}'
[System.IO.File]::WriteAllText($manifest, $mtext, [System.Text.Encoding]::ASCII)
$db = Join-Path $WorkDir 'out\pl.sqlite'

function RanIds([string[]]$Extra) {
  $old = $env:DRAGLINT_DEBUG
  $env:DRAGLINT_DEBUG = '1'
  try {
    $argv = @('lint-all', '--db', $db, '--library-db', 'none', '--no-stand-down') + $Extra
    $out = & { $ErrorActionPreference = 'Continue'; & $Exe @argv 2>&1 | ForEach-Object { "$_" } }
    return @($out | ForEach-Object { if ($_ -match '^\[project-rule\] (\S+)') { $Matches[1] } } | Sort-Object -Unique)
  } finally { $env:DRAGLINT_DEBUG = $old }
}

Push-Location C:\TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index --all --config $manifest --only SecPl --jobs 1 2>&1 | ForEach-Object { "$_" } } | Out-Null
  if (-not (Test-Path $db)) { $hint = Get-ExeStartFailureHint $LASTEXITCODE; if ($hint) { Write-Host "FATAL: $hint" -ForegroundColor Red }; Write-Host "FATAL: index did not produce $db" -ForegroundColor Red; exit 2 }

  $bare = RanIds @()
  Check 'C0 CONTROL: a bare run executes many project rules' ($bare.Count -gt 5) ("ran: " + $bare.Count)

  $one = RanIds @('--rule', 'unused-public-symbol')
  Check 'C1 CONTROL: one named rule runs' ($one -contains 'unused-public-symbol') ("ran: " + ($one -join ' '))
  Check 'C1 one named rule runs no other project rule' (@($one | Where-Object { $_ -ne 'unused-public-symbol' }).Count -eq 0) ("ran: " + ($one -join ' '))

  $two = RanIds @('--rule', 'unused-public-symbol,unused-private-member')
  Check 'L0 CONTROL: both named rules run' (($two -contains 'unused-public-symbol') -and ($two -contains 'unused-private-member')) ("ran: " + ($two -join ' '))
  $extra = @($two | Where-Object { $_ -notin @('unused-public-symbol', 'unused-private-member') })
  Check 'L1 a two-rule list runs no unnamed project rule' ($extra.Count -eq 0) ("also ran: " + ($extra -join ' '))
} finally { Pop-Location }
} finally { if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir -ErrorAction SilentlyContinue } }
if ($script:Failed) { Write-Host 'FAILED' -ForegroundColor Red; exit 1 }
Write-Host 'PASSED' -ForegroundColor Green; exit 0
