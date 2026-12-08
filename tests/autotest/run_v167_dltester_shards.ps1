<#
  run_v167_dltester_shards.ps1 -- 1.67 lane TAILS167, row R7.

  DLTester1 (9082 tests, ~43 min serial) exceeded run_dltester's 30-min per-process cap and the
  battery's per-runner budget. run_dltester.ps1, run with NO -Include / -Run (what the battery
  does), now shards by DUnitX category: one tester process per [Category('x')], at most
  -ShardJobs in flight, plus one catch-all `--exclude:<every category>` shard.

  Checks:
    (a) `run_dltester.ps1 -PlanOnly` (unfiltered) lists >= 2 shards, an --include shard for EVERY
        category found by this guard's own scan of tests\dltester\areas\**\*.pas, and one catch-all
        --exclude shard naming every category. Controls: `-Categories <one>` plans exactly that one
        shard with no catch-all; `-Include selftest` plans exactly one shard (the filtered path).
    (b) tests\run_battery.ps1 carries a runner budget floor 'run_dltester.ps1' >= 1800 s.
    (c) positive control on a real run (needs tests\dltester\Win64\Debug\DLTester1.exe; built once
        with build_dltester.ps1 when missing): `-Include selftest,ported` (ONE process) and the
        sharded `-Categories selftest,ported` (two shards) report the SAME test count (> 0), the
        same set of [PASS] lines, both exit 0, and the sharded run prints one DLTESTER line per
        shard plus a shard=all total equal to the sum.
  Exit 0 = every check passed.

  Usage: pwsh -File tests\autotest\run_v167_dltester_shards.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param(
  [string] $Exe = ''   # engine for the ported shard (default: the tester's own lookup order)
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$runner = Join-Path $repo 'tests\dltester\run_dltester.ps1'
$areas = Join-Path $repo 'tests\dltester\areas'
$battery = Join-Path $repo 'tests\run_battery.ps1'
$testerExe = Join-Path $repo 'tests\dltester\Win64\Debug\DLTester1.exe'
$pwsh = (Get-Process -Id $PID).Path
if (-not $Exe) {
  foreach ($cand in @('src\cli\Win64\Debug\drag-lint.exe', 'third_party\dll-win64\drag-lint.exe')) {
    if (-not $Exe -and (Test-Path -LiteralPath (Join-Path $repo $cand))) { $Exe = Join-Path $repo $cand }
  }
}

$script:fails = 0
$script:checks = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  $script:checks++
  if ($ok) { Write-Host "PASS  $name" -ForegroundColor Green }
  else { $script:fails++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}

# One runner invocation; returns exit code + stdout lines (stderr merged).
function Invoke-Runner([string[]]$pArgs) {
  $out = & { $ErrorActionPreference = 'Continue'; & $pwsh -NoProfile -File $runner @pArgs 2>&1 | ForEach-Object { "$_" } }
  return [pscustomobject]@{ Code = $LASTEXITCODE; Lines = @($out) }
}

function Get-PlanShards($lines) {
  $shards = @()
  foreach ($l in $lines) {
    $m = [regex]::Match($l, '^PLAN shard=(\S+) argv=(.*)$')
    if ($m.Success) { $shards += [pscustomobject]@{ Name = $m.Groups[1].Value; Argv = $m.Groups[2].Value.Trim() } }
  }
  return ,$shards
}

# --- this guard's OWN category scan (independent of the runner's) ---
$cats = New-Object System.Collections.Generic.HashSet[string]
foreach ($f in Get-ChildItem -LiteralPath $areas -Recurse -Filter *.pas) {
  foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
    if ($line.TrimStart().StartsWith('//')) { continue }
    foreach ($m in [regex]::Matches($line, "\[\s*Category\s*\(\s*'([^']+)'\s*\)\s*\]")) { [void]$cats.Add($m.Groups[1].Value) }
  }
}
Check 'setup: the area sources declare categories' ($cats.Count -ge 2) "found $($cats.Count)"

# --- (a) the plan ---
$plan = Invoke-Runner @('-PlanOnly')
$shards = Get-PlanShards $plan.Lines
Check '(a) -PlanOnly exits 0' ($plan.Code -eq 0) "exit=$($plan.Code)"
Check '(a) unfiltered plan lists >= 2 shards' ($shards.Count -ge 2) "shards=$($shards.Count)"
$missing = @($cats | Where-Object { $c = $_; -not ($shards | Where-Object { $_.Argv -ceq "--include:$c" }) })
Check '(a) an --include shard exists for every category found in the sources' ($missing.Count -eq 0) ("missing: " + ($missing -join ', '))
$catchAll = @($shards | Where-Object { $_.Argv -like '--exclude:*' })
Check '(a) exactly one catch-all --exclude shard' ($catchAll.Count -eq 1) "found $($catchAll.Count)"
if ($catchAll.Count -eq 1) {
  $excluded = @($catchAll[0].Argv.Substring('--exclude:'.Length) -split ',')
  $notExcl = @($cats | Where-Object { $excluded -cnotcontains $_ })
  Check '(a) the catch-all excludes every category' ($notExcl.Count -eq 0) ("not excluded: " + ($notExcl -join ', '))
}
Check '(a) shard count = categories + 1 catch-all' ($shards.Count -eq $cats.Count + 1) "shards=$($shards.Count) categories=$($cats.Count)"
$one = Invoke-Runner @('-PlanOnly', '-Categories', 'selftest')
$oneShards = Get-PlanShards $one.Lines
Check 'control: -Categories selftest plans exactly one shard and no catch-all' `
  (($one.Code -eq 0) -and ($oneShards.Count -eq 1) -and ($oneShards[0].Argv -ceq '--include:selftest')) "exit=$($one.Code) shards=$($oneShards.Count)"
$filt = Invoke-Runner @('-PlanOnly', '-Include', 'selftest')
$filtShards = Get-PlanShards $filt.Lines
Check 'control: -Include selftest stays ONE filtered shard (the original single-process path)' `
  (($filt.Code -eq 0) -and ($filtShards.Count -eq 1) -and ($filtShards[0].Argv -ceq '--include:selftest')) "exit=$($filt.Code) shards=$($filtShards.Count)"

