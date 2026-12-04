<#
  run_v165_RCA_loopfix.ps1 -- 1.65 lane RC-A: the loop-var-too-narrow autofix on tests\fixtures\v165\rca\LoopFix.pas.
  Fixable (b: Byte, two loops) -> declaration becomes Integer, ONE edit; SharedDecl (i, j: Byte) and PassedOn
  (counter handed to a call) -> declined, text unchanged. After --apply the rule is silent and a second --fix
  applies nothing (idempotent). Parameters: -Exe <engine>, -WorkDir.  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-rca-loopfix-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $n, $(if ($ok) { '' } else { $d }))
  if (-not $ok) { $script:Failed = $true }
}
$Exe = (Resolve-Path $Exe).Path
$Src = (Resolve-Path "$PSScriptRoot\..\fixtures\v165\rca\LoopFix.pas").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$F = Join-Path $WorkDir 'LoopFix.pas'
Copy-Item $Src $F
function Run([string[]]$a) { & { $ErrorActionPreference = 'Continue'; & $Exe lint $F @a 2>&1 | ForEach-Object { "$_" } } }
function Count-Rule { $r = (& { $ErrorActionPreference = 'Continue'; & $Exe lint $F --json 2>$null }) -join "`n"; $i = $r.IndexOf('['); @(($r.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ }) | Where-Object { $_.rule -eq 'loop-var-too-narrow' }).Count }
Check 'rule fires on all five routines before the fix (6 loops)' ((Count-Rule) -eq 6) "got $(Count-Rule)"
$dry = Run @('--fix', '--fix-rule', 'loop-var-too-narrow')
Check 'dry run proposes exactly one edit' (@($dry | Where-Object { $_ -match '^\s+replace L' }).Count -eq 1) ($dry -join ' | ')
Check 'dry run flags the fix risky' (($dry -join "`n") -match 'risky')
Run @('--fix', '--fix-rule', 'loop-var-too-narrow', '--apply') | Out-Null
$t = [IO.File]::ReadAllText($F)
Check 'b is now Integer' ($t -match '(?m)^\s*b: Integer;')
Check 'i, j: Byte untouched (shared declaration declined)' ($t -match 'i, j: Byte;')
Check 'w: Word untouched (passed to a call declined)' ($t -match 'w: Word;')
Check 'nx: Byte untouched (passed as an argument beside a nested call)' ($t -match 'nx: Byte;')
Check 'ml: Byte untouched (passed as an argument on a continuation line)' ($t -match 'ml: Byte;')
Check 'only the declined loops still report (4)' ((Count-Rule) -eq 4) "got $(Count-Rule)"
$again = Run @('--fix', '--fix-rule', 'loop-var-too-narrow', '--apply')
Check 'second --fix applies nothing' (-not (($again -join "`n") -match 'applied [1-9]')) ($again -join ' | ')
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v165-rca-loopfix-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
