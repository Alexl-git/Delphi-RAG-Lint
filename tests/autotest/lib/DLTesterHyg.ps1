<#
  DLTesterHyg.ps1 -- shared helpers of the run_v166_DTEST_HYG_* guards (1.66 lane DTEST-HYG,
  docs\PLAN-dltester-temp-hygiene-and-progress.md section 4).

  Every guard runs DLTester1.exe inside a SANDBOX: TEMP/TMP of the child point at
  <sandbox>\temp, DLTESTER_TEMP at <sandbox>\dlt and DLTESTER_RESULTS at <sandbox>\dlt\results.tsv,
  so what the run leaves behind is attributable to it alone (other lanes write to C:\TEMP at
  the same time). The sandbox is %TEMP%\dltester\hygguard-<tag>-<guid>-<pid> and is deleted by
  Remove-HygSandbox.
#>

function Get-HygRepo { (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path }

function Get-HygExe {
  param([string]$Repo)
  Join-Path $Repo 'tests\dltester\Win64\Debug\DLTester1.exe'
}

function Invoke-HygBuild {
  param([string]$Repo)
  & pwsh -NoProfile -File (Join-Path $Repo 'tests\dltester\build_dltester.ps1') -Tester DLTester1 -Repo $Repo | Out-Null
  return ($LASTEXITCODE -eq 0)
}

function New-HygSandbox {
  param([string]$Tag)
  # Under the DLTester base (%TEMP%\dltester), named like a run root of THIS pid: no new top-level TEMP item,
  # and a guard that dies leaves a folder the next DLTester start sweeps (dead pid, older than 1 h).
  # Not under the user-profile temp (AppData\Local\Temp): the engine applies no autofix there (fix area FAILs).
  $base = Join-Path $env:TEMP 'dltester'
  $root = Join-Path $base ("hygguard-{0}-{1}-{2}" -f $Tag, [guid]::NewGuid().ToString('N').Substring(0, 8), $PID)
  foreach ($d in @($root, (Join-Path $root 'temp'), (Join-Path $root 'dlt'))) { [void][IO.Directory]::CreateDirectory($d) }
  [pscustomobject]@{
    Root    = $root
    Temp    = Join-Path $root 'temp'
    Dlt     = Join-Path $root 'dlt'
    Results = Join-Path $root 'dlt\results.tsv'
    Xml     = Join-Path $root 'results.xml'
    Out     = Join-Path $root 'console.out'
    Err     = Join-Path $root 'console.err'
  }
}

function Remove-HygSandbox {
  param($Sandbox)
  if ($Sandbox -and (Test-Path -LiteralPath $Sandbox.Root)) {
    try { [IO.Directory]::Delete($Sandbox.Root, $true) } catch { Write-Host "  (sandbox not removed: $($_.Exception.Message))" }
  }
}

# Starts DLTester1 in the sandbox. Returns the Process (already started); -Wait waits for it.
function Start-HygTester {
  param($Sandbox, [string]$Exe, [string[]]$TesterArgs, [hashtable]$ExtraEnv = @{}, [switch]$Wait, [int]$TimeoutSec = 900)
  $psi = [Diagnostics.ProcessStartInfo]::new($Exe)
  foreach ($a in $TesterArgs) { [void]$psi.ArgumentList.Add($a) }
  $psi.WorkingDirectory = $Sandbox.Root
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.Environment['TEMP'] = $Sandbox.Temp
  $psi.Environment['TMP'] = $Sandbox.Temp
  $psi.Environment['DLTESTER_TEMP'] = $Sandbox.Dlt
  $psi.Environment['DLTESTER_RESULTS'] = $Sandbox.Results
  foreach ($k in @('DLTESTER_PLANT_LEAK', 'DLTESTER_HYG_SLOW_MS', 'DLTESTER_KEEP_TEMP')) { [void]$psi.Environment.Remove($k) }
  foreach ($k in $ExtraEnv.Keys) { $psi.Environment[$k] = [string]$ExtraEnv[$k] }
  $p = [Diagnostics.Process]::Start($psi)
  $outTask = $p.StandardOutput.ReadToEndAsync()
  $errTask = $p.StandardError.ReadToEndAsync()
  $p | Add-Member -NotePropertyName OutTask -NotePropertyValue $outTask
  $p | Add-Member -NotePropertyName ErrTask -NotePropertyValue $errTask
  if ($Wait) {
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { & taskkill.exe /T /F /PID $p.Id | Out-Null; throw "DLTester1 exceeded $TimeoutSec s" }
    $p.WaitForExit()
    [IO.File]::WriteAllText($Sandbox.Out, $outTask.Result)
    [IO.File]::WriteAllText($Sandbox.Err, $errTask.Result)
  }
  return $p
}

# Top-level names of a folder (files and folders, hidden included).
function Get-TopNames {
  param([string]$Dir)
  if (-not (Test-Path -LiteralPath $Dir)) { return @() }
  @(Get-ChildItem -LiteralPath $Dir -Force | ForEach-Object Name)
}
