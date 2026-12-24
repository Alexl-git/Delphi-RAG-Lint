<#
  run_dltester.ps1 -- battery adapter for the Delphi tester exes (PLAN-DTEST 3.4 phase 1).

  Runs a DLTesterN.exe, reads its NUnit XML and prints one line per test in the battery's own shape:
      [PASS] <Fixture>.<Test>
      [FAIL] <Fixture>.<Test>  <message>
      [SKIP] <Fixture>.<Test>  <reason>      (the test passed without checking anything: Assert.Pass with a text)
  then `DLTESTER <Tester> shard=<filter> tests=<n> pass=<p> fail=<f> seconds=<s> skip=<k>` and PASS / FAIL (a skip does not fail the run).
  Exit: 0 all passed, 1 a test failed or errored, 2 the exe is missing / crashed / wrote no XML.

  TWO MODES.
  * FILTERED (-Include and/or -Run given): ONE process, one shard -- the original behaviour, unchanged.
  * SHARDED (neither given -- what the battery runs): one DLTester process per DUnitX category
    ([Category('x')] attributes under tests\dltester\areas\**\*.pas), at most -ShardJobs in flight,
    each with its own XML / console log / work folder and the -TimeoutMin cap, plus ONE catch-all
    shard `--exclude:<every category>` for tests without a category. A single serial process needs
    ~43 min (DLTester1, 9082 tests), over the per-process cap and the battery's runner budget.
    Output: the same [PASS]/[FAIL] lines, one `DLTESTER <Tester> shard=<cat> ...` line per shard
    (printed when the shard ends), then `DLTESTER <Tester> shard=all tests= pass= fail= seconds=`
    (wall clock) and PASS / FAIL. Exit = the worst shard code (2 > 1 > 0). A shard that ends without its XML
    (died at start, killed at the cap) prints `[FAIL] <Tester> shard=<name>  <why>` and counts as ONE failed test in
    the totals (INTFIX-167; its real test count is unknown), never as silently missing. A shard that selects 0
    tests is NOT an error when sharding (a category in a unit the tester does not link); only a
    total of 0 is. Category hygplant is a shard like the others: unfiltered runs always included it
    and it is inert unless DLTESTER_PLANT_LEAK / DLTESTER_HYG_SLOW_MS is set.
    Concurrency: DLT.Results appends under a file lock (rotation race tolerated), DLT.Temp roots
    are per run id (yyyymmdd-hhnnss-<pid>) and the stale sweep touches dead pids only, the status
    pipe is per pid -- so the shards share DLTESTER_RESULTS / DLTESTER_TEMP safely.

  BUILD ONCE, RUN MANY: shards of the same tester run in parallel, so they must not build.
  The battery's prepare step runs build_dltester.ps1 once; each shard runs with -NoBuild.
  Standalone (no -NoBuild) this script builds first (incremental, ~10 s).

  Usage:
    pwsh -File tests\dltester\run_dltester.ps1 [-Tester DLTester1] [-Include selftest,ported] [-Run DLT.Ported.DocCap] [-Exe <drag-lint.exe>] [-NoBuild]
    pwsh -File tests\dltester\run_dltester.ps1 -PlanOnly                      # the shard plan, nothing runs, exit 0
    pwsh -File tests\dltester\run_dltester.ps1 -NoBuild -ShardJobs 4 -Categories selftest,ported
  -Include   : DUnitX categories (comma list), ONE process; default = sharded run of every test.
  -Run       : fixture / test names (DUnitX --run), ONE process, e.g. a unit name or Unit.TClass.Test.
  -Exe       : the engine under test (sets DLTESTER_ENGINE_EXE); it selects exe mode, unless -EngineMode is given.
  -ShardJobs : sharded mode only: shard processes in flight at once (default 4).
  -Categories: sharded mode only: comma list; shard just these categories, no catch-all.
  -ExcludeCategories: sharded mode only: comma list; these categories are NOT run and each is named "NOT RUN" (a test that must not
               start now, e.g. one that loads the BDE while another program uses it). The run stays the full run; P4 then reports their rows.
  -PlanOnly  : print the shard plan (`PLAN shard=<name> argv=<DUnitX filter>`) and exit 0; does not build or run.
  -EngineMode: exe = every TDLEngine.Run spawns the engine (DLTESTER_ENGINE_MODE=exe), inproc = in-process. Default:
               exe when -Exe is given (2.6: a narrowed run judged the code linked into the tester and passed beside any -Exe);
               else DLTESTER_ENGINE_MODE when set; else exe for the FULL sharded run (no -Include / -Run / -Categories: what the
               release battery runs, owner Q5) and inproc for every narrowed run.
  PARITY RULE P4 (1.69): a full exe-mode run is its own evidence. All shards write one fresh results file
  (<TEMP>\dltester-exe-<pid>\results.tsv, or DLTESTER_P4_RESULTS) and shard `parity` starts after every other shard has
  ended, so P4 reads complete evidence of THIS build. The folder is deleted after a green run, kept (path printed) after a red one.
