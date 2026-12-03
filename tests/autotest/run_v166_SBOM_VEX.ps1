<#
  run_v166_SBOM_VEX.ps1 -- 1.66 lane SBOM-VEX (PLAN-165-166-FINAL row SBOM-VEX): `sbom --vex` states
  not_affected / code_not_reachable from the CALL GRAPH, not only from the absence of a name reference.

  Before 1.66 any reference by name in the closure made a vulnerable routine in_triage. Now each reference is
  followed back through its enclosing routine: a reference inside a library routine that nothing in the project
  reaches (transitively) does not count. Conservative: a reference counts as reachable when it is in project
  code, outside any routine (unit-level const table, exports clause), in an initialization / finalization section
  or any other non-routine owner, or inside a routine that is published (RTTI / form file) or reached by a
  dispatch no name shows (virtual / override / dynamic / message, destructor, class operator, interface).

  FIXTURE tests\fixtures\sbom-vex-reach: proj\app (ReachApp.dproj; ReachMain calls DeepLib.LiveEntry) and
  libs\Deep (DeepLib = the vulnerable library, every case named in its header comment). Never compiled.
  RED on the base (lane/v165-finish e7989d7a1): 01 / 02 / 03 read in_triage (one reference each).

  POSITIVE CONTROL P1: the same project with ReachMain also calling DeadHelper and Dead2 flips 01 and 02 to
  in_triage with the ReachMain call site named; 03 (the cycle) stays not_affected.
  REACHABLE NEGATIVES: 04 (a three-step chain from project code), 05 published, 06 virtual, 07 initialization,
  08 unit-level const table, 09 exports clause -- all in_triage, the reason named.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v166-sbomvex-$PID",
  [string]$Schema  = ''
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $Schema) { $Schema = "$PSScriptRoot\..\fixtures\sbom\schema" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Pass = 0
$script:Fail = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if ($ok) { $script:Pass++ } else { $script:Fail++; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\sbom-vex-reach").Path
[void](New-Item -ItemType Directory -Force $WorkDir)
$ProjDb  = Join-Path $WorkDir 'proj.sqlite'
$LibDb   = Join-Path $WorkDir 'lib.sqlite'
$ErrFile = Join-Path $WorkDir 'stderr.txt'
$Dproj   = Join-Path $Fix 'proj\app\ReachApp.dproj'
$Vex     = Join-Path $Fix 'vex.json'

function Run([string[]]$a) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>$ErrFile } | Out-String
  $code = $LASTEXITCODE
  $err = if (Test-Path $ErrFile) { [IO.File]::ReadAllText($ErrFile) } else { '' }
  [pscustomobject]@{ Code = $code; Out = $out; Err = $err }
}
function Doc($r) {
  $j = $null
  try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  $j
}
function Vuln($j, $id) { @($j.vulnerabilities) | Where-Object { $_.id -eq $id } }
function State($j, $id) { $v = Vuln $j $id; if ($v) { "$($v.analysis.state)/$($v.analysis.justification)" } else { '<none>' } }
function Detail($j, $id) { "$((Vuln $j $id).analysis.detail)" }
function SbomArgs([string]$dproj, [string]$db, [string[]]$more) { @('sbom', '--project', $dproj, '--db', $db, '--library-db', $LibDb) + $more }

$bundle = $null
if ((Get-Command Test-Json -ErrorAction SilentlyContinue) -and ($PSVersionTable.PSVersion.Major -ge 7)) {
  $bundle = Join-Path $WorkDir 'bom-1.6.bundled.schema.json'
  $spdx = [IO.File]::ReadAllText((Join-Path $Schema 'spdx.schema.json')) | ConvertFrom-Json | ForEach-Object { $_ }
  $enum = '"type": "string", "enum": ' + (ConvertTo-Json @($spdx.enum) -Compress)
  $text = [IO.File]::ReadAllText((Join-Path $Schema 'bom-1.6.schema.json'))
  $text = $text.Replace('"$ref": "spdx.schema.json"', $enum).Replace('"$ref": "jsf-0.82.schema.json#/definitions/signature"', '"type": "object"')
  [IO.File]::WriteAllText($bundle, $text)
}

Write-Host '-- setup: index the project and the library fixture into scratch indexes' -ForegroundColor Cyan
$r = Run @('index', (Join-Path $Fix 'proj'), '--db', $ProjDb)
Check 'setup: project fixture indexed' ($r.Code -eq 0) "exit $($r.Code)"
$r = Run @('index', (Join-Path $Fix 'libs'), '--db', $LibDb)
Check 'setup: library fixture indexed' ($r.Code -eq 0) "exit $($r.Code)"

