<#
  run_v161_SBOMVEX.ps1 -- 1.61 lane SBOMVEX (PLAN-161 row 18): `drag-lint sbom --vex <file.json>`.

  --vex reads a list of known vulnerabilities, each naming the vulnerable routine(s) by qualified name
  (Unit.Routine or Unit.TType.Method), and writes a CycloneDX 1.6 `vulnerabilities` array (VEX). The verdict is
  read from the index, conservatively:
    * not_affected / code_not_reachable -- NO reference by the routine's name in any unit of the closure (project
      index: every file; library indexes: the closure's units only), except the routine's own body;
    * not_affected / code_not_present   -- with --map, the routine's unit is not linked;
    * in_triage                          -- anything else: referenced by name, published (RTTI), no source,
      not declared, not in the closure without a map. It never claims "exploitable" or "affected".

  FIXTURE tests\fixtures\sbom-vex: proj\app (VexApp.dproj, AppMain calls ParseSafe + TParser.Load) and libs\Acme
  (AcmeParse = the vulnerable library; AcmeUnused calls ParseUnsafe but is in no closure). The runner never
  compiles anything. RED on the base (main 2069013a4): --vex is not a flag, exit 3.

  POSITIVE CONTROLS: P1 the same project with AcmeUnused added to AppMain's uses (and its Vulnerable called) flips CVE-TEST-0001 from
  not_affected to in_triage (the closure decides, not the library index); P2 a map that links NoSrcVuln flips
  CVE-TEST-0008 back to in_triage; the document without --vex has no `vulnerabilities`. SCHEMA: every document is
  validated with Test-Json against the vendored CycloneDX 1.6 schema (pwsh 7).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v161-sbomvex-$PID",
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
$Fix = (Resolve-Path "$PSScriptRoot\..\fixtures\sbom-vex").Path
[void](New-Item -ItemType Directory -Force $WorkDir)
$ProjDb  = Join-Path $WorkDir 'proj.sqlite'
$LibDb   = Join-Path $WorkDir 'lib.sqlite'
$ErrFile = Join-Path $WorkDir 'stderr.txt'
$Dproj   = Join-Path $Fix 'proj\app\VexApp.dproj'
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
function Affects($j, $id) { @((Vuln $j $id).affects | ForEach-Object { $_.ref }) -join '|' }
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
function SchemaOk($r, $label) {
  if (-not $bundle) { Write-Host "  [NOTE] $label : Test-Json -SchemaFile needs pwsh 7, schema check skipped" -ForegroundColor Yellow; return }
  $ok = $false
  try { $ok = Test-Json -Json $r.Out -SchemaFile $bundle -ErrorAction Stop } catch { Write-Host "    schema: $_" }
  Check "$label SCHEMA valid against the vendored CycloneDX 1.6 schema" $ok
}

Write-Host '-- setup: index the project and the library fixture into scratch indexes' -ForegroundColor Cyan
$r = Run @('index', (Join-Path $Fix 'proj'), '--db', $ProjDb)
Check 'setup: project fixture indexed' ($r.Code -eq 0) "exit $($r.Code)"
$r = Run @('index', (Join-Path $Fix 'libs'), '--db', $LibDb)
Check 'setup: library fixture indexed' ($r.Code -eq 0) "exit $($r.Code)"
$RefAcme = 'unknown-dir:libs/Acme'
$RefApp = 'app:VexApp'

