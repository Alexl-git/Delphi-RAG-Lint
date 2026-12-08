# positive-control: directive-not-restored
# dl:serial: re-stages <exeDir>\rules (the catalogue every other runner reads); under -Jobs it raced readers (guard run_battery_jobs_guard)
# positive-control: report-memory-leaks-in-release
# positive-control: case-without-else
# positive-control: manual-rounding
# positive-control: kdf-low-iterations
<#
  run_v167_RCG2_rules.ps1 -- 1.67 lane RC-G2 (PLAN-RULES-167 P2.2, G2.1-G2.5): five rules, all OFF by default.

    directive-not-restored          G2.1  coded  (tests\fixtures\v167\rcg2\Directives.pas)
    report-memory-leaks-in-release  G2.2  coded  (tests\fixtures\v167\rcg2\Leaks.dpr)
    case-without-else               G2.3  coded  (tests\fixtures\v167\rcg2\CaseElse.pas)
    manual-rounding                 G2.4  .scm   (tests\lint\manual-rounding.pas)
    kdf-low-iterations              G2.5  .scm   (tests\lint\kdf-low-iterations.pas)

  Checks per rule: (1) the fixture's FIRE lines (coded: `// FIRE <rule>` markers; .scm: the .expected directives) report and
  nothing else does -- the near-miss negatives are part of the fixture; (2) a plain lint (rule OFF) reports 0 of it
  (positive control: the rule is what makes the difference); (3) overlap proof: on every FIRE line the NEAR rules named in the
  spec stay silent although they are enabled too; (4) `rules --json` lists the id with the spec category / severity, OFF.
  Extra: the near rules DO fire on their own lines (the {$R-} / {$WARNINGS OFF} lines of Directives.pas).
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe). Rules are synced into <exe-dir>\rules first.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param([string]$Exe = '')
$ErrorActionPreference = 'Stop'
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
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
$Repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$RulesDst = Join-Path (Split-Path $Exe -Parent) 'rules'
if (-not (Test-Path $RulesDst)) { New-Item -ItemType Directory $RulesDst | Out-Null }
Copy-Item "$Repo\rules\*.scm" $RulesDst -Force
Copy-Item "$Repo\rules\*.json" $RulesDst -Force
$Fix = "$Repo\tests\fixtures\v167\rcg2"
$Lint = "$Repo\tests\lint"
$Work = Join-Path $env:TEMP "drag-lint-v167-rcg2-$PID"
New-Item -ItemType Directory $Work | Out-Null
try {

function Get-Findings([string]$File, [string]$Cfg) {
  $argv = @('lint', $File, '--json')
  if ($Cfg) { $argv += @('--config', $Cfg) }
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @argv 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return @($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ })
}
function Write-Cfg([string]$Name, [string]$Json) {
  $p = Join-Path $Work $Name
  [IO.File]::WriteAllText($p, $Json, [Text.Encoding]::ASCII)
  return $p
}

# rule -> fixture file, near rules (enabled in the overlap run, must stay silent on every FIRE line)
$Cases = @(
  @{ Id = 'directive-not-restored';         File = "$Fix\Directives.pas"; Cat = 'other';        Sev = 'hint';    Min = 3
     Near = @('checks-disabled-directive', 'warnings-off-not-restored') },
  @{ Id = 'report-memory-leaks-in-release'; File = "$Fix\Leaks.dpr";      Cat = 'other';        Sev = 'hint';    Min = 3
     Near = @('debug-display-placeholder') },
  @{ Id = 'case-without-else';              File = "$Fix\CaseElse.pas";   Cat = 'structure';    Sev = 'hint';    Min = 4
     Near = @('exhaustive-enum-case', 'case-with-too-few-branches', 'case-magic-numbers', 'case-same-branches') },
  @{ Id = 'manual-rounding';                File = "$Lint\manual-rounding.pas";    Cat = 'bug-patterns'; Sev = 'info';    Min = 2  # 1.67 FP-F3: Floor(X + 0.5) is correct half-up, its fixture line is a MISS now (Trunc / Int still fire)
     Near = @() },  # no near rule; magic-literal (OFF, names the literal) co-fires by design
  @{ Id = 'kdf-low-iterations';             File = "$Lint\kdf-low-iterations.pas"; Cat = 'security';     Sev = 'warning'; Min = 3
     Near = @('weak-hash-for-secret') }
)
foreach ($C in $Cases) {
  $id = $C.Id
  Write-Host "RULE $id" -ForegroundColor Cyan
  $file = $C.File
  $base = [IO.Path]::GetFileNameWithoutExtension($file)
  $fire = @(); $quiet = @()
  $exp = Join-Path (Split-Path $file -Parent) "$base.expected"
  if (Test-Path $exp) {
    foreach ($d in [IO.File]::ReadAllLines($exp)) {
      $t = $d.Trim()
      if ($t -match "^$id (\d+)$") { $fire += [int]$Matches[1] }
      elseif ($t -match "^!$id (\d+)$") { $quiet += [int]$Matches[1] }
    }
  } else {
    $n = 0
    foreach ($l in [IO.File]::ReadAllLines($file)) { $n++; if ($l -match "// FIRE $id\b") { $fire += $n } elseif ($l -match '// (NEAR-MISS|GOOD)') { $quiet += $n } }
  }
  $cfg = Write-Cfg "$id.cfg.json" ('{ "enabled": ["' + $id + '"] }')
  $got = @(Get-Findings $file $cfg | Where-Object { $_.rule -eq $id } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
  foreach ($l in $fire) { Check "fires $base L$l" ($got -contains $l) }
  $extra = @($got | Where-Object { $fire -notcontains $_ })
  Check "$id silent elsewhere in $base ($($fire.Count) FIRE line(s))" ($extra.Count -eq 0) ("extra lines: " + ($extra -join ','))
  foreach ($l in $quiet) { Check "near-miss $base L$l silent" ($got -notcontains $l) }
  Check "$id has firing controls ($($fire.Count) >= $($C.Min))" ($fire.Count -ge $C.Min)
  $plain = @(Get-Findings $file '' | Where-Object { $_.rule -eq $id })
  Check "$id OFF by default: a plain lint reports 0" ($plain.Count -eq 0) ("(got $($plain.Count))")
  # overlap proof: the near rules are enabled too and must be silent on every FIRE line
  $en = @($id) + @($C.Near)
  $ov = Write-Cfg "$id.ov.json" ('{ "enabled": [' + (($en | ForEach-Object { '"' + $_ + '"' }) -join ', ') + '] }')
  $all = @(Get-Findings $file $ov)
  foreach ($l in $fire) {
    $others = @($all | Where-Object { [int]$_.start_line -eq $l -and $_.rule -ne $id } | ForEach-Object { $_.rule } | Sort-Object -Unique)
    $near = @($others | Where-Object { $C.Near -contains $_ })
    Check "overlap $id L${l}: near rules silent (others: $(if ($others) { $others -join ',' } else { 'none' }))" ($near.Count -eq 0) ($near -join ',')
  }
}

Write-Host 'THE NEAR RULES FIRE ON THEIR OWN LINES (Directives.pas)' -ForegroundColor Cyan
$dir = "$Fix\Directives.pas"
$ownCfg = Write-Cfg 'own.json' '{ "enabled": ["directive-not-restored", "checks-disabled-directive", "warnings-off-not-restored"] }'
$own = @(Get-Findings $dir $ownCfg)
$ln = 0; $rLine = 0; $wLine = 0
foreach ($l in [IO.File]::ReadAllLines($dir)) { $ln++; if ($l -match '^\{\$R-\}') { $rLine = $ln } elseif ($l -match '^\{\$WARNINGS OFF\}') { $wLine = $ln } }
Check "checks-disabled-directive fires on the {`$R-} line L$rLine" (@($own | Where-Object { $_.rule -eq 'checks-disabled-directive' -and [int]$_.start_line -eq $rLine }).Count -ge 1)
Check "warnings-off-not-restored fires on the {`$WARNINGS OFF} line L$wLine" (@($own | Where-Object { $_.rule -eq 'warnings-off-not-restored' -and [int]$_.start_line -eq $wLine }).Count -ge 1)
Check 'directive-not-restored silent on both of those lines' (@($own | Where-Object { $_.rule -eq 'directive-not-restored' -and (@($rLine, $wLine) -contains [int]$_.start_line) }).Count -eq 0)

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($C in $Cases) {
  $row = @($cat.rules | Where-Object { $_.id -eq $C.Id })
  Check "rules lists $($C.Id) ($($C.Cat), $($C.Sev), enabled=False)" (($row.Count -eq 1) -and ($row[0].category -eq $C.Cat) -and ($row[0].default_severity -eq $C.Sev) -and (-not [bool]$row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"
}
if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (Test-Path -LiteralPath $Work) { [IO.Directory]::Delete($Work, $true) }
}
