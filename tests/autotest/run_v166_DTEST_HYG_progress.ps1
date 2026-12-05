<#
  run_v166_DTEST_HYG_progress.ps1 -- 1.66 lane DTEST-HYG, PLAN-dltester-temp-hygiene-and-progress
  section 4 "Progress": `DLTester1 --status` during a run returns done < total and a live current
  test; after the run it reports nothing running. Also the pipe's `stop`: the run ends with
  exit 4, a RUN-END line saying exit=4, and its run root deleted.

  Runs the hygplant category (sandboxed, lib\DLTesterHyg.ps1) with DLTESTER_HYG_SLOW_MS so the
  run lives long enough to be asked. One bounded wait per step (progress.json appears / exit).

  Positive controls: the "running" checker applied to the AFTER-run answer must report a
  problem, and the run that was NOT stopped must not exit 4.
#>
[CmdletBinding()]
param([switch]$NoBuild, [int]$SlowMs = 1500)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
. (Join-Path $PSScriptRoot 'lib\DLTesterHyg.ps1')
if (-not $NoBuild -and -not (Invoke-HygBuild $repo)) { Write-Host 'FAIL: DLTester1 did not build' -ForegroundColor Red; exit 2 }
$exe = Get-HygExe $repo
if (-not (Test-Path -LiteralPath $exe)) { Write-Host "FAIL: $exe not found" -ForegroundColor Red; exit 2 }

# `--status [--pid N]` with the sandbox's DLTESTER_TEMP; returns @{ Exit; Lines }.
function Invoke-Status {
  param($Sandbox, [int]$TesterPid)
  $a = @('--status'); if ($TesterPid) { $a += @('--pid', "$TesterPid") }
  $p = Start-HygTester -Sandbox $Sandbox -Exe $exe -TesterArgs $a -Wait -TimeoutSec 60
  @{ Exit = $p.ExitCode; Lines = @(([IO.File]::ReadAllText($Sandbox.Out) -split "`r?`n") | Where-Object { $_ }) }
}

# Problems with a status answer that should describe a LIVE run of pid $TesterPid.
function Test-Running {
  param($Status, [int]$TesterPid)
  $pr = New-Object System.Collections.Generic.List[string]
  if ($Status.Exit -ne 0) { $pr.Add("--status exit $($Status.Exit) (want 0)") }
  $j = $null
  foreach ($l in $Status.Lines) { try { $o = $l | ConvertFrom-Json | ForEach-Object { $_ }; if ($o.pid -eq $TesterPid) { $j = $o } } catch { $null = $_ } }
  if (-not $j) { $pr.Add("no JSON line for pid $TesterPid in: $($Status.Lines -join ' | ')"); return ,$pr.ToArray() }
  if (-not ($j.done -lt $j.total)) { $pr.Add("done=$($j.done) not < total=$($j.total)") }
  if ([string]::IsNullOrEmpty($j.current)) { $pr.Add('current test empty') }
  if ($j.state -ne 'running') { $pr.Add("state=$($j.state)") }
  return ,$pr.ToArray()
}

function Wait-ProgressFile {
  param($Sandbox, [int]$TesterPid)
  $deadline = (Get-Date).AddSeconds(30)
  while ((Get-Date) -lt $deadline) {
    $f = @(Get-ChildItem -LiteralPath $Sandbox.Dlt -Directory -Filter "*-$TesterPid" -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'progress.json' } | Where-Object { Test-Path -LiteralPath $_ })
    if ($f.Count) {
      $j = Get-Content -LiteralPath $f[0] -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json -ErrorAction SilentlyContinue | ForEach-Object { $_ }
      if ($j -and $j.current) { return $true }
    }
    Start-Sleep -Milliseconds 200
  }
  return $false
}

function Send-PipeRequest {
  param([int]$TesterPid, [string]$Request)
  $c = [IO.Pipes.NamedPipeClientStream]::new('.', "dltester-$TesterPid", [IO.Pipes.PipeDirection]::InOut)
  try {
    $c.Connect(5000)
    $c.ReadMode = [IO.Pipes.PipeTransmissionMode]::Message
    $b = [Text.Encoding]::ASCII.GetBytes($Request)
    $c.Write($b, 0, $b.Length); $c.Flush()
    $buf = New-Object byte[] 65536
    $n = $c.Read($buf, 0, $buf.Length)
    return [Text.Encoding]::ASCII.GetString($buf, 0, $n)
  } finally { $c.Dispose() }
}