#>
[CmdletBinding()]
param(
  [string] $Tester  = 'DLTester1',
  [string] $Include = '',
  [string] $Run     = '',
  [string] $Exe     = '',
  [switch] $NoBuild,
  [int]    $TimeoutMin = 60,
  [int]    $ShardJobs  = 4,
  [string] $Categories = '',
  [string] $ExcludeCategories = '',
  [ValidateSet('', 'exe', 'inproc')]
  [string] $EngineMode = '',
  [switch] $PlanOnly
)
# 1.67 INT: the engine's last Graphviz step is %ProgramFiles%\Graphviz\bin\dot.exe (no developer path in the exe, TAILS167 R11).
# The dev machines keep dot.exe under C:\Projects\GraphWiz: hand it to the engine (and every child it spawns) through
# DRAGLINT_DOT when the caller set none. Without dot.exe the graph twins report SKIP with the reason, not FAIL.
if (-not $env:DRAGLINT_DOT) {
  $devDot = @('C:\Projects\GraphWiz\dot.exe') + @(Get-ChildItem 'C:\Projects\GraphWiz' -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'bin\dot.exe' }) |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  if ($devDot) { $env:DRAGLINT_DOT = $devDot; Write-Host "NOTE: DRAGLINT_DOT unset -- using the dev Graphviz $devDot" }
}
# 2.1 N40: installed layout v2 is the engine default. Like tests\run_battery.ps1 and DLB.Battery, every child runs the
# flat v1 layout unless the caller chose one, so a test engine never reads or writes the real %APPDATA%\drag-lint;
# the layout tests (t4ds2, t5cs3, v210n40, ...) set DRAGLINT_LAYOUT per engine run themselves.
if (-not $env:DRAGLINT_LAYOUT) { $env:DRAGLINT_LAYOUT = 'v1' }
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$testerExe = Join-Path $PSScriptRoot "Win64\Debug\$Tester.exe"

# Category name -> number of [Category('x')] attributes (a fixture-count proxy that orders the plan).
function Get-DltCategoryCounts([string]$pAreasDir) {
  $count = @{}
  foreach ($f in Get-ChildItem -LiteralPath $pAreasDir -Recurse -Filter *.pas) {
    foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
      $t = $line.Trim()
      if ($t.StartsWith('//') -or $t.StartsWith('{') -or $t.StartsWith('(*')) { continue }
      foreach ($m in [regex]::Matches($t, "\[\s*Category\s*\(\s*'([^']+)'\s*\)\s*\]")) {
        foreach ($c in ($m.Groups[1].Value -split '[,;]')) {
          $c = $c.Trim()
          if ($c -ne '') { $count[$c] = 1 + [int]$count[$c] }
        }
      }
    }
  }
  return $count
}

