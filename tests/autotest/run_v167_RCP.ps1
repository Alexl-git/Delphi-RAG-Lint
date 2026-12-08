# positive-control: type-name-suffix
# positive-control: inline-declaration-explicit-type
# positive-control: explicit-bitwise-not
# positive-control: cast-before-free
<#
  run_v167_RCP.ps1 -- lane RC-P (1.67, PLAN-RULES-167 Part 3 PRO-GAPS): four .scm rules, every one OFF by default.
    type-name-suffix (naming), inline-declaration-explicit-type (structure), explicit-bitwise-not and
    cast-before-free (bug-patterns).
  Fixtures tests\lint\<id>.pas (+ .expected / .config.json, so run_lint_tests.ps1 and the DLTester lint area run them
  too). A fixture line that must report carries "// FIRE" ("// FIRE-DB": only with an index, step E); EVERY
  other line must stay silent for that rule.
  Per rule, on a scratch copy of the fixture (deleted on exit):
    A  `rules --json` lists the rule with default_enabled=false (every 1.67 rule ships OFF)
    B  with the fixture's .config.json (enables the rule): the rule reports exactly the FIRE lines
    C  positive control: without the config / --enable the rule reports nothing (it is OFF)
    D  overlap (PLAN-RULES-167 K1): with every shipped id enabled, the named near rules report nothing on a FIRE line
    E  cast-before-free only (STEP-0, project-wide near rules): the fixture copy indexed into a scratch DB; lint-all with
       redundant-cast, unsafe-typecast-without-is and upcast-then-downcast enabled reports none of them on a FIRE line
  Parameters: -Exe <engine> (default src\cli\Win64\Debug\drag-lint.exe), -RulesDir <rules dir> (default the repo's
  rules\; the engine reads it through --rules-dir, nothing is copied next to the exe), -Only <rule id>.
  Exit 0 only when every check passed.
#>
[CmdletBinding()]
param(
  [string]$Exe      = '',
  [string]$RulesDir = '',
  [string]$Only     = ''
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $RulesDir) { $RulesDir = "$PSScriptRoot\..\..\rules" }
$ErrorActionPreference = 'Continue'
$script:Failed = $false
$script:Checks = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $script:Checks++
  if ($Ok) { Write-Host "  ok   $Name" } else { $script:Failed = $true; Write-Host "  FAIL $Name $Detail" -ForegroundColor Red }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
