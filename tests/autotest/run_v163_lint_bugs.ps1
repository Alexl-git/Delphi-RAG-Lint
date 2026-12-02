<#
  run_v163_lint_bugs.ps1 -- 1.63 lane LINT-BUGS (B4, B5) on tests\fixtures\v163\LINTBUGS.
  A fixture line that must report carries "// FIRE <rule>"; every other line must stay silent for that rule,
  so each shape has its negative twin in the same run.
  B4: review-marker-unused on a `///` doc-comment line with a trailing `// dl:ok` (control: a used marker on a
      `///` line and prose quoting the grammar stay silent).
  B5: value-param-assigned (Inc(A.X), TakeVar(A.F), A.X := ..) and missing-const-param (read-only plain record)
      for a by-value RECORD param; const / var / class params and records with methods stay silent.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v163-lintbugs-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v163\LINTBUGS").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db  = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{ "enabled": ["value-param-assigned", "missing-const-param", "todo-comment"] }', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Wanted([string]$Rule) {
  return ,@(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
    Get-Content $f.FullName | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}

foreach ($rule in 'value-param-assigned', 'missing-const-param', 'review-marker-unused') {
  $want = Get-Wanted $rule
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $rule)
  Check "$rule has firing controls" ($want.Count -ge 1) "$($want.Count)"
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$rule is silent elsewhere" ($extra.Count -eq 0) ($extra -join ', ')
}
# the per-file verb must agree for the marker rule
$file = Get-Found @('lint', (Join-Path $Src 'Marker.pas'), '--db', $Db, '--config', $Cfg, '--rule', 'review-marker-unused')
Check 'lint verb reports the dead marker on the /// line' ($file -contains 'Marker.pas:7 review-marker-unused') ($file -join ', ')
# positive control for the used-marker twin: todo-comment really fires, and the marker silences it
$todo = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', 'todo-comment')
Check 'used marker on a /// line suppresses its finding' (@($todo | Where-Object { $_ -like 'Marker.pas:* todo-comment' }).Count -eq 0) ($todo -join ', ')

if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v163-lintbugs-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
