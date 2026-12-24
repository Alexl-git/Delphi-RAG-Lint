<#
  run_stage_engine_scope_guard.ps1 -- STAGE-UNKARG, STAGESCOPE26.
  build\stage-engine.ps1 splats $StandDownScope into the engine's stand-down verb. An unwrapped
  one-element `if` result is a scalar string, and splatting a string passes it character by
  character: the engine saw "-" ("Unknown argument: -"). This guard evaluates the real
  assignment line and checks it always names the TARGET FOLDER (--exe-dir <folder>, 2.6: a deploy
  must not stop engines that run elsewhere), plus --db <file> when a db is given; the positive
  controls evaluate the retired forms and must fail.
#>
$ErrorActionPreference = 'Stop'
$fail = 0
function Check([string]$n, [bool]$ok, [string]$d = '') { if ($ok) { Write-Host "PASS $n" } else { Write-Host "FAIL $n $d"; $script:fail++ } }
function Get-SplatArgs([string]$line, [string]$db = '') {
  $StandDownDb = $db
  $Target = 'C:\some folder\bin\drag-lint.exe'
  Invoke-Expression $line
  $got = & { $args } @StandDownScope
  return ,@($got)
}
function Test-Scoped($a) { ($a.Count -ge 2) -and ($a[0] -eq '--exe-dir') -and ($a[1] -eq 'C:\some folder\bin') }
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\..\build\stage-engine.ps1')
$line = @($src | Where-Object { $_ -match '^\$StandDownScope\s*=' })
Check 'one assignment line' ($line.Count -eq 1) "found $($line.Count)"
$a = Get-SplatArgs $line[0]
Check 'default scope is the target folder' (($a.Count -eq 2) -and (Test-Scoped $a)) ($a -join '|')
$c = Get-SplatArgs $line[0] 'X.sqlite'
Check 'with a db the scope is the target folder and --db <file>' (($c.Count -eq 4) -and (Test-Scoped $c) -and ($c[2] -eq '--db') -and ($c[3] -eq 'X.sqlite')) ($c -join '|')
$old = '$StandDownScope = if ($StandDownDb) { @(''--db'', $StandDownDb) } else { @(''--all'') }'
$b = Get-SplatArgs $old
Check 'POSITIVE CONTROL: retired form splats char by char' ($b.Count -gt 1) ($b -join '|')
$d = Get-SplatArgs '$StandDownScope = @(if ($StandDownDb) { ''--db''; $StandDownDb } else { @() })'
Check 'POSITIVE CONTROL: the retired unscoped default is caught' (-not (Test-Scoped $d)) ($d -join '|')
if ($fail) { exit 1 }
