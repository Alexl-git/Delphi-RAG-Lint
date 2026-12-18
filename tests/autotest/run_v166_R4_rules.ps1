# positive-control: di-per-thread-in-task
# positive-control: di-registered-never-resolved
# positive-control: nested-try-depth
# positive-control: unused-label
# positive-control: negated-condition-with-else
# positive-control: rsa-key-too-short
# positive-control: fixed-cipher-iv
# positive-control: cookie-without-secure
<#
  run_v166_R4_rules.ps1 -- 1.66 lane R4 (PLAN-RULES-165 B12, B13, C6-C11): the rule-reserve rules on
  tests\fixtures\v166\r4.

    di-per-thread-in-task         B12  Resolve of a singleton-per-thread interface inside a TTask.Run /
                                       CreateAnonymousThread / TParallel.For closure (project-wide)
    di-registered-never-resolved  B13  registered, never resolved / injected (project-wide; OFF; silent with a
                                       generic Resolve<I> wildcard)
    nested-try-depth              C6   the 4th nested try (per-file; ON since 1.67, DEFAULTS167; OFF in 1.66)
    unused-label                  C7   a label no goto jumps to (per-file)
    negated-condition-with-else   C8   `if not X then A else B` (per-file; ON since 1.67, DEFAULTS167; OFF in 1.66)
    rsa-key-too-short             C9   an RSA key below 2048 bits (per-file)
    fixed-cipher-iv               C10  a constant IV handed to a cipher (per-file)
    cookie-without-secure         C11  a cookie added with no Secure / HttpOnly (per-file)

  RULES: each fixture folder is indexed into its own DB. A line that must report carries "// FIRE <rule>";
  every other line, of every rule, must stay silent. Every rule is checked on every fixture. A rule that is OFF
  by default must report with --rule and stay silent in a plain lint-all.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v166-r4-$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Checks = 0
function Check($n, $ok, $d = '') {
  $script:Checks++
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $(if ($ok) { '' } else { $d })) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v166\r4").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
$Rules = @(
  @{ Id = 'di-per-thread-in-task';        Cat = 'dependency-injection'; Sev = 'warning'; On = $true;  Min = 4 },
  @{ Id = 'di-registered-never-resolved'; Cat = 'dependency-injection'; Sev = 'hint';    On = $false; Min = 1 },
  @{ Id = 'nested-try-depth';             Cat = 'complexity';           Sev = 'hint';    On = $true;  Min = 2 },
  @{ Id = 'unused-label';                 Cat = 'dead-code';            Sev = 'hint';    On = $true;  Min = 2 },
  @{ Id = 'negated-condition-with-else';  Cat = 'refactoring';          Sev = 'hint';    On = $true;  Min = 3 },
  @{ Id = 'rsa-key-too-short';            Cat = 'security';             Sev = 'warning'; On = $true;  Min = 5 },
  @{ Id = 'fixed-cipher-iv';              Cat = 'security';             Sev = 'warning'; On = $true;  Min = 5 },
  @{ Id = 'cookie-without-secure';        Cat = 'security';             Sev = 'warning'; On = $true;  Min = 3 })

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -ne 'library-rules-not-run' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Wanted([string]$Src, [string]$R) {
  return ,@(Get-ChildItem $Src -Include *.pas, *.dpr -Recurse | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $R\b") { "{0}:{1} {2}" -f $f.Name, $n, $R } } })
}

foreach ($Case in @('thread', 'never', 'neverwild', 'file')) {
  Write-Host "FIXTURE $Case" -ForegroundColor Cyan
  $Src = Join-Path $WorkDir $Case
  New-Item -ItemType Directory $Src | Out-Null
  Copy-Item "$Fix\$Case\*" $Src
  $Db = Join-Path $WorkDir "$Case.sqlite"
  & { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check "$Case indexed" (Test-Path $Db)
  $plain = @(Get-Found @('lint-all', '--db', $Db, '--config', $Cfg) | ForEach-Object { $_ })
  foreach ($R in $Rules) {
    $id = $R.Id
    $want = Get-Wanted $Src $id
    $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $id)
    foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
    $extra = @($got | Where-Object { $want -notcontains $_ })
    Check "$Case $id silent elsewhere ($($want.Count) FIRE line(s))" ($extra.Count -eq 0) ($extra -join ', ')
    $mine = @($plain | Where-Object { $_ -match " $id$" })
    if ($R.On) {
      $miss = @($want | Where-Object { $mine -notcontains $_ })
      $more = @($mine | Where-Object { $want -notcontains $_ })
      Check "$Case plain lint-all (ON by default) reports exactly the $id FIRE lines" (($miss.Count -eq 0) -and ($more.Count -eq 0)) "(missing: $($miss -join ', '); extra: $($more -join ', '))"
    } else {
      Check "$Case plain lint-all keeps the OFF rule $id silent" ($mine.Count -eq 0) ($mine -join ', ')
    }
  }
}
foreach ($R in $Rules) {
  $n = @(Get-ChildItem $Fix -Include *.pas, *.dpr -Recurse | Select-String -Pattern "// FIRE $($R.Id)\b").Count
  Check "$($R.Id) has firing controls (positive control)" ($n -ge $R.Min) "($n, need $($R.Min))"
}

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($R in $Rules) {
  $row = @($cat.rules | Where-Object { $_.id -eq $R.Id })
  Check "rules lists $($R.Id) ($($R.Cat), $($R.Sev), enabled=$($R.On))" (($row.Count -eq 1) -and ($row[0].category -eq $R.Cat) -and ($row[0].default_severity -eq $R.Sev) -and ([bool]$row[0].default_enabled -eq $R.On)) "($($row | ConvertTo-Json -Compress))"
}

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v166-r4-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}