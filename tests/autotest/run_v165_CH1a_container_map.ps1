# Acceptance runner for lane CH1a (1.65): `ask container-map`, the project-wide Spring4D container chart.
#
# Usage: run_v165_CH1a_container_map.ps1 -Exe <drag-lint.exe> [-ExpectRed] [-Scratch <dir>]
#   -ExpectRed : the engine is the BASE engine; the question must be refused as "unknown question"
#                (exit non-zero). Exit 0 = the RED is real. Without it the runner asserts the GREEN behaviour.
#
# GREEN assertions (fixture tests\fixtures\v165\CH1a, indexed into a DB under -Scratch):
#   4 registrations (di_bindings) in 2 units, 5 resolve sites in 1 unit, 1 RegisterInstance (di-unresolved),
#   1 Resolve<I> of a generic type parameter. Interface states pinned:
#     ISvcA ok (1 reg, 2 resolves -- `CMIntf.ISvcA` is the same interface), ISvcB mixed-lifetime
#     (transient + singleton), ISvcC unregistered, ISvcD unused, ISvcE unbound (RegisterInstance only).
#   Meta: Interfaces=5 Registrations=4 ResolveSites=5 RegisteringUnits=2 ResolvingUnits=1 Unregistered=1
#   Unbound=1 MixedLifetimes=1 Unused=1 UnboundRegistrations=1 GenericResolves=1 Hidden=0.
#   The dot draws one node per interface in its state colour, 4 registration edges and 5 resolve edges;
#   container_map.csv holds the same table.
#   POSITIVE CONTROLS:
#     PC-1 variant registering ISvcC moves it to ok: Unregistered=0, ISvcC state ok;
#     PC-2 variant with TSvcB2 as transient: MixedLifetimes=0, ISvcB ok;
#     PC-3 the pin comparer must REJECT the real table with ISvcC's state changed;
#     PC-4 --cap 2 draws two interfaces (ISvcA, ISvcB: 3 facts each), Hidden=3, the csv still lists 5;
#     PC-5 an index without any container code is refused (exit non-zero, "NO DI registrations").
param(
  [Parameter(Mandatory)][string]$Exe,
  [switch]$ExpectRed,
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Scratch) { $Scratch = Join-Path $env:TEMP "ch1a-run-$PID" }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$fail = 0; $pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS  $name" } else { $script:fail++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}
function Run-Engine([string[]]$a) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  [pscustomobject]@{ Code = $LASTEXITCODE; Text = $out }
}
function Index-Fixture([string]$dir, [string]$db) {
  if (Test-Path $db) { [IO.File]::Delete($db) }
  $r = Run-Engine @('index', $dir, '--db', $db)
  if ($r.Code -ne 0) { throw "index failed: $($r.Text)" }
}
function Ask([string]$db, [string]$out, [string[]]$extra = @()) {
  Run-Engine (@('ask', 'container-map', '--target', 'project', '--db', $db, '--plain', '--out-root', $out) + $extra)
}
function Newest([string]$out, [string]$filter) {
  Get-ChildItem $out -Recurse -Filter $filter -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
}
function Meta-Of([string]$out) {
  $m = Newest $out 'meta.json'
  if (-not $m) { return $null }
  (Get-Content $m.FullName -Raw | ConvertFrom-Json | ForEach-Object { $_ }).emitter
}
# interface -> state, read from the csv
function Read-States([string]$out) {
  $h = @{}
  $c = Newest $out 'container_map.csv'
  if (-not $c) { return $h }
  foreach ($row in (Import-Csv $c.FullName)) { $h[$row.interface] = $row.state }
  $h
}
function Same-States($got, $exp) {
  if ($got.Count -ne $exp.Count) { return $false }
  foreach ($k in $exp.Keys) { if (-not $got.ContainsKey($k) -or $got[$k] -ne $exp[$k]) { return $false } }
  $true
}
function Show($h) { (($h.Keys | Sort-Object | ForEach-Object { "$_=$($h[$_])" }) -join ' ') }

