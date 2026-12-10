<#
  run_v166_DTEST_HYG_results.ps1 -- 1.66 lane DTEST-HYG, PLAN-dltester-temp-hygiene-and-progress
  section 4 "Results": every test that ran has exactly one results.tsv line, and the RUN-END
  counts match the lines.

  Runs DLTester1 (sandboxed, lib\DLTesterHyg.ps1) with --xml, then checks the run's lines in
  results.tsv (selected by the runId of its RUN-START line) against the NUnit XML test cases.

  Positive controls: the same checker over three doctored copies of the run's lines -- one test
  line dropped, one duplicated, the RUN-END total off by one -- must each report a problem.
  Exit 0 only when the real run is clean and all three controls are RED.
#>
[CmdletBinding()]
param([switch]$NoBuild, [string]$Include = 'hyg,hygplant,selftest')
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
. (Join-Path $PSScriptRoot 'lib\DLTesterHyg.ps1')
if (-not $NoBuild -and -not (Invoke-HygBuild $repo)) { Write-Host 'FAIL: DLTester1 did not build' -ForegroundColor Red; exit 2 }
$exe = Get-HygExe $repo
if (-not (Test-Path -LiteralPath $exe)) { Write-Host "FAIL: $exe not found" -ForegroundColor Red; exit 2 }

# Problems of one run's lines against the XML test keys ('Fixture.Test').
function Test-ResultLines {
  param([string[]]$Lines, [string[]]$XmlKeys)
  $problems = New-Object System.Collections.Generic.List[string]
  $cols = @($Lines | ForEach-Object { , ($_ -split "`t") })
  # 1.68 GATE-B: a tester's test lines carry 2 more columns (engine_spawns, engine_inproc); RUN lines keep 8.
  $bad = @($cols | Where-Object { $_.Count -ne 8 -and $_.Count -ne 10 })
  if ($bad.Count) { $problems.Add("$($bad.Count) line(s) without 8 or 10 columns") }
  $tests = @($cols | Where-Object { ($_.Count -eq 8 -or $_.Count -eq 10) -and $_[4] -notin 'RUN-START', 'RUN-END' })
  $starts = @($cols | Where-Object { $_[4] -eq 'RUN-START' })
  $ends = @($cols | Where-Object { $_[4] -eq 'RUN-END' })
  if ($starts.Count -ne 1) { $problems.Add("RUN-START lines: $($starts.Count) (want 1)") }
  if ($ends.Count -ne 1) { $problems.Add("RUN-END lines: $($ends.Count) (want 1)") }
  foreach ($k in $XmlKeys) {
    $n = @($tests | Where-Object { $_[4].EndsWith(".$k") }).Count
    if ($n -ne 1) { $problems.Add("$k has $n results line(s) (want 1)") }
  }
  if ($tests.Count -ne $XmlKeys.Count) { $problems.Add("test lines $($tests.Count) <> XML test cases $($XmlKeys.Count)") }
  if ($ends.Count -eq 1) {
    $m = [regex]::Match($ends[0][7], 'total=(\d+) pass=(\d+) fail=(\d+) skip=(\d+)')
    if (-not $m.Success) { $problems.Add("RUN-END message unreadable: $($ends[0][7])") }
    else {
      $want = @{ total = $tests.Count
                 pass = @($tests | Where-Object { $_[5] -eq 'PASS' }).Count
                 fail = @($tests | Where-Object { $_[5] -eq 'FAIL' }).Count
                 skip = @($tests | Where-Object { $_[5] -eq 'SKIP' }).Count }
      $i = 1
      foreach ($f in 'total', 'pass', 'fail', 'skip') {
        if ([int]$m.Groups[$i].Value -ne $want[$f]) { $problems.Add("RUN-END $f=$($m.Groups[$i].Value) but lines say $($want[$f])") }
        $i++
      }
    }
  }
  return ,$problems.ToArray()
}

$sb = New-HygSandbox 'results'
$fails = 0
try {
  $targs = @('--exitbehavior:Continue', "--xml:$($sb.Xml)", "--include:$Include")
  $p = Start-HygTester -Sandbox $sb -Exe $exe -TesterArgs $targs -Wait -TimeoutSec 1800
  if (-not (Test-Path -LiteralPath $sb.Xml) -or -not (Test-Path -LiteralPath $sb.Results)) {
    Write-Host "FAIL: exit $($p.ExitCode), no XML or no results.tsv" -ForegroundColor Red; exit 2
  }
  [xml]$doc = [IO.File]::ReadAllText($sb.Xml)
  $keys = @(foreach ($tc in @($doc.SelectNodes('//test-case'))) {
    $suite = $tc.SelectSingleNode('ancestor::test-suite[1]')
    "$($suite.name).$($tc.name)"
  })
  $all = [IO.File]::ReadAllLines($sb.Results) | Where-Object { $_ }
  $runId = (@($all | Where-Object { ($_ -split "`t")[4] -eq 'RUN-START' }) | Select-Object -Last 1) -split "`t" | Select-Object -Index 1
  $lines = @($all | Where-Object { ($_ -split "`t")[1] -eq $runId })
  Write-Host "run $runId : $($lines.Count) line(s), $($keys.Count) XML test case(s), exit $($p.ExitCode)"

  if ($keys.Count -eq 0) { Write-Host '[FAIL] the XML holds no test case (vacuous run)' -ForegroundColor Red; $fails++ }
  $real = Test-ResultLines -Lines $lines -XmlKeys $keys
  if ($real.Count -eq 0) { Write-Host '[PASS] one line per test, RUN-END counts match' -ForegroundColor Green }
  else { foreach ($m in $real) { Write-Host "[FAIL] $m" -ForegroundColor Red }; $fails++ }

  $testIdx = @(for ($i = 0; $i -lt $lines.Count; $i++) { if (($lines[$i] -split "`t")[4] -notin 'RUN-START', 'RUN-END') { $i } })
  $dropped = @($lines | Where-Object { $_ -ne $lines[$testIdx[0]] })
  $dup = @($lines) + @($lines[$testIdx[0]])
  $offEnd = @($lines | ForEach-Object { if (($_ -split "`t")[4] -eq 'RUN-END') { $_ -replace 'total=(\d+)', { "total=$([int]$_.Groups[1].Value + 1)" } } else { $_ } })
  foreach ($c in @(@{ n = 'dropped line'; l = $dropped }, @{ n = 'duplicated line'; l = $dup }, @{ n = 'RUN-END total+1'; l = $offEnd })) {
    $r = Test-ResultLines -Lines $c.l -XmlKeys $keys
    if ($r.Count -gt 0) { Write-Host "[PASS] control '$($c.n)' RED: $($r[0])" -ForegroundColor Green }
    else { Write-Host "[FAIL] control '$($c.n)' stayed GREEN" -ForegroundColor Red; $fails++ }
  }
} finally {
  Remove-HygSandbox $sb
}
if ($fails -eq 0) { Write-Host 'PASS (4 checks: run clean, 3 controls RED)' -ForegroundColor Green; exit 0 }
Write-Host "FAIL ($fails of 4)" -ForegroundColor Red
exit 1
