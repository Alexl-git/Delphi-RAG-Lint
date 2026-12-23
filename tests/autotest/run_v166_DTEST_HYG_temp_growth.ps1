<#
  run_v166_DTEST_HYG_temp_growth.ps1 -- 1.66 lane DTEST-HYG, PLAN-dltester-temp-hygiene-and-progress
  section 4 "Temp-growth": after a DLTester run, TEMP gains no new top-level item and the run root
  <DLTESTER_TEMP>\<runId> is gone.

  The run is sandboxed (lib\DLTesterHyg.ps1): the child's TEMP/TMP point at <sandbox>\temp, so
  whatever it leaves there is ITS leak (other lanes write to C:\TEMP at the same time). The real
  TEMP is still diffed for names that can only be the tester's (dltester*).

  Positive control FIRST: the same run with DLTESTER_PLANT_LEAK=1 (DLT.Hyg.Plant.PlantedLeak writes
  a file straight into the TEMP the tester started with, skipping DLT.Temp) must go RED.
  Then the real check must be GREEN. Exit 0 only when control RED and check GREEN.

  -Include : DUnitX categories of the checked run (default: hyg,hygplant,selftest,doccache,ported;
             '' = the whole tester, ~20 min).
#>
[CmdletBinding()]
param([switch]$NoBuild, [string]$Include = 'hyg,hygplant,selftest,doccache,ported')
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
. (Join-Path $PSScriptRoot 'lib\DLTesterHyg.ps1')
if (-not $NoBuild -and -not (Invoke-HygBuild $repo)) { Write-Host 'FAIL: DLTester1 did not build' -ForegroundColor Red; exit 2 }
$exe = Get-HygExe $repo
if (-not (Test-Path -LiteralPath $exe)) { Write-Host "FAIL: $exe not found" -ForegroundColor Red; exit 2 }

# Returns the list of problems of one sandboxed run (empty = clean).
function Test-TempGrowth {
  param([string]$Categories, [hashtable]$ExtraEnv)
  $sb = New-HygSandbox 'growth'
  try {
    $realTemp = $env:TEMP
    $realBefore = Get-TopNames $realTemp
    $targs = @('--exitbehavior:Continue', "--xml:$($sb.Xml)")
    if ($Categories) { $targs += "--include:$Categories" }
    $p = Start-HygTester -Sandbox $sb -Exe $exe -TesterArgs $targs -ExtraEnv $ExtraEnv -Wait -TimeoutSec 2400
    $problems = New-Object System.Collections.Generic.List[string]
    if ($p.ExitCode -ne 0) {
      $why = @(Get-Content -LiteralPath $sb.Out | Select-String 'Test (Failed|Errored) :' | Select-Object -First 3 | ForEach-Object { $_.Line.Trim() }) -join ' | '
      $problems.Add("tester exit $($p.ExitCode): $why")
    }
    # INTPS24: an EurekaLog-built tester (and its exit cleaner, which outlives it by a moment) holds a <32 hex>.tmp in
    # its start TEMP (EurekaLog's own FILE_FLAG_DELETE_ON_CLOSE file) until the process ends. Such a name gets the same
    # 15 s as the run root below to disappear; if it is still there after that it IS a leak and is reported.
    $elDeadline = (Get-Date).AddSeconds(15)
    while ((@(Get-TopNames $sb.Temp) | Where-Object { $_ -match '^[0-9A-F]{32}\.tmp$' }).Count -gt 0 -and (Get-Date) -lt $elDeadline) { Start-Sleep -Milliseconds 500 }
    foreach ($n in (Get-TopNames $sb.Temp)) { $problems.Add("TEMP gained top-level item: $n") }
    # A root the tester's own handles kept alive is deleted by its exit cleaner a moment after exit.
    $deadline = (Get-Date).AddSeconds(15)
    while (@(Get-ChildItem -LiteralPath $sb.Dlt -Directory -Force -ErrorAction SilentlyContinue).Count -gt 0 -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 250 }
    foreach ($d in @(Get-ChildItem -LiteralPath $sb.Dlt -Directory -Force -ErrorAction SilentlyContinue)) { $problems.Add("run root not deleted: $($d.Name)") }
    $realNew = @(Get-TopNames $realTemp | Where-Object { ($realBefore -notcontains $_) -and ($_ -like 'dltester*') })
    foreach ($n in $realNew) { $problems.Add("real TEMP gained tester item: $n") }
    if (-not (Test-Path -LiteralPath $sb.Results)) { $problems.Add('no results.tsv written (the run did not reach the hygiene logger)') }
    return ,$problems.ToArray()
  } finally {
    # The planted leak escapes the sandbox only when the plant ignores TEMP: clean the real one too.
    Get-ChildItem -LiteralPath $env:TEMP -Filter 'dltester-plant-leak-*' -Force -ErrorAction SilentlyContinue | ForEach-Object { [IO.File]::Delete($_.FullName) }
    Remove-HygSandbox $sb
  }
}

$fails = 0
Write-Host '--- positive control: DLTESTER_PLANT_LEAK=1 must be RED'
$ctrl = Test-TempGrowth -Categories 'hygplant' -ExtraEnv @{ DLTESTER_PLANT_LEAK = '1' }
if ($ctrl.Count -gt 0 -and ($ctrl -join "`n") -match 'dltester-plant-leak-') {
  Write-Host "[PASS] control RED: $($ctrl -join '; ')" -ForegroundColor Green
} else {
  Write-Host "[FAIL] control stayed GREEN -- the guard cannot see a leak ($($ctrl -join '; '))" -ForegroundColor Red; $fails++
}

Write-Host "--- check: include=$(if ($Include) { $Include } else { '(all)' })"
$real = Test-TempGrowth -Categories $Include -ExtraEnv @{}
if ($real.Count -eq 0) { Write-Host '[PASS] no TEMP growth, run root gone' -ForegroundColor Green }
else { foreach ($m in $real) { Write-Host "[FAIL] $m" -ForegroundColor Red }; $fails++ }

if ($fails -eq 0) { Write-Host 'PASS (2 checks: control RED, run clean)' -ForegroundColor Green; exit 0 }
Write-Host "FAIL ($fails of 2)" -ForegroundColor Red
exit 1
