# GH #31 (1.66): query verbs (query find-callers, wiring, ...) printed the lint warning "no drag-lint.json
# found" on every call. Verbs that run no lint rules stay quiet now; lint, lint-all, index and resolve-dbs keep it
# (positive controls). Runs a COPY of the engine with no manifest beside it and APPDATA/cwd outside any config tree.
param([string]$Exe = '', [string]$WorkDir = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) ("dl-v166-gh31-" + $PID) }
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\g8-common.ps1"
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
[void][IO.Directory]::CreateDirectory($WorkDir)
function Invoke-DL([string[]]$DlArgs) {
  $psi = New-Object Diagnostics.ProcessStartInfo $Exe
  foreach ($a in $DlArgs) { $psi.ArgumentList.Add($a) }
  $psi.WorkingDirectory = $WorkDir
  $psi.UseShellExecute = $false; $psi.RedirectStandardError = $true; $psi.RedirectStandardOutput = $true
  $p = [Diagnostics.Process]::Start($psi)
  $outTask = $p.StandardOutput.ReadToEndAsync(); $err = $p.StandardError.ReadToEnd()
  $p.WaitForExit()
  return [pscustomobject]@{ Out = $outTask.Result; Err = $err; Code = $p.ExitCode }
}
function Write-Unit([string]$Name, [string]$Text) { [IO.File]::WriteAllText((Join-Path $src $Name), $Text.Replace("`r`n", "`n").Replace("`n", "`r`n"), [Text.Encoding]::ASCII) }
$src = Join-Path $WorkDir 'src'
[void][IO.Directory]::CreateDirectory($src)
$db = Join-Path $WorkDir 'fx.sqlite'
try {
  $engDir = Join-Path $WorkDir 'engine'; $appData = Join-Path $WorkDir 'appdata'
  foreach ($d in $engDir, $appData) { [void][IO.Directory]::CreateDirectory($d) }
  foreach ($f in Get-ChildItem (Split-Path $Exe -Parent) -File | Where-Object { $_.Extension -in '.exe', '.dll' }) { [IO.File]::Copy($f.FullName, (Join-Path $engDir $f.Name), $true) }
  $Exe = Join-Path $engDir 'drag-lint.exe'
  function Invoke-Bare([string[]]$DlArgs) {
    $psi = New-Object Diagnostics.ProcessStartInfo $Exe
    foreach ($a in $DlArgs) { $psi.ArgumentList.Add($a) }
    $psi.WorkingDirectory = $WorkDir
    $psi.UseShellExecute = $false; $psi.RedirectStandardError = $true; $psi.RedirectStandardOutput = $true
    $psi.Environment['APPDATA'] = $appData; [void]$psi.Environment.Remove('DRAGLINT_MANIFEST')
    $p = [Diagnostics.Process]::Start($psi)
    $outTask = $p.StandardOutput.ReadToEndAsync(); $err = $p.StandardError.ReadToEnd(); $p.WaitForExit()
    return [pscustomobject]@{ Out = $outTask.Result; Err = $err; Code = $p.ExitCode }
  }
  if ($WorkDir -like 'C:\Projects*') { Write-Host 'SKIP: work dir under C:\Projects'; exit 0 }
  Write-Unit 'UA.pas' "unit UA;`r`n`r`ninterface`r`n`r`nprocedure PA;`r`n`r`nimplementation`r`n`r`nprocedure PA;`r`nbegin`r`nend;`r`n`r`nend.`r`n"
  $warn = 'no drag-lint\.json found'
  $r = Invoke-Bare @('index', $src, '--db', $db)
  Check 'control: index keeps the warning' (($r.Code -eq 0) -and ($r.Err -match $warn)) $r.Err
  foreach ($q in @(@('query', 'find-callers', '--name', 'PA'), @('query', 'find-callers', '--name', 'PA', '--resolved'), @('wiring', '--qname', 'UA.PA'), @('query', '--name', 'PA'), @('outline', '--in', (Join-Path $src 'UA.pas')), @('usages', '--name', 'PA'), @('context', '--task', 'modify UA.PA'))) {
    $r = Invoke-Bare ($q + @('--db', $db))
    Check "$($q[0..1] -join ' '): no manifest warning" ($r.Err -notmatch $warn) $r.Err
  }
  $r = Invoke-Bare @('lint', (Join-Path $src 'UA.pas'), '--db', $db)
  Check 'control: lint keeps the warning' ($r.Err -match $warn) $r.Err
  $r = Invoke-Bare @('lint-all', '--db', $db)
  Check 'control: lint-all keeps the warning' ($r.Err -match $warn) $r.Err
} finally { if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) } }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }