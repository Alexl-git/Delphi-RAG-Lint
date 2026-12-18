<#
  run_v161_NORETURN.ps1 -- 1.61 lane NORETURN: noreturn-contract reports a routine DECLARED noreturn whose
  body falls off the end (or leaves by Exit) on tests\fixtures\v161-noreturn.

  A fixture line that must report carries "// FIRE noreturn-contract"; every other line must stay silent
  (raise-only, if/else raise+Abort, a call to a noreturn routine, a never-ending loop: the silent controls).
  Positive control of the whole runner: -Exe <an engine without this check> -- the FIRE checks fail.
  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v161-noreturn-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = 0
$script:Passed = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { $script:Failed++ }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v161-noreturn").Path
$Rule = 'noreturn-contract'
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*.pas" $Src
$Db  = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'index exit 0' ($LASTEXITCODE -eq 0) "rc=$LASTEXITCODE"

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return ,@() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -ne 'library-rules-not-run' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    [pscustomobject]@{ Key = ("{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r); Severity = "$($_.severity)" } })
}
$want = @(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
  Get-Content $f.FullName | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
$got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
$keys = @($got | ForEach-Object Key)
Check 'the fixture has three firing controls' ($want.Count -eq 3) "$($want.Count)"
foreach ($w in $want) { Check "fires $w" ($keys -contains $w) }
$extra = @($keys | Where-Object { $want -notcontains $_ })
Check "$Rule is silent elsewhere" ($extra.Count -eq 0) ($extra -join ', ')
Check 'the falls-off-the-end finding is a warning' (@($got | Where-Object { $_.Severity -ne 'warning' }).Count -eq 0)
$one = Get-Found @('lint', (Join-Path $Src 'uNr.pas'), '--db', $Db, '--config', $Cfg, '--rule', $Rule)
Check 'lint <file> reports the same lines as lint-all' ((($one | ForEach-Object Key | Sort-Object) -join ' ') -eq (($keys | Sort-Object) -join ' '))

Write-Host ("{0} passed, {1} failed" -f $script:Passed, $script:Failed)
if ($script:Failed -gt 0) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v161-noreturn-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}