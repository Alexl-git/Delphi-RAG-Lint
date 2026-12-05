# GH #25 (1.66): `info` said verdict: current while indexed files had changed since the build.
# Now a changed file gives verdict files-changed (with the reindex remedy) and every readable
# indexes[] entry carries stale_files. Positive controls: fresh index and a reindexed one stay current, stale_files 0.
param([string]$Exe = '', [string]$WorkDir = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) ("dl-v166-gh25-" + $PID) }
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
  Write-Unit 'UA.pas' @"
unit UA;

interface

procedure PA;

implementation

procedure PA;
begin
end;

end.
"@
  Check 'index exits 0' ((Invoke-DL @('index', $src, '--db', $db)).Code -eq 0)
  $j = (Invoke-DL @('info', '--json', '--db', $db)).Out | ConvertFrom-Json | ForEach-Object { $_ }
  Check 'control: fresh index verdict current' ($j.indexes[0].verdict -eq 'current') $j.indexes[0].verdict
  Check 'control: fresh index stale_files 0' ($j.indexes[0].stale_files -eq 0) "$($j.indexes[0].stale_files)"
  $ua = Join-Path $src 'UA.pas'
  [IO.File]::WriteAllText($ua, "{ a }`r`n{ b }`r`n{ c }`r`n{ d }`r`n" + [IO.File]::ReadAllText($ua), [Text.Encoding]::ASCII)
  [IO.File]::SetLastWriteTimeUtc($ua, [DateTime]::UtcNow.AddMinutes(5))
  $r = Invoke-DL @('info', '--json', '--db', $db); $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ }
  Check 'changed file: verdict files-changed' ($j.indexes[0].verdict -eq 'files-changed') $j.indexes[0].verdict
  Check 'changed file: stale_files 1' ($j.indexes[0].stale_files -eq 1) "$($j.indexes[0].stale_files)"
  Check 'changed file: remedy names index' ("$($j.indexes[0].remedy)" -match 'index ') "$($j.indexes[0].remedy)"
  Check 'changed file: info exit 0' ($r.Code -eq 0) "$($r.Code)"
  $t = Invoke-DL @('info', '--db', $db)
  Check 'text form: verdict files-changed' ($t.Out -match 'verdict: files-changed') $t.Out
  Check 'text form: remedy line' ($t.Out -match '(?m)^\s+remedy: .*index ') $t.Out
  Check 'reindex exits 0' ((Invoke-DL @('index', $src, '--db', $db)).Code -eq 0)
  $j = (Invoke-DL @('info', '--json', '--db', $db)).Out | ConvertFrom-Json | ForEach-Object { $_ }
  Check 'control: after reindex verdict current' ($j.indexes[0].verdict -eq 'current') $j.indexes[0].verdict
  Check 'control: after reindex stale_files 0' ($j.indexes[0].stale_files -eq 0) "$($j.indexes[0].stale_files)"
} finally { if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) } }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }