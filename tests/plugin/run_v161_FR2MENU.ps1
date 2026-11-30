#Requires -Version 7.3
<#
  run_v161_FR2MENU.ps1 -- FR2-MENU (1.61): the Field Repository menu rows for slice 2 and the in-process apply wiring.

  H  headless console build of Cmd152 + Cmd.FieldRepo (no ToolsAPI): 15 TTIDE rows incl. the two new ones, the
     gen-calc / gen-events argument builders, the in-process apply verdict (applied / failed / fallback)
  S  source anchors that cannot be built without ToolsAPI: dclDragLintWizard.dpk and .dproj list FormApply and
     FormApplyOta, ApplySelection calls ApplyPlanInProcess for write-dfm only, before RunCliAsync

  Usage: pwsh -File tests\plugin\run_v161_FR2MENU.ps1 [-WorkDir <dir>]
#>
[CmdletBinding()]
param([string]$WorkDir = "$env:TEMP\drag-lint-v161-fr2menu-$PID")
. (Join-Path $PSScriptRoot '..\autotest\lib\WorkDirCleanup.ps1')
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$plug = Join-Path $repo 'src\delphi-plugin'
$ErrorActionPreference = 'Continue'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:Failed = $true }
}
Write-Host '== FR2-MENU ==' -ForegroundColor Cyan
try {
  $rs = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
  [IO.Directory]::CreateDirectory((Join-Path $WorkDir 'dcu')) | Out-Null
  $dpr = @"
program Fr2MenuCheck;
{`$APPTYPE CONSOLE}
uses
  System.SysUtils,
  DragLint.Plugin.FormApply in '$plug\DragLint.Plugin.FormApply.pas',
  DragLint.Plugin.Cmd152 in '$plug\DragLint.Plugin.Cmd152.pas',
  DragLint.Plugin.Cmd.FieldRepo in '$plug\DragLint.Plugin.Cmd.FieldRepo.pas';

var
  GPass, GFail: Integer;
  lText: string;
  lCmd: TCmd152Command;
  lCount: Integer;
  lHasCalc, lHasEvents: Boolean;

procedure Check(pCond: Boolean; const pWhat: string);
begin
  if pCond then Inc(GPass) else begin Inc(GFail); Writeln('CHECK FAILED: ', pWhat); end;
end;

begin
  try
    lCount:= 0; lHasCalc:= False; lHasEvents:= False;
    for lCmd in Cmd152Table do
      if lCmd.OwnerLane = 'TTIDE' then
      begin
        Inc(lCount);
        if lCmd.Caption = 'Generate Calculated-Field Handlers...' then lHasCalc:= lCmd.Visible and (lCmd.ParentPath = 'Field Repository');
        if lCmd.Caption = 'Generate Grid Column Events...' then lHasEvents:= lCmd.Visible and (lCmd.ParentPath = 'Field Repository');
      end;
    Check(lCount = 15, 'fifteen TTIDE rows, got ' + IntToStr(lCount));
    Check(lHasCalc, 'gen-calc row visible under Field Repository');
    Check(lHasEvents, 'gen-events row visible under Field Repository');
    Check(FieldRepoCalcGenArgs('C:\a b\f.dfm', 'qry1', False) = '--dfm "C:\a b\f.dfm" --unit "C:\a b\f.pas" --dataset "qry1"', 'calc dry: ' + FieldRepoCalcGenArgs('C:\a b\f.dfm', 'qry1', False));
    Check(FieldRepoCalcGenArgs('f.dfm', '', True) = '--dfm "f.dfm" --unit "f.pas" --apply', 'calc apply no dataset: ' + FieldRepoCalcGenArgs('f.dfm', '', True));
    Check(FieldRepoEventGenArgs('f.dfm', 'vw1', False) = '--dfm "f.dfm" --unit "f.pas" --to "vw1"', 'events dry: ' + FieldRepoEventGenArgs('f.dfm', 'vw1', False));
    Check(FieldRepoEventGenArgs('f.dfm', 'vw1', True) = '--dfm "f.dfm" --unit "f.pas" --to "vw1" --apply', 'events apply: ' + FieldRepoEventGenArgs('f.dfm', 'vw1', True));
    Check(InProcessApplyVerdict(faoApplied, 'T', '', lText) and (Pos('applied to the open form (not saved; File > Revert undoes it)', lText) > 0) and (Pos('T', lText) = 1), 'applied: stop + notice: ' + lText);
    Check(InProcessApplyVerdict(faoFailed, 'T', 'boom', lText) and (lText = 'T: boom'), 'failed: stop + message: ' + lText);
    Check(not InProcessApplyVerdict(faoFallback, 'T', 'not open', lText) and (lText = 'in-process apply: not open'), 'fallback: run disk path, log text: ' + lText);
  except
    on E: Exception do begin Inc(GFail); Writeln('EXCEPTION: ', E.ClassName, ': ', E.Message); end;
  end;
  Writeln('Summary: pass=', GPass, ' fail=', GFail);
  if GFail > 0 then ExitCode:= 1;
end.
"@
  [IO.File]::WriteAllText((Join-Path $WorkDir 'Fr2MenuCheck.dpr'), ($dpr -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
  $bat = Join-Path $WorkDir 'build.bat'
  $lines = @('@echo off', ('call "{0}"' -f $rs), ('cd /d "{0}"' -f $WorkDir),
    ('dcc64 -B -NSSystem;Winapi;Vcl -E"{0}" -N0"{0}\dcu" -U"{1};{1}\..\core;{1}\..\lint;{1}\..\project;{1}\..\sql" Fr2MenuCheck.dpr' -f $WorkDir, $plug), 'echo BUILD_EXITCODE=%ERRORLEVEL%')
  [IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  $blog = Join-Path $WorkDir 'build.log'
  $null = Start-Process cmd.exe -ArgumentList '/c', "`"$bat`"" -RedirectStandardOutput $blog -NoNewWindow -Wait -PassThru
  $bo = [IO.File]::ReadAllText($blog)
  Check 'H0 the headless check builds' ($bo -match 'BUILD_EXITCODE=0') (($bo -split "`r?`n" | Select-String 'Error|Fatal' | Select-Object -First 4) -join ' / ')
  if ($bo -match 'BUILD_EXITCODE=0') {
    $u = @(& { $ErrorActionPreference = 'Continue'; & (Join-Path $WorkDir 'Fr2MenuCheck.exe') 2>&1 | ForEach-Object { "$_" } }); $uc = $LASTEXITCODE
    $u | Where-Object { $_ -match 'FAILED|EXCEPTION' } | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    Check "H1 checks ($($u | Select-Object -Last 1))" (($uc -eq 0) -and (($u | Select-Object -Last 1) -eq 'Summary: pass=10 fail=0')) ($u -join ' | ')
  }
  $dpk = [IO.File]::ReadAllText((Join-Path $plug 'dclDragLintWizard.dpk'))
  $dproj = [IO.File]::ReadAllText((Join-Path $plug 'dclDragLintWizard.dproj'))
  Check 'S1 dpk contains FormApply' ($dpk -match "DragLint\.Plugin\.FormApply in 'DragLint\.Plugin\.FormApply\.pas'")
  Check 'S2 dpk contains FormApplyOta' ($dpk -match "DragLint\.Plugin\.FormApplyOta in 'DragLint\.Plugin\.FormApplyOta\.pas'")
  Check 'S3 dproj references both' (($dproj -match 'Include="DragLint\.Plugin\.FormApply\.pas"') -and ($dproj -match 'Include="DragLint\.Plugin\.FormApplyOta\.pas"'))
  $cmd = [IO.File]::ReadAllText((Join-Path $plug 'DragLint.Plugin.Cmd.FieldRepo.pas'))
  $m = [regex]::Match($cmd, '(?s)procedure ApplySelection\(.*?\nend;')
  Check 'S4 ApplySelection found' $m.Success
  if ($m.Success) {
    $b = $m.Value
    $ip = $b.IndexOf('ApplyPlanInProcess(')
    $rc = $b.IndexOf('RunCliAsync(')
    Check 'S5 ApplyPlanInProcess is called before RunCliAsync' (($ip -ge 0) -and ($rc -gt $ip))
    Check 'S6 in-process only for write-dfm' ($b -match 'SubVerb = SUB_WRITE_DFM')
  }
} finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
if ($script:Failed) { Write-Host 'FR2MENU: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'FR2MENU: PASS' -ForegroundColor Green
exit 0
