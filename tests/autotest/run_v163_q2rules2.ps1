# positive-control: replace-temp-with-query
# positive-control: primitive-obsession
# positive-control: derived-variable
<#
  run_v163_q2rules2.ps1 -- 1.63 lane Q2RULES2 (PLAN-163 N3):
    G-60  three smell rules replace-temp-with-query, primitive-obsession, derived-variable (hint, OFF)
    G-53  Halstead volume / difficulty / effort and the maintainability index in `metrics`
  on tests\fixtures\v163\q2rules2.

  RULES: a fixture line that must report carries "// FIRE <rule>"; every other line must stay silent.
    SmellPos.pas holds the positive controls, SmellNeg.pas the near misses (negative fixture). Each rule
    must fire on every FIRE line (an engine without the rule fails here), be silent elsewhere, stay
    silent in a plain lint-all (OFF by default) and be listed by `rules --json`.
  METRICS (opt-in --halstead): HalUnit.pas has two routines counted by hand (see the comments at M1 / M2); the run checks
    the routine rows, the unit roll-up (sum / mean / min), the text output and that a file gone from
    disk leaves its routines unmeasured (null, halstead_routines 0). M8-M10: without --halstead no row carries a
    Halstead member and the text keeps the 1.62 columns; with it every member is there.
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -WorkDir.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v163-q2rules2-$PID"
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\v163\q2rules2").Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $Src | Out-Null
Copy-Item "$Fix\*" $Src
$Db = Join-Path $WorkDir 'p.sqlite'
$Cfg = Join-Path $WorkDir 'cfg.json'
[IO.File]::WriteAllText($Cfg, '{}', [Text.Encoding]::ASCII)
& { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null

function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return @() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -ne 'library-rules-not-run' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Wanted([string]$Rule) {
  return ,@(Get-ChildItem $Src -Filter *.pas | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $Rule\b") { "{0}:{1} {2}" -f $f.Name, $n, $Rule } } })
}
function Compare-Rule([string]$Rule) {
  $want = Get-Wanted $Rule
  $got  = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--rule', $Rule)
  Check "$Rule has firing controls" ($want.Count -gt 0)
  foreach ($w in $want) { Check "fires $w" ($got -contains $w) }
  $extra = @($got | Where-Object { $want -notcontains $_ })
  Check "$Rule is silent elsewhere (SmellNeg near misses included)" ($extra.Count -eq 0) ($extra -join ', ')
}
$Rules = @('replace-temp-with-query', 'primitive-obsession', 'derived-variable')

Write-Host 'THE RULES (G-60)' -ForegroundColor Cyan
foreach ($r in $Rules) { Compare-Rule $r }

Write-Host 'ENABLE ALL THREE AT ONCE' -ForegroundColor Cyan
$want = @($Rules | ForEach-Object { Get-Wanted $_ } | ForEach-Object { $_ })
$gotAll = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg, '--enable', ($Rules -join ','))
$got  = @($gotAll | Where-Object { $_ -match ' (replace-temp-with-query|primitive-obsession|derived-variable)$' })
Check '--enable reports exactly the FIRE lines of the three rules' (($got.Count -eq $want.Count) -and (@($want | Where-Object { $got -notcontains $_ }).Count -eq 0)) "(want $($want.Count), got $($got.Count): $($got -join ', '))"

Write-Host 'DEFAULT OFF' -ForegroundColor Cyan
$all = Get-Found @('lint-all', '--db', $Db, '--config', $Cfg)
$leak = @($all | Where-Object { $_ -match ' (replace-temp-with-query|primitive-obsession|derived-variable)$' })
Check 'no smell rule fires without --rule / --enable (the plain run did report other rules)' (($leak.Count -eq 0) -and ($all.Count -gt 0)) ("($($all.Count) findings) " + ($leak -join ', '))

Write-Host 'THE CATALOG' -ForegroundColor Cyan
$cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
foreach ($r in $Rules) {
  $row = @($cat.rules | Where-Object { $_.id -eq $r })
  Check "rules lists $r as a refactoring hint, OFF by default" (($row.Count -eq 1) -and ($row[0].category -eq 'refactoring') -and ($row[0].default_severity -eq 'hint') -and (-not $row[0].default_enabled)) "($($row | ConvertTo-Json -Compress))"
}

Write-Host 'METRICS (G-53, opt-in --halstead since lane METRICS-PERF)' -ForegroundColor Cyan
$raw = & { $ErrorActionPreference = 'Continue'; & $Exe metrics --db $Db --json --halstead 2>$null }
$m = $null; try { $m = (($raw | Where-Object { $_ -is [string] }) -join "`n") | ConvertFrom-Json -NoEnumerate } catch { $m = $null }
Check 'metrics --json answers' ($null -ne $m)
function Near($a, $b, $tol = 0.011) { return ($null -ne $a) -and ([math]::Abs([double]$a - [double]$b) -le $tol) }
function MaintIdx($v, $cc, $loc) { return [math]::Max([double]0, (171 - 5.2 * [math]::Log([math]::Max([double]$v, [double]1)) - 0.23 * $cc - 16.2 * [math]::Log([math]::Max([double]$loc, [double]1))) * 100 / 171) }
if ($null -ne $m) {
  # M1 Add: begin Result := A + B ; end -> operators begin := + ; end (n1 5, N1 5), operands Result A B (n2 3, N2 3)
  #    V = 8 * log2(8) = 24, D = 5/2 * 3/3 = 2.5, E = 60
  $add = @($m.routines | Where-Object { $_.name -eq 'HalUnit.Add' }) | Select-Object -First 1
  Check 'M1 Add: halstead_routines 1, volume 24, difficulty 2.5, effort 60 (positive control: not null)' (($null -ne $add) -and ($add.halstead_routines -eq 1) -and (Near $add.halstead_volume 24) -and (Near $add.halstead_difficulty 2.5) -and (Near $add.halstead_effort 60)) "($($add | ConvertTo-Json -Compress))"
  # M2 Twice: begin if X > 0 then Result := X * 2 else Result := 0 ; end
  #    operators begin if > then := * else := ; end (n1 9, N1 10), operands X 0 Result X 2 Result 0 (n2 4, N2 7)
  #    V = 17 * log2(13), D = 9/2 * 7/4 = 7.875, E = D * V
  $tw = @($m.routines | Where-Object { $_.name -eq 'HalUnit.Twice' }) | Select-Object -First 1
  $vt = 17 * [math]::Log(13, 2)
  Check 'M2 Twice: volume 17*log2(13), difficulty 7.875, effort D*V' (($null -ne $tw) -and (Near $tw.halstead_volume $vt) -and (Near $tw.halstead_difficulty 7.875 0.006) -and (Near $tw.halstead_effort (7.875 * $vt) 0.02)) "($($tw | ConvertTo-Json -Compress))"
  $ok = ($null -ne $add) -and ($null -ne $tw) -and (Near $add.maintainability (MaintIdx 24 $add.cyclomatic $add.body_loc)) -and (Near $tw.maintainability (MaintIdx $vt $tw.cyclomatic $tw.body_loc)) -and ($add.maintainability -gt 0) -and ($add.maintainability -le 100) -and ($tw.cyclomatic -gt $add.cyclomatic)
  Check 'M3 maintainability = max(0, (171 - 5.2 ln V - 0.23 CC - 16.2 ln LOC) * 100 / 171), in 0..100' $ok "(add $($add.maintainability) cc $($add.cyclomatic) loc $($add.body_loc); twice $($tw.maintainability) cc $($tw.cyclomatic) loc $($tw.body_loc))"
  $unit = @($m.units | Where-Object { $_.name -eq 'HalUnit' }) | Select-Object -First 1
  $ok = ($null -ne $unit) -and ($unit.halstead_routines -eq 2) -and (Near $unit.halstead_volume ($add.halstead_volume + $tw.halstead_volume) 0.02) -and
    (Near $unit.halstead_difficulty ([math]::Max($add.halstead_difficulty, $tw.halstead_difficulty))) -and
    (Near $unit.maintainability (($add.maintainability + $tw.maintainability) / 2) 0.02) -and
    (Near $unit.maintainability_min ([math]::Min($add.maintainability, $tw.maintainability)))
  Check 'M4 unit row: volume sum, difficulty max, maintainability mean, maintainability_min lowest' $ok "($($unit | ConvertTo-Json -Compress))"
  $measured = @($m.routines | Where-Object { $_.halstead_routines -eq 1 }).Count
  Check 'M5 total row counts every measured routine' (($m.total.halstead_routines -eq $measured) -and ($measured -ge 2)) "(total $($m.total.halstead_routines), routines measured $measured)"
}
$txt = (& { $ErrorActionPreference = 'Continue'; & $Exe metrics --db $Db --top 0 --halstead 2>$null } | Out-String)
Check 'M6 text: the maintainability line and the mi column' (($txt -match 'maintainability index \(0\.\.100\): mean \d+\.\d, lowest \d+\.\d over \d+ measured routine') -and ($txt -match 'fan_out\s+mi\s+name')) ''
# M8 / M9 (lane METRICS-PERF): Halstead is OPT-IN. Without --halstead the JSON rows carry no halstead_* /
# maintainability member at all and the text has neither the mi column nor the maintainability line (the 1.62
# shape); the --halstead run above (M1-M6) is the positive control that the same build does measure.
$HalKeys = @('halstead_routines', 'halstead_volume', 'halstead_difficulty', 'halstead_effort', 'maintainability', 'maintainability_min')
$raw = & { $ErrorActionPreference = 'Continue'; & $Exe metrics --db $Db --json 2>$null }
$m0 = $null; try { $m0 = (($raw | Where-Object { $_ -is [string] }) -join "`n") | ConvertFrom-Json -NoEnumerate } catch { $m0 = $null }
$rows0 = if ($null -ne $m0) { @($m0.total) + @($m0.units) + @($m0.routines) + @($m0.folders) + @($m0.classes) | Where-Object { $null -ne $_ } } else { @() }
$leak = @($rows0 | Where-Object { $r = $_; @($HalKeys | Where-Object { $r.PSObject.Properties.Name -contains $_ }).Count -gt 0 }).Count
$addPlain = @($rows0 | Where-Object { $_.name -eq 'HalUnit.Add' }) | Select-Object -First 1
Check 'M8 default --json: no halstead_* / maintainability member on any row (rows present, Add row present)' (($rows0.Count -ge 3) -and ($null -ne $addPlain) -and ($leak -eq 0)) "(rows $($rows0.Count), rows with a Halstead member $leak)"
$txt0 = (& { $ErrorActionPreference = 'Continue'; & $Exe metrics --db $Db --top 0 2>$null } | Out-String)
Check 'M9 default text: fan_out is the last number column, no maintainability line' (($txt0 -match 'fan_out\s+name') -and ($txt0 -notmatch 'maintainability index') -and ($txt0 -notmatch 'fan_out\s+mi\s')) ''
$rawH = & { $ErrorActionPreference = 'Continue'; & $Exe metrics --db $Db --json --halstead --level unit 2>$null }
$mH = $null; try { $mH = (($rawH | Where-Object { $_ -is [string] }) -join "`n") | ConvertFrom-Json -NoEnumerate } catch { $mH = $null }
$unitH = if ($null -ne $mH) { @($mH.units | Where-Object { $_.name -eq 'HalUnit' }) | Select-Object -First 1 } else { $null }
$allKeys = ($null -ne $unitH) -and (@($HalKeys | Where-Object { $unitH.PSObject.Properties.Name -contains $_ }).Count -eq $HalKeys.Count) -and (@($HalKeys | Where-Object { $mH.total.PSObject.Properties.Name -contains $_ }).Count -eq $HalKeys.Count)
Check 'M10 --halstead --level unit: every Halstead member on the unit and total rows, unit measured' ($allKeys -and ($unitH.halstead_routines -eq 2)) "($($unitH | ConvertTo-Json -Compress))"
[IO.File]::Delete((Join-Path $Src 'HalUnit.pas'))
$raw = & { $ErrorActionPreference = 'Continue'; & $Exe metrics --db $Db --json --halstead 2>$null }
$m2 = $null; try { $m2 = (($raw | Where-Object { $_ -is [string] }) -join "`n") | ConvertFrom-Json -NoEnumerate } catch { $m2 = $null }
$gone = if ($null -ne $m2) { @($m2.routines | Where-Object { $_.name -eq 'HalUnit.Add' }) | Select-Object -First 1 } else { $null }
Check 'M7 a file gone from disk leaves its routines unmeasured (null, halstead_routines 0)' (($null -ne $gone) -and ($gone.halstead_routines -eq 0) -and ($null -eq $gone.halstead_volume) -and ($null -eq $gone.maintainability)) "($($gone | ConvertTo-Json -Compress))"

if ($script:Failed) { Write-Host ("FAIL ({0} checks)" -f $script:Checks) -ForegroundColor Red; exit 1 }
Write-Host ("PASS ({0} checks)" -f $script:Checks) -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v163-q2rules2-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