$fails = 0
$checks = 0
function Report([string]$Name, [string[]]$Problems, [switch]$WantRed) {
  $script:checks++
  $red = $Problems.Count -gt 0
  if ($red -eq [bool]$WantRed) { Write-Host "[PASS] $Name$(if ($red) { ': RED as expected -- ' + $Problems[0] })" -ForegroundColor Green }
  else { Write-Host "[FAIL] $Name$(if ($red) { ': ' + ($Problems -join '; ') } else { ': stayed GREEN' })" -ForegroundColor Red; $script:fails++ }
}

# --- 1. status during and after a run ---
$sb = New-HygSandbox 'progress'
try {
  $env1 = @{ DLTESTER_HYG_SLOW_MS = "$SlowMs" }
  $run = Start-HygTester -Sandbox $sb -Exe $exe -TesterArgs @('--include:hygplant', '--exitbehavior:Continue') -ExtraEnv $env1
  if (-not (Wait-ProgressFile $sb $run.Id)) { Write-Host 'FAIL: progress.json with a current test never appeared' -ForegroundColor Red; $fails++ }
  $during = Invoke-Status $sb $run.Id
  Write-Host "  --status --pid $($run.Id): $($during.Lines -join ' | ')"
  Report 'status --pid during the run: done < total, live current test' (Test-Running $during $run.Id)
  $scan = Invoke-Status $sb 0
  Report 'status (scan, no pid) during the run finds it' (Test-Running $scan $run.Id)
  if (-not $run.WaitForExit(120000)) { & taskkill.exe /T /F /PID $run.Id | Out-Null; throw 'tester did not end' }
  $run.WaitForExit()
  $code = $run.ExitCode
  $after = Invoke-Status $sb $run.Id
  Write-Host "  after: exit $($after.Exit): $($after.Lines -join ' | ')"
  $pr = @(); if ($after.Exit -ne 1 -or -not ($after.Lines -match 'running=0')) { $pr += "after-run status exit $($after.Exit): $($after.Lines -join ' | ')" }
  Report 'status after the run reports nothing running' $pr
  $afterScan = Invoke-Status $sb 0
  $pr = @(); if ($afterScan.Exit -ne 1) { $pr += "scan after the run exit $($afterScan.Exit)" }
  Report 'status scan after the run reports nothing running' $pr
  Report 'control: the running-checker over the after-run answer is RED' (Test-Running $after $run.Id) -WantRed
  $pr = @(); if ($code -eq 4) { $pr += 'exit 4' }; if ($code -ne 0) { $pr += "exit $code" }
  Report 'control: the run nobody stopped exits 0, not 4' $pr
} finally { Remove-HygSandbox $sb }

# --- 2. stop via the pipe ---
$sb = New-HygSandbox 'stop'
try {
  $run = Start-HygTester -Sandbox $sb -Exe $exe -TesterArgs @('--include:hygplant', '--exitbehavior:Continue') -ExtraEnv @{ DLTESTER_HYG_SLOW_MS = "$SlowMs" }
  if (-not (Wait-ProgressFile $sb $run.Id)) { Write-Host 'FAIL: progress.json never appeared (stop run)' -ForegroundColor Red; $fails++ }
  $ans = Send-PipeRequest $run.Id 'stop'
  $pr = @(); if ($ans -ne '{"stop":"accepted"}') { $pr += "answer: $ans" }
  Report 'pipe stop answered {"stop":"accepted"}' $pr
  if (-not $run.WaitForExit(60000)) { & taskkill.exe /T /F /PID $run.Id | Out-Null; throw 'stopped tester did not end' }
  $run.WaitForExit()
  $pr = @()
  if ($run.ExitCode -ne 4) { $pr += "exit $($run.ExitCode) (want 4)" }
  $last = @([IO.File]::ReadAllLines($sb.Results) | Where-Object { $_ }) | Select-Object -Last 1
  if (-not (($last -split "`t")[4] -eq 'RUN-END' -and $last -match 'exit=4')) { $pr += "last results line: $last" }
  if (-not ($last -match 'total=(\d+)') -or [int]$Matches[1] -ge 5) { $pr += "stopped run should not have run all 5 tests: $last" }
  $left = @(Get-ChildItem -LiteralPath $sb.Dlt -Directory -ErrorAction SilentlyContinue)
  if ($left.Count) { $pr += "run root left: $($left.Name -join ',')" }
  if (Get-TopNames $sb.Temp) { $pr += "TEMP gained: $((Get-TopNames $sb.Temp) -join ',')" }
  Report 'stop: exit 4, RUN-END exit=4 after fewer than all tests, temp cleaned' $pr
} finally { Remove-HygSandbox $sb }

if ($fails -eq 0) { Write-Host "PASS ($checks checks, 2 positive controls RED/GREEN as required)" -ForegroundColor Green; exit 0 }
Write-Host "FAIL ($fails of $checks)" -ForegroundColor Red
exit 1