Write-Host '-- V: --vex' -ForegroundColor Cyan
$r = Run (SbomArgs $Dproj $ProjDb @('--vex', $Vex))
Check 'V exit 0' ($r.Code -eq 0) "exit $($r.Code) $($r.Err)"
$j = Doc $r
Check 'V stdout parses as JSON' ($null -ne $j)
if ($j) {
  SchemaOk $r 'V'
  Check 'V one vulnerabilities entry per input row (22)' (@($j.vulnerabilities).Count -eq 22) "$(@($j.vulnerabilities).Count)"
  Check 'V 0001 ParseUnsafe, called only from a unit OUTSIDE the closure: not_affected/code_not_reachable' ((State $j 'CVE-TEST-0001') -eq 'not_affected/code_not_reachable') (State $j 'CVE-TEST-0001')
  Check 'V 0001 affects the Acme component; source and description carried over' (((Affects $j 'CVE-TEST-0001') -eq $RefAcme) -and ((Vuln $j 'CVE-TEST-0001').source.name -eq 'TEST') -and ((Vuln $j 'CVE-TEST-0001').source.url -match 'CVE-TEST-0001$') -and ((Vuln $j 'CVE-TEST-0001').description -match 'outside the closure')) (Affects $j 'CVE-TEST-0001')
  Check 'V 0001 detail names the method and its blind spots' ("$((Vuln $j 'CVE-TEST-0001').analysis.detail)" -match 'no reference') "$((Vuln $j 'CVE-TEST-0001').analysis.detail)"
  Check 'V 0002 ParseSafe, called by AppMain: in_triage, the call site named' (((State $j 'CVE-TEST-0002') -eq 'in_triage/') -and ("$((Vuln $j 'CVE-TEST-0002').analysis.detail)" -match 'AppMain\.pas:\d+')) "$(State $j 'CVE-TEST-0002') $((Vuln $j 'CVE-TEST-0002').analysis.detail)"
  Check 'V 0002 the call site is relative to the project folder: no build-machine path in the document' ($r.Out -notmatch [regex]::Escape($Fix.Replace('\', '\\')))
  Check 'V 0003 Inner, called inside the library by ParseSafe: in_triage (conservative)' ((State $j 'CVE-TEST-0003') -eq 'in_triage/') (State $j 'CVE-TEST-0003')
  Check 'V 0004 Recurse, called only by itself: not_affected/code_not_reachable' ((State $j 'CVE-TEST-0004') -eq 'not_affected/code_not_reachable') (State $j 'CVE-TEST-0004')
  Check 'V 0005 Dump (unreferenced) + Load (called): in_triage -- one reachable routine decides' ((State $j 'CVE-TEST-0005') -eq 'in_triage/') (State $j 'CVE-TEST-0005')
  Check 'V 0006 TParser.Dump alone: not_affected/code_not_reachable' ((State $j 'CVE-TEST-0006') -eq 'not_affected/code_not_reachable') (State $j 'CVE-TEST-0006')
  Check 'V 0007 published OnLoaded (RTTI / form file reachable): in_triage, says published' (((State $j 'CVE-TEST-0007') -eq 'in_triage/') -and ("$((Vuln $j 'CVE-TEST-0007').analysis.detail)" -match 'published')) "$(State $j 'CVE-TEST-0007')"
  Check 'V 0008 a unit without source: in_triage, says no source' (((State $j 'CVE-TEST-0008') -eq 'in_triage/') -and ("$((Vuln $j 'CVE-TEST-0008').analysis.detail)" -match 'no source')) "$(State $j 'CVE-TEST-0008')"
  Check 'V 0009 a unit in no closure, no --map: in_triage (never code_not_present without a map), affects the application' (((State $j 'CVE-TEST-0009') -eq 'in_triage/') -and ((Affects $j 'CVE-TEST-0009') -eq $RefApp)) "$(State $j 'CVE-TEST-0009') $(Affects $j 'CVE-TEST-0009')"
  Check 'V 0010 a routine the unit does not declare: in_triage, says not declared' (((State $j 'CVE-TEST-0010') -eq 'in_triage/') -and ("$((Vuln $j 'CVE-TEST-0010').analysis.detail)" -match 'not declared')) "$(State $j 'CVE-TEST-0010')"
  # REVFIX-161: a routine no NAME references but dispatch reaches must never read not_affected (a false security claim).
  foreach ($d in @(@('CVE-TEST-0011', 'Render, virtual', 'dispatch'), @('CVE-TEST-0012', 'Paint, override', 'dispatch'),
                   @('CVE-TEST-0013', 'Destroy, destructor (reached through Free)', 'destructor'),
                   @('CVE-TEST-0015', 'TVec.Add, class operator', 'operator'), @('CVE-TEST-0016', 'Exec, implements IExec', 'interface'),
                   @('CVE-TEST-0017', 'WMPing, message handler', 'dispatch'),
                   @('CVE-TEST-0018', 'Tick, dynamic', 'dispatch'),
                   @('CVE-TEST-0021', 'TRunner.Run, its type implements an interface no index declares', 'interface no index'))) {
    Check "V $($d[0]) $($d[1]), no name reference: in_triage, says $($d[2])" (((State $j $d[0]) -eq 'in_triage/') -and ("$((Vuln $j $d[0]).analysis.detail)" -match $d[2])) "$(State $j $d[0]) $((Vuln $j $d[0]).analysis.detail)"
  }
  # v163 REV-MISC: enumerator members are reached by a for-in loop, which the 1.61 extractor writes as implied
  # GetEnumerator / MoveNext / Current references -- the name scan sees them. The scan is by LEAF name, so an
  # enumerator no for-in uses still reads in_triage when another type's MoveNext is reached (conservative, the site
  # named); the not_affected negative controls stay 0004 / 0006 (plain static routines with no reference).
  foreach ($d in @(@('CVE-TEST-0019', 'TBagEnum.MoveNext'), @('CVE-TEST-0020', 'TBag.GetEnumerator'))) {
    Check "V $($d[0]) $($d[1]), reached only by a for-in loop: in_triage through its implied reference" ((State $j $d[0]) -eq 'in_triage/') "$(State $j $d[0]) $((Vuln $j $d[0]).analysis.detail)"
  }
  Check 'V 0022 TIdleEnum.MoveNext, an enumerator no for-in uses: in_triage by leaf name, the for-in site named (conservative)' (((State $j 'CVE-TEST-0022') -eq 'in_triage/') -and ("$((Vuln $j 'CVE-TEST-0022').analysis.detail)" -match 'AppMain\.pas:\d+')) "$(State $j 'CVE-TEST-0022') $((Vuln $j 'CVE-TEST-0022').analysis.detail)"
  Check 'V 0014 GetSize, a property accessor: in_triage through its property-spec reference' ((State $j 'CVE-TEST-0014') -eq 'in_triage/') "$(State $j 'CVE-TEST-0014') $((Vuln $j 'CVE-TEST-0014').analysis.detail)"
  $never = @($j.vulnerabilities | Where-Object { $_.analysis.state -notin @('not_affected', 'in_triage') })
  Check 'V no verdict other than not_affected / in_triage is ever written' ($never.Count -eq 0)
  $routine = @((Vuln $j 'CVE-TEST-0005').properties | Where-Object name -eq 'drag-lint:vex:routine' | ForEach-Object { $_.value })
  Check 'V 0005 one drag-lint:vex:routine property per routine' ($routine.Count -eq 2) ($routine -join ' || ')
  $mprops = @($j.metadata.properties | Where-Object name -eq 'drag-lint:sbom:vex' | ForEach-Object { $_.value })
  Check 'V metadata names the vex input file' (($mprops -contains 'vex.json') -and ("$(@($j.metadata.properties | Where-Object name -eq 'drag-lint:sbom:slice').value)" -match 'vex'))
  Check 'V stderr NOTE counts the verdicts' ($r.Err -match 'not_affected' -and $r.Err -match 'in_triage') $r.Err
}

Write-Host '-- P0: without --vex there is no vulnerabilities member' -ForegroundColor Cyan
$r = Run (SbomArgs $Dproj $ProjDb @())
$j0 = Doc $r
Check 'P0 exit 0, no vulnerabilities' (($r.Code -eq 0) -and $j0 -and ($null -eq $j0.vulnerabilities)) "exit $($r.Code)"

Write-Host '-- P1: positive control -- AcmeUnused in the closure makes ParseUnsafe reachable' -ForegroundColor Cyan
$P1 = Join-Path $WorkDir 'p1'
[void](New-Item -ItemType Directory -Force (Join-Path $P1 'proj\app'))
foreach ($f in 'VexApp.dproj', 'VexApp.dpr', 'AppMain.pas') { Copy-Item (Join-Path $Fix "proj\app\$f") (Join-Path $P1 "proj\app\$f") }
$am = Join-Path $P1 'proj\app\AppMain.pas'
# 1.66 SBOM-VEX: the caller walk ignores a reference inside a routine nothing reaches, so the control also CALLS
# AcmeUnused.Vulnerable (a uses entry alone leaves ParseUnsafe code_not_reachable; run_v166_SBOM_VEX.ps1 covers that).
[IO.File]::WriteAllText($am, [IO.File]::ReadAllText($am).Replace('AcmeParse, NoSrcVuln;', 'AcmeParse, AcmeUnused, NoSrcVuln;').Replace("  ParseSafe('x');", "  ParseSafe('x');`r`n  Vulnerable;"))
$P1Db = Join-Path $WorkDir 'p1.sqlite'
$r = Run @('index', (Join-Path $P1 'proj'), '--db', $P1Db)
Check 'P1 setup: indexed' ($r.Code -eq 0)
$r = Run (SbomArgs (Join-Path $P1 'proj\app\VexApp.dproj') $P1Db @('--vex', $Vex))
$j1 = Doc $r
Check 'P1 0001 flips to in_triage, the AcmeUnused call site named' ($j1 -and ((State $j1 'CVE-TEST-0001') -eq 'in_triage/') -and ("$((Vuln $j1 'CVE-TEST-0001').analysis.detail)" -match 'AcmeUnused\.pas:\d+')) "$(if ($j1) { State $j1 'CVE-TEST-0001' })"
Check 'P1 0004 (Recurse) stays not_affected' ($j1 -and ((State $j1 'CVE-TEST-0004') -eq 'not_affected/code_not_reachable'))

Write-Host '-- M: --map decides code_not_present' -ForegroundColor Cyan
function MapText([string[]]$units) {
  $l = @('', ' Start         Length     Name                   Class', ' 0001:00401000 000F0000H .text                   CODE', '', '', 'Detailed map of segments', '')
  $a = 0
  foreach ($u in $units) { $l += (' 0001:{0:X8} 00000010 C=CODE     S=.text    G=(none)   M={1} ACBP=A9' -f $a, $u); $a += 16 }
  $l += ''
  ($l -join "`r`n")
}
$MapA = Join-Path $WorkDir 'a.map'
[IO.File]::WriteAllText($MapA, (MapText @('System', 'SysInit', 'AcmeParse', 'AppMain', 'VexApp')))
$r = Run (SbomArgs $Dproj $ProjDb @('--vex', $Vex, '--map', $MapA))
$jm = Doc $r
Check 'M exit 0' ($r.Code -eq 0) "exit $($r.Code) $($r.Err)"
if ($jm) {
  SchemaOk $r 'M'
  Check 'M 0008 NoSrcVuln not linked: not_affected/code_not_present' ((State $jm 'CVE-TEST-0008') -eq 'not_affected/code_not_present') (State $jm 'CVE-TEST-0008')
  Check 'M 0009 a unit neither in the closure nor linked: not_affected/code_not_present' ((State $jm 'CVE-TEST-0009') -eq 'not_affected/code_not_present') (State $jm 'CVE-TEST-0009')
  Check 'M 0001 AcmeParse linked: still code_not_reachable; 0002 still in_triage' (((State $jm 'CVE-TEST-0001') -eq 'not_affected/code_not_reachable') -and ((State $jm 'CVE-TEST-0002') -eq 'in_triage/'))
}
$MapB = Join-Path $WorkDir 'b.map'
[IO.File]::WriteAllText($MapB, (MapText @('System', 'SysInit', 'AcmeParse', 'AppMain', 'VexApp', 'NoSrcVuln', 'Missing.Vendor')))
$r = Run (SbomArgs $Dproj $ProjDb @('--vex', $Vex, '--map', $MapB))
$jb = Doc $r
Check 'P2 a map that links NoSrcVuln / Missing.Vendor: 0008 and 0009 back to in_triage (no source to read)' ($jb -and ((State $jb 'CVE-TEST-0008') -eq 'in_triage/') -and ((State $jb 'CVE-TEST-0009') -eq 'in_triage/')) "$(if ($jb) { (State $jb 'CVE-TEST-0008') + ' ' + (State $jb 'CVE-TEST-0009') })"

Write-Host '-- R: refusals' -ForegroundColor Cyan
$Bad = Join-Path $WorkDir 'bad.json'
[IO.File]::WriteAllText($Bad, '{ "vulnerabilities": [ { "id": "X", "routine": ["A.B"] } ] }')
$r = Run (SbomArgs $Dproj $ProjDb @('--vex', $Bad))
Check 'R1 an unknown member (a typo) is an error: exit 1, named, no document' (($r.Code -eq 1) -and ($r.Err -match 'routine') -and ($r.Out.Trim() -eq '')) "exit $($r.Code) $($r.Err)"
[IO.File]::WriteAllText($Bad, '{ "vulnerabilities": [ { "id": "X", "routines": [] } ] }')
$r = Run (SbomArgs $Dproj $ProjDb @('--vex', $Bad))
Check 'R2 no routines: exit 1' (($r.Code -eq 1) -and ($r.Err -match 'routines')) "exit $($r.Code) $($r.Err)"
[IO.File]::WriteAllText($Bad, '{ "vulnerabilities": [ { "id": "X", "routines": ["NoDot"] } ] }')
$r = Run (SbomArgs $Dproj $ProjDb @('--vex', $Bad))
Check 'R3 a routine without a unit part: exit 1' (($r.Code -eq 1) -and ($r.Err -match 'NoDot')) "exit $($r.Code) $($r.Err)"
$r = Run (SbomArgs $Dproj $ProjDb @('--vex', (Join-Path $WorkDir 'missing.json')))
Check 'R4 a missing --vex file: exit 1' ($r.Code -eq 1) "exit $($r.Code)"
$r = Run (SbomArgs $Dproj $ProjDb @('--vex'))
Check 'R5 --vex without a value: usage, exit 2' ($r.Code -eq 2) "exit $($r.Code)"

[IO.Directory]::Delete($WorkDir, $true)
Write-Host ("RESULT: {0} passed, {1} failed" -f $script:Pass, $script:Fail)
if ($script:Failed) { exit 1 } else { exit 0 }