Write-Host '-- V: --vex verdicts from the call graph' -ForegroundColor Cyan
$r = Run (SbomArgs $Dproj $ProjDb @('--vex', $Vex))
Check 'V exit 0' ($r.Code -eq 0) "exit $($r.Code) $($r.Err)"
$j = Doc $r
Check 'V stdout parses as JSON' ($null -ne $j)
if ($j) {
  if ($bundle) {
    $ok = $false
    try { $ok = Test-Json -Json $r.Out -SchemaFile $bundle -ErrorAction Stop } catch { Write-Host "    schema: $_" }
    Check 'V SCHEMA valid against the vendored CycloneDX 1.6 schema' $ok
  }
  Check 'V one vulnerabilities entry per input row (9)' (@($j.vulnerabilities).Count -eq 9) "$(@($j.vulnerabilities).Count)"
  foreach ($d in @(@('CVE-REACH-01', 'VulnDead, called only by DeadHelper which nothing calls', 'DeadHelper'),
                   @('CVE-REACH-02', 'VulnDeep, Dead2 -> Dead1 -> VulnDeep, nothing calls Dead2', 'Dead1'),
                   @('CVE-REACH-03', 'VulnCyc, called inside a cycle nothing outside enters', 'CycA'))) {
    Check "V $($d[0]) $($d[1]): not_affected/code_not_reachable, the dead caller named" (((State $j $d[0]) -eq 'not_affected/code_not_reachable') -and ((Detail $j $d[0]) -match $d[2])) "$(State $j $d[0]) $(Detail $j $d[0])"
  }
  Check 'V CVE-REACH-04 VulnLive, ReachMain -> LiveEntry -> Mid -> VulnLive: in_triage, the chain and the project site named' (((State $j 'CVE-REACH-04') -eq 'in_triage/') -and ((Detail $j 'CVE-REACH-04') -match 'Mid') -and ((Detail $j 'CVE-REACH-04') -match 'LiveEntry') -and ((Detail $j 'CVE-REACH-04') -match 'ReachMain\.pas:\d+')) "$(State $j 'CVE-REACH-04') $(Detail $j 'CVE-REACH-04')"
  foreach ($d in @(@('CVE-REACH-05', 'VulnPub, called by a published method', 'published'),
                   @('CVE-REACH-06', 'VulnVirt, called by a virtual method', 'virtual'),
                   @('CVE-REACH-07', 'VulnInit, called by the initialization section', 'initialization'),
                   @('CVE-REACH-08', 'VulnPtr, named in a unit-level const table', 'outside any routine'),
                   @('CVE-REACH-09', 'VulnExp, named in an exports clause', 'outside any routine'))) {
    Check "V $($d[0]) $($d[1]): in_triage, says $($d[2])" (((State $j $d[0]) -eq 'in_triage/') -and ((Detail $j $d[0]) -match $d[2])) "$(State $j $d[0]) $(Detail $j $d[0])"
  }
  $never = @($j.vulnerabilities | Where-Object { $_.analysis.state -notin @('not_affected', 'in_triage') })
  Check 'V no verdict other than not_affected / in_triage is ever written' ($never.Count -eq 0)
  Check 'V no build-machine path in the document' ($r.Out -notmatch [regex]::Escape($Fix.Replace('\', '\\')))
}

Write-Host '-- P1: positive control -- project code calling DeadHelper and Dead2 makes 01 / 02 reachable' -ForegroundColor Cyan
$P1 = Join-Path $WorkDir 'p1'
[void](New-Item -ItemType Directory -Force (Join-Path $P1 'proj\app'))
foreach ($f in 'ReachApp.dproj', 'ReachApp.dpr', 'ReachMain.pas') { Copy-Item (Join-Path $Fix "proj\app\$f") (Join-Path $P1 "proj\app\$f") }
$am = Join-Path $P1 'proj\app\ReachMain.pas'
[IO.File]::WriteAllText($am, [IO.File]::ReadAllText($am).Replace("  LiveEntry;`r`n", "  LiveEntry;`r`n  DeadHelper;`r`n  Dead2;`r`n"))
Check 'P1 setup: ReachMain now calls DeadHelper and Dead2' ([IO.File]::ReadAllText($am) -match 'Dead2;')
$P1Db = Join-Path $WorkDir 'p1.sqlite'
$r = Run @('index', (Join-Path $P1 'proj'), '--db', $P1Db)
Check 'P1 setup: indexed' ($r.Code -eq 0)
$r = Run (SbomArgs (Join-Path $P1 'proj\app\ReachApp.dproj') $P1Db @('--vex', $Vex))
$j1 = Doc $r
foreach ($id in 'CVE-REACH-01', 'CVE-REACH-02') {
  Check "P1 $id flips to in_triage, the ReachMain call site named" ($j1 -and ((State $j1 $id) -eq 'in_triage/') -and ((Detail $j1 $id) -match 'ReachMain\.pas:\d+')) "$(if ($j1) { (State $j1 $id) + ' ' + (Detail $j1 $id) })"
}
Check 'P1 CVE-REACH-03 (the closed cycle) stays not_affected/code_not_reachable' ($j1 -and ((State $j1 'CVE-REACH-03') -eq 'not_affected/code_not_reachable')) "$(if ($j1) { State $j1 'CVE-REACH-03' })"

[IO.Directory]::Delete($WorkDir, $true)
Write-Host ("RESULT: {0} passed, {1} failed" -f $script:Pass, $script:Fail)
if ($script:Failed) { exit 1 } else { exit 0 }