$fx = Join-Path $repo 'tests\fixtures\v165\CH1a'
$db = Join-Path $Scratch 'ch1a.sqlite'
Index-Fixture $fx $db

if ($ExpectRed) {
  $r = Ask $db (Join-Path $Scratch 'red')
  Check 'RED container-map refused as unknown question' (($r.Code -ne 0) -and ($r.Text -match 'unknown question')) "exit=$($r.Code) $($r.Text)"
  Write-Host "RED: $pass pass, $fail fail"; exit $(if ($fail) { 1 } else { 0 })
}

$want = @{ ISvcA = 'ok'; ISvcB = 'mixed-lifetime'; ISvcC = 'unregistered'; ISvcD = 'unused'; ISvcE = 'unbound' }
$o1 = Join-Path $Scratch 'm1'
$r = Ask $db $o1
Check 'container-map exits 0' ($r.Code -eq 0) $r.Text
$got = Read-States $o1
Check 'interface states equal the pinned table' (Same-States $got $want) (Show $got)
$e = Meta-Of $o1
$metaOk = $e -and $e.Interfaces -eq 5 -and $e.Registrations -eq 4 -and $e.ResolveSites -eq 5 -and $e.RegisteringUnits -eq 2 -and
  $e.ResolvingUnits -eq 1 -and $e.Unregistered -eq 1 -and $e.Unbound -eq 1 -and $e.MixedLifetimes -eq 1 -and $e.Unused -eq 1 -and
  $e.UnboundRegistrations -eq 1 -and $e.GenericResolves -eq 1 -and $e.Hidden -eq 0
Check 'meta counts pinned (5 interfaces, 4 regs, 5 sites, 2+1 units, one of each state, 1 unbound call, 1 generic)' $metaOk ($e | ConvertTo-Json -Compress)
$dotFile = Newest $o1 '*.dot'
$dot = if ($dotFile) { Get-Content $dotFile.FullName -Raw } else { '' }
Check 'dot: ISvcC node is red (#F4B6BC), ISvcB orange (#FBD9B5), ISvcD grey (#EEF0F3), ISvcE yellow (#FFF4CC), ISvcA green (#E2F1EF)' (
  ($dot -match 'fillcolor="#F4B6BC"[^\]]*label="ISvcC\\n') -and ($dot -match 'fillcolor="#FBD9B5"[^\]]*label="ISvcB\\n') -and
  ($dot -match 'fillcolor="#EEF0F3"[^\]]*label="ISvcD\\n') -and ($dot -match 'fillcolor="#FFF4CC"[^\]]*label="ISvcE\\n') -and
  ($dot -match 'fillcolor="#E2F1EF"[^\]]*label="ISvcA\\n'))
$regEdges = ([regex]::Matches($dot, '(?m)^\s+r\d+:p\d+ -> i\d+ ')).Count
$resEdges = ([regex]::Matches($dot, '(?m)^\s+i\d+ -> u\d+:p\d+ ')).Count
Check 'dot: 4 registration edges, 5 resolve edges' (($regEdges -eq 4) -and ($resEdges -eq 5)) "reg=$regEdges res=$resEdges"
Check 'dot: registration rows carry the lifetime, resolve rows the routine' (($dot -match 'TSvcB2 -&gt; ISvcB') -and ($dot -match 'singleton') -and ($dot -match 'CMUse\.UseA'))
Check 'dot: the not-drawn notes name the unbound call and the generic resolve' (($dot -match '1 registration call\(s\) the index could not bind') -and ($dot -match '1 resolve\(s\) of a generic type parameter'))
$csvB = Import-Csv (Newest $o1 'container_map.csv').FullName | Where-Object { $_.interface -eq 'ISvcB' }
Check 'csv: ISvcB 2 registrations in CMConfig;CMConfig2, lifetimes singleton;transient, 1 resolve in CMUse' (
  $csvB -and $csvB.registrations -eq '2' -and $csvB.lifetimes -eq 'singleton;transient' -and $csvB.registered_in -eq 'CMConfig;CMConfig2' -and
  $csvB.resolve_sites -eq '1' -and $csvB.resolved_in -eq 'CMUse') ($csvB | ConvertTo-Json -Compress)