# BATTERYPREREQ25: named slow shards get their own cap from battery\shard-caps.tsv (shard<TAB>minutes<TAB>why); a named shard runs under
# max(-TimeoutMin, file value), every other shard keeps -TimeoutMin: no blanket raise. Same file DLBattery.exe reads.
function Get-ShardCapTable([string]$pFile) {
  $t = @{}
  if (Test-Path -LiteralPath $pFile) {
    foreach ($line in [IO.File]::ReadAllLines($pFile)) {
      if ($line.TrimStart().StartsWith('#') -or ($line.Trim() -eq '')) { continue }
      $c = $line -split "`t"
      $m = 0
      if (($c.Count -ge 2) -and [int]::TryParse($c[1].Trim(), [ref]$m) -and ($m -gt 0)) { $t[$c[0].Trim()] = $m }
    }
  }
  return $t
}
$shardCaps = Get-ShardCapTable (Join-Path $PSScriptRoot 'battery\shard-caps.tsv')
function Get-ShardCapMin([string]$pName) {
  if ($shardCaps.ContainsKey($pName)) { return [Math]::Max($TimeoutMin, [int]$shardCaps[$pName]) }
  return $TimeoutMin
}

# BATTERYPREREQ25: a -Include value is a DUnitX [Category], not an area folder name; a typo or a folder name used to select 0 tests and
# report a bare "selected no test" FAIL. Map each token to the categories it means (exact, any case, or the categories an area folder
# declares) and stop with the reason when it means none. Returns @{ Resolved = '<comma list>'; Unknown = @(...) }.
function Resolve-IncludeTokens([string]$pInclude, [string]$pAreasDir) {
  $known = Get-DltCategoryCounts $pAreasDir
  $resolved = New-Object System.Collections.Generic.List[string]
  $unknown = @()
  foreach ($tok in @($pInclude -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })) {
    $hit = @($known.Keys | Where-Object { $_ -ceq $tok })
    if ($hit.Count -eq 0) { $hit = @($known.Keys | Where-Object { $_ -eq $tok }) }
    if ($hit.Count -eq 0) {
      $dir = Get-ChildItem -LiteralPath $pAreasDir -Directory | Where-Object { $_.Name -eq $tok } | Select-Object -First 1
      if ($dir) { $hit = @((Get-DltCategoryCounts $dir.FullName).Keys) }
    }
    if ($hit.Count -eq 0) { $unknown += $tok } else { foreach ($h in $hit) { if (-not $resolved.Contains($h)) { $resolved.Add($h) } } }
  }
  return [pscustomobject]@{ Resolved = ($resolved -join ','); Unknown = $unknown; Known = @($known.Keys | Sort-Object) }
}

function New-Shard([string]$pName, [string[]]$pArgv) {
  return [pscustomobject]@{ Name = $pName; Argv = $pArgv; Dir = ''; Xml = ''; Log = ''; Sw = $null; P = $null; CapMin = (Get-ShardCapMin $pName) }
}

# The one test whose correct outcome IS Ignored: the planted [Ignore] the parity gate (P2) must be able to see. Ignored = PASS, any
# other result = FAIL. Every other ignored test stays a failure: an [Ignore] must never turn a twin silently green.
$plantedIgnored = 'TDLParityPlantedTest.PlantedIgnored'

# The tests a tester skipped, name -> reason. DUnitX has no Assert.Ignore: a skip is Assert.Pass(<reason>), which the NUnit XML shows as a
# plain Success. DLT.RunLogger therefore names each one on stderr: `DLT.Skip: <Fixture>.<Test><TAB><reason>`.
function Get-SkippedTests([string]$pErrLog) {
  $skips = @{}
  if (Test-Path -LiteralPath $pErrLog) {
    foreach ($line in [IO.File]::ReadAllLines($pErrLog)) {
      if ($line -cmatch '^DLT\.Skip: ([^\t]+)\t(.*)$') { $skips[$Matches[1]] = $Matches[2] }
    }
  }
  return $skips
}

