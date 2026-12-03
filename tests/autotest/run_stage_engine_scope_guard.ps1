<#
  run_stage_engine_scope_guard.ps1 -- STAGE-UNKARG.
  build\stage-engine.ps1 splats $StandDownScope into the engine's stand-down verb. An unwrapped
  one-element `if` result is a scalar string, and splatting a string passes it character by
  character: the engine saw "-" ("Unknown argument: -"). This guard evaluates the real
  assignment line with the default scope and checks it splats as NO argument (since 1.64 the engine
  refuses stop-now --all: no --db already means every engine of the user) and as exactly
  --db <file> when a db is given; the positive controls evaluate the retired forms and must fail.
#>
$ErrorActionPreference = 'Stop'
$fail = 0
function Check([string]$n, [bool]$ok, [string]$d = '') { if ($ok) { Write-Host "PASS $n" } else { Write-Host "FAIL $n $d"; $script:fail++ } }
function Get-SplatArgs([string]$line, [string]$db = '') {
  $StandDownDb = $db
  Invoke-Expression $line
  $got = & { $args } @StandDownScope
  return ,@($got)
}
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\..\build\stage-engine.ps1')
$line = @($src | Where-Object { $_ -match '^\$StandDownScope\s*=' })
Check 'one assignment line' ($line.Count -eq 1) "found $($line.Count)"
$a = Get-SplatArgs $line[0]
Check 'default scope splats as NO argument (no --all: refused by the 1.64 engine)' ($a.Count -eq 0) ($a -join '|')
$c = Get-SplatArgs $line[0] 'X.sqlite'
Check 'with a db the scope is --db <file>' (($c.Count -eq 2) -and ($c[0] -eq '--db') -and ($c[1] -eq 'X.sqlite')) ($c -join '|')
$old = '$StandDownScope = if ($StandDownDb) { @(''--db'', $StandDownDb) } else { @(''--all'') }'
$b = Get-SplatArgs $old
Check 'POSITIVE CONTROL: retired form splats char by char' ($b.Count -gt 1) ($b -join '|')
$d = Get-SplatArgs '$StandDownScope = @(if ($StandDownDb) { ''--db''; $StandDownDb } else { ''--all'' })'
Check 'POSITIVE CONTROL: the retired --all default is caught' (-not (($d.Count -eq 0))) ($d -join '|')
if ($fail) { exit 1 }