Check 'every drawn row and linked interface is clickable' ($e -and $e.AllClickable -eq $true) ($e | ConvertTo-Json -Compress)

# PC-3: the comparer must reject a wrong table
$bad = @{} + $want; $bad.ISvcC = 'ok'
Check 'PC-3 the state comparer rejects the table with ISvcC changed' (-not (Same-States $got $bad))

# PC-4: the cap
$o2 = Join-Path $Scratch 'm2'
$r = Ask $db $o2 @('--cap', '2')
$e2 = Meta-Of $o2
$dot2 = Get-Content (Newest $o2 '*.dot').FullName -Raw
Check 'PC-4 --cap 2 draws ISvcA and ISvcB only, Hidden=3, csv keeps 5' ($r.Code -eq 0 -and $e2.Hidden -eq 3 -and ($dot2 -match 'label="ISvcA\\n') -and
  ($dot2 -match 'label="ISvcB\\n') -and ($dot2 -notmatch 'label="ISvcC\\n') -and (Read-States $o2).Count -eq 5) ($e2 | ConvertTo-Json -Compress)

function New-Variant([string]$name, [scriptblock]$edit) {
  $d = Join-Path $Scratch $name; [IO.Directory]::CreateDirectory($d) | Out-Null
  Get-ChildItem $fx -Filter *.pas | ForEach-Object { Copy-Item $_.FullName (Join-Path $d $_.Name) -Force }
  & $edit $d
  $d
}
function Edit-File([string]$path, [string]$from, [string]$to) {
  $t = [IO.File]::ReadAllText($path)
  if (-not $t.Contains($from)) { throw "variant edit: '$from' not in $path" }
  [IO.File]::WriteAllText($path, $t.Replace($from, $to), [Text.Encoding]::ASCII)
}
# PC-1: registering ISvcC
$v1 = New-Variant 'fxv1' { param($d) Edit-File (Join-Path $d 'CMConfig2.pas') 'Implements<ISvcB>.AsSingleton;' "Implements<ISvcB>.AsSingleton;`r`n  GlobalContainer.RegisterType<TSvcA>.Implements<ISvcC>;" }
$dbv1 = Join-Path $Scratch 'ch1av1.sqlite'; Index-Fixture $v1 $dbv1
$o3 = Join-Path $Scratch 'm3'; $null = Ask $dbv1 $o3
$s3 = Read-States $o3; $e3 = Meta-Of $o3
Check 'PC-1 variant registering ISvcC: ISvcC ok, Unregistered=0' ($s3.ISvcC -eq 'ok' -and $e3.Unregistered -eq 0) (Show $s3)
# PC-2: one lifetime for ISvcB
$v2 = New-Variant 'fxv2' { param($d) Edit-File (Join-Path $d 'CMConfig2.pas') 'Implements<ISvcB>.AsSingleton;' 'Implements<ISvcB>.AsTransient;' }
$dbv2 = Join-Path $Scratch 'ch1av2.sqlite'; Index-Fixture $v2 $dbv2
$o4 = Join-Path $Scratch 'm4'; $null = Ask $dbv2 $o4
$s4 = Read-States $o4; $e4 = Meta-Of $o4
Check 'PC-2 variant TSvcB2 transient: ISvcB ok, MixedLifetimes=0' ($s4.ISvcB -eq 'ok' -and $e4.MixedLifetimes -eq 0) (Show $s4)
# PC-5: no container code
$dbn = Join-Path $Scratch 'ch1anodi.sqlite'; Index-Fixture (Join-Path $repo 'tests\fixtures\v165\CH1a-nodi') $dbn
$r = Ask $dbn (Join-Path $Scratch 'm5')
Check 'PC-5 an index without container code is refused (NO DI registrations)' (($r.Code -ne 0) -and ($r.Text -match 'NO DI registrations')) "exit=$($r.Code) $($r.Text)"

Write-Host "CH1a: $pass pass, $fail fail"
exit $(if ($fail) { 1 } else { 0 })
