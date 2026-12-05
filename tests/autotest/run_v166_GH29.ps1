# GH #29 (1.66): the "Who calls X?" banner said --name TFoo.Bar silently returns 0 (wrong under --resolved),
# and find-callers refused --qname. Now --qname Unit.TClass.Method is accepted (resolved form) and the banner
# says --resolved --name TClass.Method narrows to one class. Also: context usage lists --no-docs once and
# says --max-callers defaults to 5. Positive control: --name TFoo.Bar --resolved still answers 1.
param([string]$Exe = '', [string]$WorkDir = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) ("dl-v166-gh29-" + $PID) }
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
  Write-Unit 'Ov2.pas' @"
unit Ov2;

interface

type
  TFoo = class
  public
    procedure Bar;
  end;

implementation

procedure TFoo.Bar;
begin
end;

end.
"@
  Write-Unit 'Use.pas' @"
unit Use;

interface

uses Ov2;

type
  TBaz = class
  public
    procedure Bar;
  end;

procedure Run;
procedure Lonely;

implementation

procedure TBaz.Bar;
begin
end;

procedure Lonely;
begin
end;

procedure Run;
var
  F: TFoo;
  Z: TBaz;
begin
  F := TFoo.Create;
  Z := TBaz.Create;
  F.Bar;
  Z.Bar;
end;

end.
"@
  Check 'index exits 0' ((Invoke-DL @('index', $src, '--db', $db)).Code -eq 0)
  $r = Invoke-DL @('query', 'find-callers', '--name', 'TFoo.Bar', '--resolved', '--db', $db)
  Check 'control: --name TFoo.Bar --resolved answers 1' (($r.Code -eq 0) -and ($r.Out -match '1 callers') -and ($r.Out -match 'Use\.Run')) $r.Out
  $r = Invoke-DL @('query', 'find-callers', '--qname', 'Ov2.TFoo.Bar', '--resolved', '--db', $db)
  Check '--qname Ov2.TFoo.Bar --resolved answers 1' (($r.Code -eq 0) -and ($r.Out -match '1 callers') -and ($r.Out -match 'Use\.Run')) ($r.Out + $r.Err)
  $r = Invoke-DL @('query', 'find-callers', '--qname', 'Ov2.TFoo.Bar', '--db', $db)
  Check '--qname alone implies --resolved (1 caller, not TBaz.Bar)' (($r.Code -eq 0) -and ($r.Out -match '1 callers') -and ($r.Out -notmatch 'TBaz')) ($r.Out + $r.Err)
  $r = Invoke-DL @('query', 'find-callers', '--qname', 'Ov2.TFoo.Bar', '--json', '--db', $db)
  $rows = @(try { $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { $null })
  Check '--qname --json: one row, target Ov2.TFoo.Bar' (($rows.Count -eq 1) -and ($rows[0].target_qname -eq 'Ov2.TFoo.Bar')) $r.Out
  $h = (Invoke-DL @('--help')).Out
  Check 'banner: no "silently returns 0"' ($h -notmatch 'silently returns 0') ''
  Check 'banner: --resolved --name TClass.Method' ($h -match '--resolved --name TClass\.Method') ''
  Check 'usage: find-callers lists --qname' ($h -match 'query find-callers --qname') ''
  $ctx = @(($h -split "`r?`n") | Where-Object { $_ -match '^\s+drag-lint context\s' -or $_ -match '^\s+\[--max-callers N' })
  Check 'context usage: --no-docs once' ((([regex]::Matches(($ctx -join "`n"), '\[--no-docs\]')).Count) -eq 1) ($ctx -join "`n")
  Check 'context usage: --max-callers default 5' (($ctx -join "`n") -match 'max-callers N\]?[^\r\n]*default 5|--max-callers N \(default 5\)') ($ctx -join "`n")
} finally { if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) } }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }