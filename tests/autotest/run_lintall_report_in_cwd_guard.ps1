<#
  run_lintall_report_in_cwd_guard.ps1 -- without --output, lint-all writes its lint-report-<date>.txt in
  <temp>\drag-lint\reports\<db base>\: never in the current directory (148 IX), never beside the DB (144 qsmall),
  never beside --project (1.67 TAILS167-LINT T3: that was the source tree; run_v167_TAILS167_LINT.ps1 T3).

  WHY. 144 qsmall ran lint-all against the real src\cli index and found lint-report-20261105.txt in the
  main tree's src\cli\_D-RAG: a report file beside a SHARED database, overwritten by every caller's run
  of the day.

    R1 the report is in <temp>\drag-lint\reports\rep\       (RED before 1.67: it was beside the DB)
    R2 nothing was written in the current directory
    R2b nothing was written beside the DB                   (RED before 1.67)
    R3 CONTROL: --output <file> still writes exactly there

  Scratch only (-WorkDir). pwsh 7.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-report-cwd-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "PASS  $Name  $Detail" } else { Write-Host "FAIL  $Name  $Detail" -ForegroundColor Red; $script:Failed = $true }
}
function Invoke-Engine([string[]]$ArgList, [string]$Cwd) {
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $Exe
  foreach ($a in $ArgList) { $psi.ArgumentList.Add($a) }
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $psi.WorkingDirectory = $Cwd
  $psi.Environment['TEMP'] = $script:Tmp; $psi.Environment['TMP'] = $script:Tmp
  $p = [System.Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
  if (-not $p.WaitForExit(120000)) { try { $p.Kill($true) } catch { } }
  $p.WaitForExit()
  return @{ Code = $p.ExitCode; Text = $o.Result + $e.Result }
}

try {
  if (-not (Test-Path $Exe)) { Write-Host "FATAL: engine not found: $Exe" -ForegroundColor Red; exit 2 }
  $Exe = (Resolve-Path $Exe).Path
  if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  $src = Join-Path $WorkDir 'src'; $dbDir = Join-Path $WorkDir 'shared\_D-RAG'; $cwd = Join-Path $WorkDir 'caller'
  $script:Tmp = Join-Path $WorkDir 'tmp'
  foreach ($d in $src, $dbDir, $cwd, $script:Tmp) { New-Item -ItemType Directory $d -Force | Out-Null }
  $t = "unit RepUnit;`r`n`r`ninterface`r`n`r`nprocedure Noisy;`r`n`r`nimplementation`r`n`r`nprocedure Noisy;`r`nvar`r`n  Unused: Integer;`r`nbegin`r`nend;`r`n`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $src 'RepUnit.pas'), $t, [Text.Encoding]::ASCII)
  $db = Join-Path $dbDir 'rep.sqlite'
  $first = Invoke-Engine @('index', $src, '--db', $db) $WorkDir
  if ($first.Code -ne 0) { Write-Host "FATAL: setup index failed: $($first.Text)" -ForegroundColor Red; exit 2 }
  $stamp = Get-Date -Format 'yyyyMMdd'
  $name = "lint-report-$stamp.txt"

  $r = Invoke-Engine @('lint-all', '--db', $db) $cwd
  Check 'R1 the report is in <temp>\drag-lint\reports\rep' (Test-Path (Join-Path $script:Tmp "drag-lint\reports\rep\$name")) "exit=$($r.Code)"
  Check 'R2 nothing was written in the current directory' (-not (Test-Path (Join-Path $cwd $name))) $cwd
  Check 'R2b nothing was written beside the DB' (-not (Test-Path (Join-Path $dbDir $name))) $dbDir

  $out = Join-Path $WorkDir 'explicit.txt'
  $null = Invoke-Engine @('lint-all', '--db', $db, '--output', $out) $cwd
  Check 'R3 CONTROL: --output writes exactly there' (Test-Path $out) $out
  $rep = Join-Path $WorkDir 'viareport.txt'
  $null = Invoke-Engine @('lint-all', '--db', $db, '--report', $rep) $cwd
  Check 'R4 --report <path> writes exactly there' (Test-Path $rep) $rep
}
finally {
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
if ($script:Failed) { Write-Host 'run_lintall_report_in_cwd_guard: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_lintall_report_in_cwd_guard: PASS'
exit 0
