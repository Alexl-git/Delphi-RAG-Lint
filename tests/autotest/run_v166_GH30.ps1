# GH #30 (1.66): find-callers answered "0 caller(s)" with the usages --rw hint for a name no symbol has --
# the same as for a real routine nobody calls. Now an unknown name says "no symbol <name> in this database"
# on stderr and drops the usages hint (exit stays 1: grep-style EMPTY/NOT FOUND). Positive controls: an
# uncalled routine keeps the usages hint, a called one answers.
param([string]$Exe = '', [string]$WorkDir = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) ("dl-v166-gh30-" + $PID) }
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
  Check 'control: TFoo.Bar --resolved answers 1, exit 0' (($r.Code -eq 0) -and ($r.Out -match '1 callers')) $r.Out
  foreach ($case in @(@('TFoo.Barr', '--resolved'), @('TFooo.Bar', '--resolved'), @('Nope'), @('TFooo.Bar'))) {
    $a = @('query', 'find-callers', '--name') + $case + @('--db', $db)
    $r = Invoke-DL $a
    Check "unknown $($case -join ' '): says no symbol" ($r.Err -match ('no symbol ' + [regex]::Escape($case[0]) + ' in this database')) $r.Err
    Check "unknown $($case -join ' '): no usages --rw hint" ($r.Err -notmatch 'usages --rw') $r.Err
    Check "unknown $($case -join ' '): exit 1" ($r.Code -eq 1) "$($r.Code)"
  }
  $r = Invoke-DL @('query', 'find-callers', '--name', 'Nope', '--json', '--db', $db)
  Check 'unknown --json: stdout is []' (($r.Out.Trim() -match '^\[\s*\]$') -and ($r.Err -match 'no symbol Nope')) ($r.Out + $r.Err)
  foreach ($case in @(@('Lonely'), @('Lonely', '--resolved'))) {
    $a = @('query', 'find-callers', '--name') + $case + @('--db', $db)
    $r = Invoke-DL $a
    Check "control: uncalled $($case -join ' ') keeps the usages hint" (($r.Err -match 'usages --rw') -and ($r.Err -notmatch 'no symbol')) $r.Err
  }
} finally { if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) } }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }