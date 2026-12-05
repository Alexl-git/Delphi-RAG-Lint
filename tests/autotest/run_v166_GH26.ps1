# GH #26 (1.66): a unit over --max-file-kb was skipped with one stdout SKIP line only.
# Now stderr warns (file + flag), the Done line counts it, and outline / query --name / find-callers
# on it say it was skipped for size. Positive control: --max-file-kb 0 indexes it and everything answers.
param([string]$Exe = '', [string]$WorkDir = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) ("dl-v166-gh26-" + $PID) }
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
  $pad = ('{ ' + ('x' * 1000) + ' }' + "`r`n") * 8
  Write-Unit 'BigU.pas' ("unit BigU;`r`n`r`ninterface`r`n`r`nprocedure BigProc;`r`n`r`nimplementation`r`n`r`n" + $pad + "procedure BigProc;`r`nbegin`r`nend;`r`n`r`nend.`r`n")
  Write-Unit 'SmallU.pas' @"
unit SmallU;

interface

uses BigU;

procedure Go;

implementation

procedure Go;
begin
  BigProc;
end;

end.
"@
  $big = Join-Path $src 'BigU.pas'
  $r = Invoke-DL @('index', $src, '--db', $db, '--max-file-kb', '4')
  Check 'index exits 0' ($r.Code -eq 0) $r.Err
  Check 'control: stdout SKIP line kept' ($r.Out -match 'SKIP .*BigU\.pas') $r.Out
  Check 'stderr warns, naming the file' ($r.Err -match 'warning: .*BigU\.pas') $r.Err
  Check 'stderr warning names --max-file-kb' ($r.Err -match '--max-file-kb') $r.Err
  Check 'Done line counts the size skip' ($r.Out -match 'Done\. Files: \d+,.*1 skipped over the size limit \(4 KB\)') $r.Out
  $o = Invoke-DL @('outline', '--in', $big, '--db', $db)
  Check 'outline: says skipped for size' (($o.Out + $o.Err) -match 'skipped .*size|over the size limit') ($o.Out + $o.Err)
  Check 'outline: names --max-file-kb' (($o.Out + $o.Err) -match '--max-file-kb') ($o.Out + $o.Err)
  $q = Invoke-DL @('query', '--name', 'BigProc', '--exact', '--db', $db)
  Check 'query --name: notes the size skip' ($q.Err -match 'BigU\.pas') $q.Err
  $f = Invoke-DL @('query', 'find-callers', '--name', 'BigProc', '--resolved', '--db', $db)
  Check 'find-callers: no usages --rw hint' ($f.Err -notmatch 'usages --rw') $f.Err
  Check 'find-callers: notes the size skip' ($f.Err -match 'BigU\.pas') $f.Err
  $r = Invoke-DL @('index', $src, '--db', $db, '--max-file-kb', '0')
  Check 'control: --max-file-kb 0 indexes it, no warning' (($r.Code -eq 0) -and ($r.Err -notmatch 'warning: .*BigU\.pas') -and ($r.Out -notmatch 'size limit')) ($r.Out + $r.Err)
  $o = Invoke-DL @('outline', '--in', $big, '--db', $db)
  Check 'control: outline answers after the full index' (($o.Code -eq 0) -and ($o.Out -match 'BigProc')) ($o.Out + $o.Err)
  $f = Invoke-DL @('query', 'find-callers', '--name', 'BigProc', '--resolved', '--db', $db)
  Check 'control: find-callers finds SmallU.Go, no size note' (($f.Out -match 'SmallU\.Go') -and ($f.Err -notmatch 'size')) ($f.Out + $f.Err)
} finally { if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) } }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }