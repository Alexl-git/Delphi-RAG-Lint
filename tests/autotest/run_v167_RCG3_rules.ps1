# positive-control: dunitx-expected-exception-without-fail
# dl:serial: re-stages <exeDir>\rules (the catalogue every other runner reads); under -Jobs it raced readers (guard run_battery_jobs_guard)
# positive-control: inline-declaration-captured-by-anonymous
# positive-control: monitor-wait-not-in-loop
# positive-control: raise-in-hash-or-tostring
# positive-control: file-exists-toctou
<#
  run_v167_RCG3_rules.ps1 -- 1.67 lane RC-G3 (PLAN-RULES-167 P2.3, G3.1-G3.5): five rules; file-exists-toctou is ON by default since 1.67
  (DEFAULTS167, $OnNow below), the other four stay OFF.

    dunitx-expected-exception-without-fail  G3.1  coded  (tests\fixtures\v167\rcg3\DunitxExpect.pas)
    inline-declaration-captured-by-anonymous G3.2 coded  (tests\fixtures\v167\rcg3\InlineCapture.pas)
    monitor-wait-not-in-loop                G3.3  coded  (tests\fixtures\v167\rcg3\MonitorWait.pas)
    raise-in-hash-or-tostring               G3.4  coded  (tests\fixtures\v167\rcg3\RaiseHash.pas)
    file-exists-toctou                      G3.5  .scm   (tests\lint\file-exists-toctou.pas, .expected directives)

  Checks per rule: (1) the fixture's FIRE lines (coded: `// FIRE <rule>` markers; .scm: the .expected directives) report and
  nothing else does -- the near-miss negatives are part of the fixture; (2) a plain lint reports 0 of it for a rule that
  ships OFF (positive control: the rule is what makes the difference) and exactly the FIRE lines for a rule ON by default; (3) overlap proof: on every FIRE line the NEAR rules named in the
  spec stay silent although they are enabled too; (4) `rules --json` lists the id with the spec category / severity and the default_enabled of $OnNow.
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
$Fix = "$Repo\tests\fixtures\v167\rcg3"
$Lint = "$Repo\tests\lint"
$Work = Join-Path $env:TEMP "drag-lint-v167-rcg3-$PID"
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

# ON by default since 1.67 (DEFAULTS167); the other four stay OFF
$OnNow = @('file-exists-toctou')
# rule -> fixture file, near rules (enabled in the overlap run, must stay silent on every FIRE line)
$Cases = @(
  @{ Id = 'dunitx-expected-exception-without-fail';  File = "$Fix\DunitxExpect.pas";  Cat = 'other';        Sev = 'warning'; Near = @('dunitx-test-without-assert', 'try-except-swallowed') },
  @{ Id = 'inline-declaration-captured-by-anonymous'; File = "$Fix\InlineCapture.pas"; Cat = 'bug-patterns'; Sev = 'warning'; Near = @('closure-captures-loop-local') },
  @{ Id = 'monitor-wait-not-in-loop';                File = "$Fix\MonitorWait.pas";    Cat = 'concurrency';  Sev = 'warning'; Min = 2; Near = @('wait-while-holding-lock') },
  @{ Id = 'raise-in-hash-or-tostring';               File = "$Fix\RaiseHash.pas";      Cat = 'bug-patterns'; Sev = 'warning'; Min = 2; Near = @('raise-in-destructor', 'raise-bare-exception') },
  @{ Id = 'file-exists-toctou';                      File = "$Lint\file-exists-toctou.pas"; Cat = 'security'; Sev = 'hint'; Min = 2; Near = @('stat-gated-destructive') }
)

foreach ($C in $Cases) {
  $id = $C.Id
  Write-Host "RULE $id" -ForegroundColor Cyan
  $file = $C.File
  $base = [IO.Path]::GetFileNameWithoutExtension($file)
  # wanted FIRE lines and wanted-silent lines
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
    foreach ($l in [IO.File]::ReadAllLines($file)) { $n++; if ($l -match "// FIRE $id\b") { $fire += $n } }
  }
  $cfg = Write-Cfg "$id.on.json" ('{ "enabled": ["' + $id + '"] }')
  $got = @(Get-Findings $file $cfg | Where-Object { $_.rule -eq $id } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
  foreach ($l in $fire) { Check "fires $base L$l" ($got -contains $l) }
  $extra = @($got | Where-Object { $fire -notcontains $_ })
  Check "$id silent elsewhere in $base ($($fire.Count) FIRE line(s))" ($extra.Count -eq 0) ("extra lines: " + ($extra -join ','))
  foreach ($l in $quiet) { Check "near-miss $base L$l silent" ($got -notcontains $l) }
  Check "$id has firing controls ($($fire.Count) >= $(if ($C.Min) { $C.Min } else { 1 }))" ($fire.Count -ge $(if ($C.Min) { $C.Min } else { 1 }))
  $plain = @(Get-Findings $file '' | Where-Object { $_.rule -eq $id })
  if ($OnNow -contains $id) {
    # ON by default since 1.67 (DEFAULTS167): no config, no --enable -- same lines as the opt-in run
    $pl = @($plain | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
    $pMiss = @($fire | Where-Object { $pl -notcontains $_ })
    $pExtra = @($pl | Where-Object { $fire -notcontains $_ })
    Check "$id ON by default (1.67 DEFAULTS167): a plain lint reports exactly the FIRE lines" (($fire.Count -gt 0) -and ($pMiss.Count -eq 0) -and ($pExtra.Count -eq 0)) ("missed: $($pMiss -join ',') extra: $($pExtra -join ',')")
  } else {
    Check "$id OFF by default: a plain lint reports 0" ($plain.Count -eq 0) ("(got $($plain.Count))")
  }
  # overlap proof: the near rules are enabled too and must be silent on every FIRE line
  $en = @($id) + @($C.Near)
  $ov = if ($C.OvCfg) { Write-Cfg "$id.ov.json" $C.OvCfg } else { Write-Cfg "$id.ov.json" ('{ "enabled": [' + (($en | ForEach-Object { '"' + $_ + '"' }) -join ', ') + '] }') }
  $all = @(Get-Findings $file $ov)
  foreach ($l in $fire) {
    $others = @($all | Where-Object { [int]$_.start_line -eq $l -and $_.rule -ne $id } | ForEach-Object { $_.rule } | Sort-Object -Unique)
    $near = @($others | Where-Object { $C.Near -contains $_ })
    Check "overlap $id L${l}: near rules silent (others: $(if ($others) { $others -join ',' } else { 'none' }))" ($near.Count -eq 0) ($near -join ',')
  }
}
Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($C in $Cases) {
  $row = @($cat.rules | Where-Object { $_.id -eq $C.Id })
  $wantOn = ($OnNow -contains $C.Id)
  Check "rules lists $($C.Id) ($($C.Cat), $($C.Sev), enabled=$($wantOn.ToString().ToLower()))" (($row.Count -eq 1) -and ($row[0].category -eq $C.Cat) -and ($row[0].default_severity -eq $C.Sev) -and ([bool]$row[0].default_enabled -eq $wantOn)) "($($row | ConvertTo-Json -Compress))"
}
if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (Test-Path -LiteralPath $Work) { [IO.Directory]::Delete($Work, $true) }
}