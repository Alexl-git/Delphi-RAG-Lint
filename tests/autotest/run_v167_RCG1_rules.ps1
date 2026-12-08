# positive-control: class-too-large
# dl:serial: re-stages <exeDir>\rules (the catalogue every other runner reads); under -Jobs it raced readers (guard run_battery_jobs_guard)
# positive-control: routine-nesting-depth
# positive-control: ctor-dtor-name
# positive-control: dpr-declares-routine
# positive-control: grouped-declaration
# positive-control: legacy-object-type
# positive-control: type-alias-not-distinct
<#
  run_v167_RCG1_rules.ps1 -- 1.67 lane RC-G1 (PLAN-RULES-167 P2.1, G1.1-G1.7): seven rules; class-too-large, routine-nesting-depth, ctor-dtor-name and
  dpr-declares-routine are ON by default since 1.67 (DEFAULTS167, $OnNow below), the other three stay OFF.

    class-too-large          G1.1  coded  (tests\fixtures\v167\rcg1\ClassSize.pas, threshold 60 by config)
    routine-nesting-depth    G1.6  coded  (tests\fixtures\v167\rcg1\Nesting.pas)
    ctor-dtor-name           G1.2  .scm   (tests\lint\ctor-dtor-name.pas)
    dpr-declares-routine     G1.3  .scm   (tests\lint\dpr-declares-routine*.dpr)
    grouped-declaration      G1.4  .scm   (tests\lint\grouped-declaration.pas)
    legacy-object-type       G1.5  .scm   (tests\lint\legacy-object-type.pas)
    type-alias-not-distinct  G1.7  .scm   (tests\lint\type-alias-not-distinct.pas)

  Checks per rule: (1) the fixture's FIRE lines (coded: `// FIRE <rule>` markers; .scm: the .expected directives) report and
  nothing else does -- the near-miss negatives are part of the fixture; (2) a plain lint reports 0 of it for a rule that
  ships OFF (positive control: the rule is what makes the difference) and exactly the FIRE lines for a rule ON by default
  (class-too-large: with only its threshold 60 configured -- its shipped threshold 1500 is above the fixture, so the plain
  run at the default threshold reports 0); (3) overlap proof: on every FIRE line the NEAR rules named in the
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
$Fix = "$Repo\tests\fixtures\v167\rcg1"
$Lint = "$Repo\tests\lint"
$Work = Join-Path $env:TEMP "drag-lint-v167-rcg1-$PID"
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

# ON by default since 1.67 (DEFAULTS167); grouped-declaration, legacy-object-type, type-alias-not-distinct stay OFF
$OnNow = @('class-too-large', 'routine-nesting-depth', 'ctor-dtor-name', 'dpr-declares-routine')
# rule -> fixture file, config, near rules (enabled in the overlap run, must stay silent on every FIRE line)
$Cases = @(
  @{ Id = 'class-too-large';         File = "$Fix\ClassSize.pas";  Cfg = "$Fix\ClassSize.config.json"; Cat = 'complexity'; Sev = 'info'; Min = 2
     Thr = '{ "thresholds": { "class-too-large": 60 } }'
     Near = @('god-class', 'method-too-long', 'unit-too-large', 'too-many-children', 'high-response');
     OvCfg = '{ "enabled": ["class-too-large", "god-class", "method-too-long", "unit-too-large", "too-many-children", "high-response"], "thresholds": { "class-too-large": 60 } }' },
  @{ Id = 'routine-nesting-depth';   File = "$Fix\Nesting.pas";    Cfg = "$Fix\Nesting.config.json";   Cat = 'complexity'; Sev = 'info'; Min = 2
     Near = @('deep-nesting', 'address-of-nested-routine');
     OvCfg = '{ "enabled": ["routine-nesting-depth", "deep-nesting", "address-of-nested-routine"] }' },
  @{ Id = 'ctor-dtor-name';          File = "$Lint\ctor-dtor-name.pas";          Cat = 'naming';    Sev = 'info'; Near = @('method-pascalcase') },
  @{ Id = 'grouped-declaration';     File = "$Lint\grouped-declaration.pas";     Cat = 'structure'; Sev = 'hint'; Near = @() },
  @{ Id = 'legacy-object-type';      File = "$Lint\legacy-object-type.pas";      Cat = 'modernize'; Sev = 'hint'; Near = @() },
  @{ Id = 'type-alias-not-distinct'; File = "$Lint\type-alias-not-distinct.pas"; Cat = 'structure'; Sev = 'hint'; Near = @() },
  @{ Id = 'dpr-declares-routine';    File = "$Lint\dpr-declares-routine.dpr";    Cat = 'structure'; Sev = 'hint'; Near = @('empty-procedure-body', 'mutable-global-variable-NOTHERE') }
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
  $cfg = if ($C.Cfg) { $C.Cfg } else { [IO.Path]::ChangeExtension($file, '.config.json') }
  $got = @(Get-Findings $file $cfg | Where-Object { $_.rule -eq $id } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
  foreach ($l in $fire) { Check "fires $base L$l" ($got -contains $l) }
  $extra = @($got | Where-Object { $fire -notcontains $_ })
  Check "$id silent elsewhere in $base ($($fire.Count) FIRE line(s))" ($extra.Count -eq 0) ("extra lines: " + ($extra -join ','))
  foreach ($l in $quiet) { Check "near-miss $base L$l silent" ($got -notcontains $l) }
  Check "$id has firing controls ($($fire.Count) >= $(if ($C.Min) { $C.Min } else { 1 }))" ($fire.Count -ge $(if ($C.Min) { $C.Min } else { 1 }))
  $plain = @(Get-Findings $file '' | Where-Object { $_.rule -eq $id })
  if ($OnNow -contains $id) {
    # ON by default since 1.67 (DEFAULTS167): no --enable, no enabled[] -- same lines as the opt-in run
    $pcfg = ''
    if ($C.Thr) { $pcfg = Write-Cfg "$id.thr.json" $C.Thr }
    $pl = @(Get-Findings $file $pcfg | Where-Object { $_.rule -eq $id } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
    $pMiss = @($fire | Where-Object { $pl -notcontains $_ })
    $pExtra = @($pl | Where-Object { $fire -notcontains $_ })
    Check "$id ON by default (1.67 DEFAULTS167): a plain lint reports exactly the FIRE lines" (($fire.Count -gt 0) -and ($pMiss.Count -eq 0) -and ($pExtra.Count -eq 0)) ("missed: $($pMiss -join ',') extra: $($pExtra -join ',')")
    if ($C.Thr) { Check "$id plain lint at the shipped threshold reports 0 (the fixture is below it)" ($plain.Count -eq 0) ("(got $($plain.Count))") }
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
# a library root stays silent for dpr-declares-routine (near-miss, G1.3)
$libCfg = Write-Cfg 'lib.json' '{ "enabled": ["dpr-declares-routine"] }'
$lib = @(Get-Findings "$Lint\dpr-declares-routine-library.dpr" $libCfg | Where-Object { $_.rule -eq 'dpr-declares-routine' })
Check 'library root exporting a routine: dpr-declares-routine silent' ($lib.Count -eq 0) "(got $($lib.Count))"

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