# Prints one line per test-case of a DUnitX NUnit XML, returns the pass / fail / skip counts (a skip is neither a pass nor a failure).
function Write-TestCases($pDoc, $pSkips) {
  $pass = 0; $fail = 0; $skip = 0
  foreach ($tc in @($pDoc.SelectNodes('//test-case'))) {
    $suite = $tc.SelectSingleNode('ancestor::test-suite[1]')
    $name = if ($suite -and ([string]$tc.name -notlike "$($suite.name).*")) { "$($suite.name).$($tc.name)" } else { [string]$tc.name }
    $res = [string]$tc.result
    $ok = ($res -eq 'Success') -or ($tc.success -eq 'True')
    if (($name -eq $plantedIgnored) -or $name.EndsWith(".$plantedIgnored")) { $ok = ($res -eq 'Ignored') }
    if ($ok -and $pSkips.ContainsKey($name)) { $skip++; Write-Host "[SKIP] $name  $($pSkips[$name])" -ForegroundColor Yellow }
    elseif ($ok) { $pass++; Write-Host "[PASS] $name" -ForegroundColor Green }
    else {
      $fail++
      $msg = [string]$tc.SelectSingleNode('.//message').InnerText
      Write-Host ("[FAIL] {0}  {1}: {2}" -f $name, $res, ($msg -replace '\s+', ' ')) -ForegroundColor Red
    }
  }
  return [pscustomobject]@{ Pass = $pass; Fail = $fail; Skip = $skip }
}