if (-not (Test-Path $RulesDir)) { Write-Host "FATAL: rules dir not found: $RulesDir" -ForegroundColor Red; exit 2 }
$Exe      = (Resolve-Path $Exe).Path
$RulesDir = (Resolve-Path $RulesDir).Path
$Lint     = (Resolve-Path "$PSScriptRoot\..\lint").Path
$Tmp      = Join-Path $env:TEMP ('v167rcp_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null

# rule id -> near rules whose silence on a FIRE line is the overlap proof (K1)
$Near = [ordered]@{
  'type-name-suffix'                 = @('type-name-prefix')
  'inline-declaration-explicit-type' = @()
  'explicit-bitwise-not'             = @()
  'cast-before-free'                 = @('redundant-cast', 'unsafe-typecast-without-is', 'upcast-then-downcast')
}
$Rules = @($Near.Keys)
if ($Only) { $Rules = @($Rules | Where-Object { $_ -eq $Only }) }

function Get-Findings([string[]]$Argv) {
  # lint --json is a bare ARRAY of findings; the line is start_line
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null } | Out-String
  $i = $raw.IndexOf('['); if ($i -lt 0) { return ,@() }
  try { return ,@($raw.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return ,@() }
}
# returns the line array itself: assign it before piping (`return ,@()` piped straight on is ONE object)
function Lines-Of($Findings, [string]$Rule) {
  return ,@($Findings | Where-Object { $_.rule -eq $Rule } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)
}
# "// FIRE" = reports in plain lint and in lint-all; "// FIRE-DB" = reports only with an index (lint-all: a field's type)
function Fire-Lines([string]$Path, [switch]$WithDb) {
  $rx = if ($WithDb) { '//\s*FIRE(-DB)?\b' } else { '//\s*FIRE(?!-)\b' }
  $n = 0; $out = @()
  foreach ($l in [IO.File]::ReadAllLines($Path)) { $n++; if ($l -match $rx) { $out += $n } }
  return ,$out
}

try {
  $cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json --rules-dir $RulesDir 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
  $catRows = if ($cat.rules) { @($cat.rules) } else { @($cat) }
  $AllIds = (@($catRows | ForEach-Object { $_.id }) | Where-Object { $_ }) -join ','

  foreach ($Rule in $Rules) {
    Write-Host "RULE $Rule" -ForegroundColor Cyan
    $src = Join-Path $Lint "$Rule.pas"
    $cfg = Join-Path $Lint "$Rule.config.json"
    $d = Join-Path $Tmp $Rule
    [IO.Directory]::CreateDirectory($d) | Out-Null
    $pas = Join-Path $d "$Rule.pas"
    Copy-Item $src $pas
    $want = Fire-Lines $pas

    $row = @($catRows | Where-Object { $_.id -eq $Rule })
    Check "$Rule A rules --json lists it, default_enabled=false" (($row.Count -eq 1) -and (-not [bool]$row[0].default_enabled)) ($row | ConvertTo-Json -Compress -Depth 2)

    $got = Lines-Of (Get-Findings @('lint', $pas, '--rules-dir', $RulesDir, '--config', $cfg)) $Rule
    Check "$Rule B fixture has FIRE lines" ($want.Count -gt 0)
    Check "$Rule B reports exactly the FIRE lines ($($want -join ','))" ((($got -join ',')) -eq (($want -join ','))) "got: $($got -join ',')"

    $off = Lines-Of (Get-Findings @('lint', $pas, '--rules-dir', $RulesDir)) $Rule
    Check "$Rule C OFF by default: nothing without --enable" ($off.Count -eq 0) "got: $($off -join ',')"

    if ($Near[$Rule].Count -gt 0) {
      $all = Get-Findings @('lint', $pas, '--rules-dir', $RulesDir, '--enable', $AllIds)
      foreach ($nr in $Near[$Rule]) {
        $nl = Lines-Of $all $nr
        $hit = @($nl | Where-Object { $want -contains $_ })
        Check "$Rule D near rule $nr silent on every FIRE line (all ids enabled)" ($hit.Count -eq 0) "fires on: $($hit -join ',')"
      }
      $others = @($all | Where-Object { ($want -contains [int]$_.start_line) -and ($_.rule -ne $Rule) } | ForEach-Object { "$($_.rule):$($_.start_line)" } | Sort-Object -Unique)
      Write-Host ("       (other rules on FIRE lines: " + $(if ($others.Count) { $others -join ', ' } else { 'none' }) + ')')
    }

    if ($Rule -eq 'cast-before-free') {
      $db = Join-Path $d 'p.sqlite'
      & { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $db --library-db none *> (Join-Path $d 'index.log') }
      Check "$Rule E fixture copy indexed (exit $LASTEXITCODE)" (($LASTEXITCODE -eq 0) -and (Test-Path $db))
      $nr = $Near[$Rule] -join ','
      $la = Get-Findings @('lint-all', '--db', $db, '--rules-dir', $RulesDir, '--enable', "$nr,$Rule")
      foreach ($r in $Near[$Rule]) {
        $nl = Lines-Of $la $r
        $hit = @($nl | Where-Object { $want -contains $_ })
        Check "$Rule E STEP-0 lint-all: $r silent on every FIRE line" ($hit.Count -eq 0) "fires on: $($hit -join ',')"
      }
      $wantDb = Fire-Lines $pas -WithDb
      $mine = Lines-Of $la $Rule
      Check "$Rule E lint-all reports the FIRE and FIRE-DB lines ($($wantDb -join ','))" (($mine -join ',') -eq ($wantDb -join ',')) "got: $($mine -join ',')"
    }
  }
}
finally {
  if (Test-Path $Tmp) { try { [IO.Directory]::Delete($Tmp, $true) } catch { Write-Host "note: could not delete $Tmp" } }
}
Write-Host ''
if ($script:Failed) { Write-Host "run_v167_RCP: FAIL ($script:Checks checks)" -ForegroundColor Red; exit 1 }
Write-Host "run_v167_RCP: PASS ($script:Checks checks)" -ForegroundColor Green
exit 0