# --- (b) the battery floor ---
$floor = 0
foreach ($l in [IO.File]::ReadAllLines($battery)) {
  if ($l.TrimStart().StartsWith('#')) { continue }
  $m = [regex]::Match($l, "'run_dltester\.ps1'\s*=\s*(\d+)")
  if ($m.Success) { $floor = [int]$m.Groups[1].Value }
}
Check "(b) run_battery.ps1 has a RunnerBudgetSec floor for run_dltester.ps1 >= 1800 (found $floor)" ($floor -ge 1800) "floor=$floor"

# --- (c) a real run: one process vs the sharded plan, same tests ---
if (-not (Test-Path -LiteralPath $testerExe)) {
  & $pwsh -NoProfile -File (Join-Path $repo 'tests\dltester\build_dltester.ps1') | Out-Null
}
Check '(c) setup: DLTester1.exe exists' (Test-Path -LiteralPath $testerExe) $testerExe
Check '(c) setup: an engine exe is available for the ported shard (pass -Exe)' (($Exe -ne '') -and (Test-Path -LiteralPath $Exe)) "Exe='$Exe'"
if ((Test-Path -LiteralPath $testerExe) -and $Exe -and (Test-Path -LiteralPath $Exe)) {
  $single = Invoke-Runner @('-NoBuild', '-Exe', $Exe, '-Include', 'selftest,ported')
  $shardd = Invoke-Runner @('-NoBuild', '-Exe', $Exe, '-ShardJobs', '2', '-Categories', 'selftest,ported')
  $sLine = @($single.Lines | Where-Object { $_ -match '^DLTESTER \S+ shard=selftest,ported tests=\d+' })
  $sN = if ($sLine.Count -eq 1 -and $sLine[0] -match 'tests=(\d+) pass=(\d+) fail=(\d+)') { [int]$Matches[1] } else { -1 }
  $shLines = @($shardd.Lines | Where-Object { $_ -match '^DLTESTER \S+ shard=(selftest|ported) tests=\d+' })
  $shAll = @($shardd.Lines | Where-Object { $_ -match '^DLTESTER \S+ shard=all tests=\d+ pass=\d+ fail=\d+ seconds=' })
  $hN = if ($shAll.Count -eq 1 -and $shAll[0] -match 'tests=(\d+)') { [int]$Matches[1] } else { -1 }
  Check '(c) positive control: the single-process run selected tests (N > 0)' ($sN -gt 0) "line: $($sLine -join ' | ')"
  Check '(c) the single-process run exits 0' ($single.Code -eq 0) "exit=$($single.Code)"
  Check '(c) the sharded run exits 0' ($shardd.Code -eq 0) "exit=$($shardd.Code)"
  Check '(c) the sharded run printed one DLTESTER line per shard (2) and one shard=all total' (($shLines.Count -eq 2) -and ($shAll.Count -eq 1)) "shard lines=$($shLines.Count) total lines=$($shAll.Count)"
  Check '(c) both report the same total test count' (($sN -gt 0) -and ($hN -eq $sN)) "single=$sN sharded=$hN"
  $sumN = 0
  foreach ($l in $shLines) { if ($l -match 'tests=(\d+)') { $sumN += [int]$Matches[1] } }
  Check '(c) the shard=all total equals the sum of the shard lines' ($hN -eq $sumN) "total=$hN sum=$sumN"
  $p1 = @($single.Lines | Where-Object { $_ -like '[[]PASS]*' } | Sort-Object)
  $p2 = @($shardd.Lines | Where-Object { $_ -like '[[]PASS]*' } | Sort-Object)
  Check '(c) both print the same set of [PASS] lines' (($p1.Count -gt 0) -and (($p1 -join "`n") -ceq ($p2 -join "`n"))) "single=$($p1.Count) sharded=$($p2.Count)"
}

Write-Host ''
Write-Host ("run_v167_dltester_shards: {0} checks, {1} failed" -f $script:checks, $script:fails)
if ($script:fails -gt 0) { exit 1 } else { exit 0 }