# --- the shard plan ---
$sharded = (-not $Include) -and (-not $Run)
$fullRun = $sharded -and (-not $Categories)
# The full run is the release run: exe mode, so P4 has evidence. Nothing set the mode before 1.69 and P4 only ever SKIPped.
if (-not $EngineMode) { $EngineMode = if ($Exe) { 'exe' } elseif ($env:DLTESTER_ENGINE_MODE) { $env:DLTESTER_ENGINE_MODE } elseif ($fullRun) { 'exe' } else { 'inproc' } }
elseif ($Exe -and ($EngineMode -eq 'inproc')) { Write-Host 'NOTE: -EngineMode inproc: -Exe is not the engine of TDLEngine.Run, only of the process-route tests' }
$env:DLTESTER_ENGINE_MODE = $EngineMode
$parityShard = 'parity'
$p4Run = $fullRun -and ($EngineMode -eq 'exe')
$plan = @()
if ($sharded) {
  $counts = Get-DltCategoryCounts (Join-Path $PSScriptRoot 'areas')
  if ($counts.Count -eq 0) { Write-Host "FATAL: no [Category('x')] attribute found under $PSScriptRoot\areas" -ForegroundColor Red; exit 2 }
  $all = @($counts.Keys | Sort-Object @{ Expression = { -$counts[$_] } }, @{ Expression = { $_ } })
  $want = @($Categories -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
  $leaveOut = @($ExcludeCategories -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
  $noSuch = @($leaveOut | Where-Object { $all -notcontains $_ })
  if ($noSuch.Count -gt 0) { Write-Host "FATAL: unknown category in -ExcludeCategories: $($noSuch -join ', ')" -ForegroundColor Red; exit 2 }
  if ($want.Count -gt 0) {
    $unknown = @($want | Where-Object { $all -notcontains $_ })
    if ($unknown.Count -gt 0) { Write-Host "FATAL: unknown category: $($unknown -join ', ') (known: $($all -join ', '))" -ForegroundColor Red; exit 2 }
    foreach ($c in $want) { $plan += New-Shard $c @("--include:$c") }
  } else {
    foreach ($c in $all) { $plan += New-Shard $c @("--include:$c") }
    $plan += New-Shard 'uncategorised' @("--exclude:$($all -join ',')")
    if ($p4Run) { $plan = @($plan | Where-Object { $_.Name -ne $parityShard }) + @($plan | Where-Object { $_.Name -eq $parityShard }) }
  }
  $plan = @($plan | Where-Object { $leaveOut -notcontains $_.Name })
  foreach ($c in $leaveOut) { Write-Host "NOT RUN category=$c (-ExcludeCategories)" -ForegroundColor Yellow }
} else {
  $argv1 = @()
  if ($Include) {
    $ri = Resolve-IncludeTokens $Include (Join-Path $PSScriptRoot 'areas')
    if ($ri.Unknown.Count -gt 0) {
      Write-Host "FATAL: -Include selects no test: '$($ri.Unknown -join ', ')' is neither a DUnitX [Category] nor an area folder under $PSScriptRoot\areas (known categories: $($ri.Known -join ', '))" -ForegroundColor Red
      exit 2
    }
    if ($ri.Resolved -ne $Include) { Write-Host "NOTE: -Include '$Include' resolved to categories: $($ri.Resolved)" }
    $Include = $ri.Resolved
    $argv1 += "--include:$Include"
  }
  if ($Run)     { $argv1 += "--run:$Run" }
  $plan += New-Shard $(if ($Include) { $Include } else { $Run }) $argv1
}
if ($PlanOnly) {
  Write-Host ("DLTESTER {0} plan shards={1} jobs={2} mode={3}" -f $Tester, $plan.Count, $(if ($sharded) { $ShardJobs } else { 1 }), $EngineMode)
  foreach ($s in $plan) { Write-Host ("PLAN shard={0} cap={2} argv={1}" -f $s.Name, ($s.Argv -join ' '), $s.CapMin) }
  exit 0
}

if (-not $NoBuild) {
  & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'build_dltester.ps1') -Tester $Tester -Repo $repo
  if ($LASTEXITCODE -ne 0) { Write-Host "FATAL: $Tester did not build" -ForegroundColor Red; exit 2 }
}
if (-not (Test-Path -LiteralPath $testerExe)) { Write-Host "FATAL: $testerExe not found (run build_dltester.ps1)" -ForegroundColor Red; exit 2 }
# 1.68.2: a lane worktree has no engine of its own (third_party\dll-win64 and src\cli\Win64\Debug are untracked build outputs): without -Exe every
# process-route test then fails with the same cryptic 'no engine exe'. Say so once, naming -Exe, and stop.
if (-not $Exe -and -not $env:DLTESTER_ENGINE_EXE) {
  $own = @('src\cli\Win64\Debug\drag-lint.exe', 'third_party\dll-win64\drag-lint.exe') | Where-Object { Test-Path -LiteralPath (Join-Path $repo $_) }
  if (-not $own) { Write-Host "FATAL: no engine under $repo (neither src\cli\Win64\Debug nor third_party\dll-win64 holds drag-lint.exe, as in a lane worktree): pass -Exe <drag-lint.exe> or set DLTESTER_ENGINE_EXE" -ForegroundColor Red; exit 2 }
  # 2.1: the worktree's own build is taken as -Exe (its hermetic copy below), so the run says which engine it judged.
  $Exe = Join-Path $repo @($own)[0]
  Write-Host "NOTE: -Exe omitted: using this worktree's engine $Exe"
}
# 2.1: the pre-1.63 lookup-proof twins (t3s2 X6) need an old engine; a run without DRAGLINT_OLD_EXE showed them red for that alone.
# a READ-ONLY released engine, not a scratch dir: built from the system drive so the per-run scratch guard (t4ds4) does not read it as a fixed scratch path
$oldExeDefault = Join-Path $env:SystemDrive 'TEMP\rel-1.62.0-alpha\drag-lint-v1.62.0-alpha-win64\drag-lint.exe'   # exe-freshness: absent (an OLD released engine, optional; not a target of this run)
if (-not $env:DRAGLINT_OLD_EXE -and (Test-Path -LiteralPath $oldExeDefault -PathType Leaf)) {
  $env:DRAGLINT_OLD_EXE = $oldExeDefault
  Write-Host "NOTE: DRAGLINT_OLD_EXE unset: using $oldExeDefault"
}
# 1.69: the engine the caller asked for must exist. Without this the tester used the tree's own build and the run judged another engine.
$asked = if ($Exe) { $Exe } else { $env:DLTESTER_ENGINE_EXE }
if ($asked -and -not (Test-Path -LiteralPath $asked -PathType Leaf)) { Write-Host "FATAL: engine not found: $asked" -ForegroundColor Red; exit 2 }
# 1.71: an engine without rules\ beside it loads no .scm rule, and hundreds of lint twins then fail (or pass a "no finding" check) for that reason alone.
$engineUsed = if ($asked) { (Resolve-Path -LiteralPath $asked).Path } else { Join-Path $repo @($own)[0] }
$rulesDir = Join-Path (Split-Path -Parent $engineUsed) 'rules'
if (-not (Test-Path -LiteralPath $rulesDir -PathType Container)) { Write-Host "FATAL: no rules folder beside the engine: $rulesDir (engine $engineUsed): copy rules\ there" -ForegroundColor Red; exit 2 }
$work = Join-Path ([IO.Path]::GetTempPath()) ("dltester-run-{0}-{1}" -f $PID, [guid]::NewGuid().ToString('N').Substring(0, 8))
[void][IO.Directory]::CreateDirectory($work)
# A machine drag-lint.json beside -Exe would outrank the ported guards' fixtures (DLT.Ps2607a.HermeticEngineGuard H1): run a manifest-less copy.
# TEMPISO 1.70: the copy lives in THIS run's work folder (deleted with it), never the shared %TEMP%\drag-lint-hermetic cache whose
# eviction, run by a parallel lane, deleted the engine of a running DLTester (3888 "names an engine that is not there" in one run).
if ($Exe) {
  . (Join-Path $repo 'tests\autotest\lib\HermeticEngine.ps1')
  try { $env:DLTESTER_ENGINE_EXE = Get-HermeticEngine $Exe -Root $work }
  catch { Write-Host "FATAL: $($_.Exception.Message)" -ForegroundColor Red; try { [IO.Directory]::Delete($work, $true) } catch { $null = $_ }; exit 2 }
}
Write-Host ("NOTE: process-route engine: {0}; mode={1}{2}" -f $(if ($env:DLTESTER_ENGINE_EXE) { $env:DLTESTER_ENGINE_EXE } else { "this tree's build" }), $EngineMode, $(if ($EngineMode -eq 'inproc') { ' (TDLEngine.Run tests the engine code linked into the tester)' } else { '' }))
$p4Dir = ''
if ($p4Run) {
  if ($env:DLTESTER_P4_RESULTS) {
    $p4File = $env:DLTESTER_P4_RESULTS
    if (Test-Path -LiteralPath $p4File) { [IO.File]::Delete($p4File) }  # evidence of another build is no evidence
  } else {
    $p4Dir = Join-Path ([IO.Path]::GetTempPath()) "dltester-exe-$PID"
    [void][IO.Directory]::CreateDirectory($p4Dir)
    $p4File = Join-Path $p4Dir 'results.tsv'
  }
  $env:DLTESTER_P4_RESULTS = $p4File
  $env:DLTESTER_RESULTS = $p4File
  Write-Host "DLTESTER $Tester mode=exe P4 evidence: $p4File (shard $parityShard runs last)"
}

if ($sharded) {
  # ---------------- SHARDED: one process per category + the catch-all, ShardJobs in flight ----------------
  $running = New-Object System.Collections.Generic.List[object]
  try {
    if ($ShardJobs -lt 1) { $ShardJobs = 1 }
    $queue = New-Object System.Collections.Generic.Queue[object]
    $n = 0
    foreach ($s in $plan) {
      $n++
      $s.Dir = Join-Path $work ('s{0:D2}' -f $n)
      [void][IO.Directory]::CreateDirectory($s.Dir)
      $s.Xml = Join-Path $s.Dir 'results.xml'
      $s.Log = Join-Path $s.Dir 'console.log'
      $queue.Enqueue($s)
    }
    $wall = [Diagnostics.Stopwatch]::StartNew()
    $tTests = 0; $tPass = 0; $tFail = 0; $tSkip = 0; $worst = 0
    # INTFIX-167: a shard that ends without XML (died at start, killed at the cap) is ONE failed test in the totals --
    # how many tests it would have run is unknown -- never silently missing from shard=all tests= fail=.
    function Add-DeadShard([string]$pName, [string]$pWhy) {
      Write-Host ("[FAIL] {0} shard={1}  {2}: its tests did not run (counted as 1 failed test)" -f $Tester, $pName, $pWhy) -ForegroundColor Red
      $script:tTests++; $script:tFail++
    }
    while ($queue.Count -gt 0 -or $running.Count -gt 0) {
      while ($queue.Count -gt 0 -and $running.Count -lt $ShardJobs) {
        if ($p4Run -and $queue.Peek().Name -eq $parityShard -and $running.Count -gt 0) { break }  # P4 reads what the others wrote
        $s = $queue.Dequeue()
        $argv = @('--exitbehavior:Continue', "--xml:$($s.Xml)") + $s.Argv
        $s.Sw = [Diagnostics.Stopwatch]::StartNew()
        # Neutral cwd: no drag-lint.json above it.
        $s.P = Start-Process -FilePath $testerExe -ArgumentList $argv -WorkingDirectory $s.Dir -NoNewWindow -PassThru `
                 -RedirectStandardOutput $s.Log -RedirectStandardError "$($s.Log).err"
        $null = $s.P.Handle
        $running.Add($s)
      }
      foreach ($s in $running.ToArray()) {
        $timedOut = $false
        if (-not $s.P.WaitForExit(250)) {
          if ($s.Sw.Elapsed.TotalMinutes -lt $s.CapMin) { continue }
          & taskkill.exe /T /F /PID $s.P.Id | Out-Null
          $timedOut = $true
        }
        [void]$running.Remove($s)
        if ($timedOut) {
          Write-Host "FATAL: $Tester shard=$($s.Name) exceeded $($s.CapMin) min (killed with its tree)" -ForegroundColor Red
          Add-DeadShard $s.Name "killed at the $($s.CapMin) min cap"
          $worst = 2; continue
        }
        $code = $s.P.ExitCode
        if (-not (Test-Path -LiteralPath $s.Xml)) {
          Write-Host "FATAL: $Tester shard=$($s.Name) exit=$code wrote no XML" -ForegroundColor Red
          Get-Content -LiteralPath $s.Log, "$($s.Log).err" -ErrorAction SilentlyContinue | Select-Object -Last 15 | ForEach-Object { Write-Host "  $_" }
          Add-DeadShard $s.Name "exit=$code, wrote no XML"
          $worst = 2; continue
        }
        [xml]$doc = [IO.File]::ReadAllText($s.Xml)
        $r = Write-TestCases $doc (Get-SkippedTests "$($s.Log).err")
        $st = $r.Pass + $r.Fail + $r.Skip
        Write-Host ("DLTESTER {0} shard={1} tests={2} pass={3} fail={4} seconds={5:N1} skip={6}" -f $Tester, $s.Name, $st, $r.Pass, $r.Fail, $s.Sw.Elapsed.TotalSeconds, $r.Skip)
        $tTests += $st; $tPass += $r.Pass; $tFail += $r.Fail; $tSkip += $r.Skip
        if (($r.Fail -gt 0) -or ($code -ne 0)) {
          Write-Host "FAIL: shard '$($s.Name)' (exit=$code fail=$($r.Fail))" -ForegroundColor Red
          if ($worst -lt 1) { $worst = 1 }
        }
      }
    }
    # AREAREG25: a full run has complete results; the area-registration guard checks that no area folder ran 0 tests
    # (tests\dltester\AREAREG-ALLOW.tsv lists the ones allowed to, with a reason). Only here: a filtered run has no full report.
    if ($p4Run -and (Test-Path -LiteralPath $p4File)) {
      $env:DLTESTER_AREAREG_REPORT = $p4File
      $arLog = Join-Path $work 'areareg.log'
      $arP = Start-Process -FilePath $testerExe -ArgumentList @('--exitbehavior:Continue', '--run:DLT.SelfTest.AreaReg.TDLAreaRegCases.NoAreaRanZeroTestsInTheBatteryReport') `
               -WorkingDirectory $work -NoNewWindow -PassThru -Wait -RedirectStandardOutput $arLog -RedirectStandardError "$arLog.err"
      if ($arP.ExitCode -ne 0) {
        Write-Host "[FAIL] $Tester areareg: an area ran 0 tests in this run (see AREAREG-ALLOW.tsv)" -ForegroundColor Red
        Get-Content -LiteralPath $arLog -ErrorAction SilentlyContinue | Select-String 'Message:' | ForEach-Object { Write-Host "  $($_.Line.Trim())" }
        $tTests++; $tFail++; if ($worst -lt 1) { $worst = 1 }
      }
    }
    Write-Host ("DLTESTER {0} shard=all tests={1} pass={2} fail={3} seconds={4:N1} skip={5}" -f $Tester, $tTests, $tPass, $tFail, $wall.Elapsed.TotalSeconds, $tSkip)
    # Positive control: a run that executed nothing is a broken filter, not a pass.
    if ($tTests -eq 0) { Write-Host "FAIL: shard 'all' selected no test" -ForegroundColor Red; if ($worst -lt 1) { $worst = 1 } }
    if ($worst -eq 0) { Write-Host 'PASS' -ForegroundColor Green } else { Write-Host 'FAIL' -ForegroundColor Red }
    if ($p4Dir) {
      if ($worst -eq 0) { try { [IO.Directory]::Delete($p4Dir, $true) } catch { $null = $_ } }
      else { Write-Host "  results and failures.log of this run: $p4Dir" }
    }
    exit $worst
  } finally {
    foreach ($s in $running.ToArray()) { try { if (-not $s.P.HasExited) { & taskkill.exe /T /F /PID $s.P.Id | Out-Null } } catch { $null = $_ } }
    if ($env:DL_KEEP_WORKDIR -ne '1') { try { [IO.Directory]::Delete($work, $true) } catch { $null = $_ } }
  }
}

# ---------------- FILTERED: one process, one shard (unchanged) ----------------
try {
  $xml = Join-Path $work 'results.xml'
  $argv = @('--exitbehavior:Continue', "--xml:$xml")
  if ($Include) { $argv += "--include:$Include" }
  if ($Run)     { $argv += "--run:$Run" }
  $shard = if ($Include) { $Include } else { $Run }
  $log = Join-Path $work 'console.log'
  $sw = [Diagnostics.Stopwatch]::StartNew()
  # Neutral cwd: no drag-lint.json above it.
  $p = Start-Process -FilePath $testerExe -ArgumentList $argv -WorkingDirectory $work -NoNewWindow -PassThru `
         -RedirectStandardOutput $log -RedirectStandardError "$log.err"
  $null = $p.Handle
  if (-not $p.WaitForExit($TimeoutMin * 60 * 1000)) {
    & taskkill.exe /T /F /PID $p.Id | Out-Null
    Write-Host "FATAL: $Tester shard=$shard exceeded $TimeoutMin min (killed with its tree)" -ForegroundColor Red
    exit 2
  }
  $code = $p.ExitCode
  if (-not (Test-Path -LiteralPath $xml)) {
    Write-Host "FATAL: $Tester exit=$code wrote no XML" -ForegroundColor Red
    Get-Content -LiteralPath $log, "$log.err" -ErrorAction SilentlyContinue | Select-Object -Last 15 | ForEach-Object { Write-Host "  $_" }
    exit 2
  }
  [xml]$doc = [IO.File]::ReadAllText($xml)
  $r = Write-TestCases $doc (Get-SkippedTests "$log.err")
  $pass = $r.Pass; $fail = $r.Fail
  $total = $pass + $fail + $r.Skip
  # A passing test can still have a line for the reader ("DLT.Note: ", stderr): the version guard's re-pin line after a bump.
  [IO.File]::ReadAllLines("$log.err") | Where-Object { $_.StartsWith('DLT.Note: ') } | ForEach-Object { Write-Host $_ -ForegroundColor Yellow }
  Write-Host ("DLTESTER {0} shard={1} tests={2} pass={3} fail={4} seconds={5:N1} skip={6}" -f $Tester, $shard, $total, $pass, $fail, $sw.Elapsed.TotalSeconds, $r.Skip)
  # Positive control: a shard that ran nothing is a broken filter, not a pass.
  if ($total -eq 0) {
    # The category resolved (a typo was stopped above), so the SOURCES declare it but the exe ran none of it: say which cause.
    Write-Host "FAIL: shard '$shard' selected no test: the category is declared under areas\ but $Tester.exe holds no test of it -- the exe is stale or the area manifest is not linked in $Tester.dpr (rebuild without -NoBuild; an unregistered area runs 0 tests)" -ForegroundColor Red
    exit 1
  }
  if (($fail -gt 0) -or ($code -ne 0)) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
  Write-Host 'PASS' -ForegroundColor Green
  exit 0
} finally {
  if ($env:DL_KEEP_WORKDIR -ne '1') { try { [IO.Directory]::Delete($work, $true) } catch { $null = $_ } }
}
