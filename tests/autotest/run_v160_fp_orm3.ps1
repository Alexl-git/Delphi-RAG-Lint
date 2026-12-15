<#
  run_v160_fp_orm3.ps1 -- v160 lane FP-ORM3: ORM3 false-positive shapes still live on 1.59
  (INBOX-orm3-server-153 batch 2, re-measured on the 1.59 lint-all of CLIENT + SERVER).

  Each shape: a fixture in the ORM3 shape that must stay QUIET, and a true-positive control in the same
  file that must still FIRE. A fixture line ending in `// TP` must carry a finding of the rule, every
  other line must carry none (exact set equality), so a rule switched off cannot pass and a rule left
  unchanged cannot pass.

    1 sql-injection-concat        digits-only local spliced INSIDE a call argument (ExecSQL('..' + F))
                                  | the local passed BARE to a call (var param may rewrite it) and a
                                  parameter splice still fire          (uPipeSessionBuilder.pas:2887 .. 5730)
    2 used-before-assignment      static array filled in `for I := 0 to High(Other)` where Other is a static
                                  array of the SAME declared range     (uGenericTableRoute.pas:400 -> 421)
                                  | a shorter range still fires
    3 duplicate-global-decl       `TP = ^TTable` where TTable itself names a record that is not compared must
                                  not say "identical"                  (iPLANLIST.PAS:149 TPZ141Table)
                                  | a pointer to a fully-builtin type still says identical
    4 hardcoded-connection-string keyword with NO value in the literal (' Server=' + Cfg.Server, a log line)
                                  or a format placeholder (server=<%s>)
                                  | 'Password=masterkey' still fires    (uMicronite_MW_Service1.pas:375,
                                                                         uWindowsAccountLookup.pas:353)
  Usage: pwsh -File tests\autotest\run_v160_fp_orm3.ps1 [-Exe <engine>] [-Rules <rules dir>]
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$Rules   = '',
  [string]$WorkDir = ''
)
$ErrorActionPreference = 'Stop'
if (-not $Rules)   { $Rules   = (Resolve-Path "$PSScriptRoot\..\..\rules").Path }
if (-not $Exe)     { $Exe     = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $WorkDir) { $WorkDir = "$env:TEMP\drag-lint-v160-fporm3-$PID" }
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $(if ($Ok) { '' } else { $Detail })) -ForegroundColor $(if ($Ok) { 'Green' } else { 'Red' })
  if (-not $Ok) { $script:Failed = $true }
}
function Write-Ascii([string]$Path, [string]$Body) {
  [IO.File]::WriteAllText($Path, ($Body -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
}
function Get-Findings($Raw) {
  $txt = ($Raw | ForEach-Object { "$_" }) -join "`n"
  $b = $txt.IndexOf('[')
  if ($b -lt 0) { return ,@() }
  try { return ,@($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return ,@() }
}
function Run-Lint([string]$File, [string]$Rule) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint $File --json --quiet --rules-dir $Rules --rule $Rule 2>&1 | ForEach-Object { "$_" } }
  return Get-Findings $raw
}
function Lines-Of($Findings, [string]$Rule) {
  return ((@($Findings | Where-Object { $_.rule -eq $Rule } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)) -join ',')
}
function Marker-Lines([string]$File) {
  $n = 0; $res = @()
  foreach ($l in [IO.File]::ReadAllLines($File)) { $n++; if ($l -match '//\s*TP\b') { $res += $n } }
  return ($res -join ',')
}
function Check-Exact([string]$Title, [string]$File, [string]$Rule) {
  $want = Marker-Lines $File
  $got  = Lines-Of (Run-Lint $File $Rule) $Rule
  Check "$Title (fires exactly on the TP lines)" ($got -eq $want) "want [$want] got [$got]"
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: engine not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
[void][IO.Directory]::CreateDirectory($WorkDir)
try {

# ---------------------------------------------------------------- 1 sql-injection-concat
Write-Host 'shape 1: sql-injection-concat (digits-only local inside a call argument)' -ForegroundColor Cyan
$f1 = Join-Path $WorkDir 'uSqlArg.pas'
Write-Ascii $f1 @'
unit uSqlArg;

interface

implementation

uses System.SysUtils;

procedure ExecSQL(const ASQL: string);
begin
end;

procedure Mangle(var S: string);
begin
end;

procedure FpSpliceInsideArgument(AFldrId: Int64);
var
  F: string;
begin
  F:= IntToStr(AFldrId);
  ExecSQL('DELETE FROM COMPGRP WHERE FLDRID = ' + F);
  ExecSQL('SELECT COUNT(*) FROM COMPFTR WHERE COMPGRP IN (SELECT ID FROM COMPGRP WHERE FLDRID = ' + F + ')');
end;

procedure TpLocalPassedBare(AFldrId: Int64);
var
  F: string;
begin
  F:= IntToStr(AFldrId);
  Mangle(F);
  ExecSQL('DELETE FROM COMPGRP WHERE FLDRID = ' + F); // TP
end;

procedure TpParameterSplice(const AName: string);
begin
  ExecSQL('DELETE FROM COMPGRP WHERE NAME = ' + AName); // TP
end;

end.
'@
Check-Exact 'sql-injection-concat' $f1 'sql-injection-concat'

# ---------------------------------------------------------------- 2 used-before-assignment
Write-Host 'shape 2: used-before-assignment (static array filled over a same-range static array)' -ForegroundColor Cyan
$f2 = Join-Path $WorkDir 'uFillRange.pas'
Write-Ascii $f2 @'
unit uFillRange;

interface

procedure FpSameRange(AFlag: Boolean);
procedure TpShorterRange(AFlag: Boolean);

implementation

procedure FpSameRange(AFlag: Boolean);
const
  PlanCols: array[0..3] of string = ('A', 'B', 'C', 'D');
var
  Fields: array[0..3] of Integer;
  I     : Integer;
  S     : Integer;
begin
  S:= 0;
  for I:= 0 to High(PlanCols) do
    Fields[I]:= Length(PlanCols[I]);
  if AFlag then
    for I:= 0 to High(PlanCols) do
      S:= S + Fields[I];
  if S > 0 then Exit;
end;

procedure TpShorterRange(AFlag: Boolean);
const
  PlanCols: array[0..2] of string = ('A', 'B', 'C');
var
  Fields: array[0..3] of Integer;
  I     : Integer;
  S     : Integer;
begin
  S:= 0;
  for I:= 0 to High(PlanCols) do
    Fields[I]:= Length(PlanCols[I]);
  if AFlag then
    for I:= 0 to 3 do
      S:= S + Fields[I]; // TP
  if S > 0 then Exit;
end;

end.
'@
Check-Exact 'used-before-assignment' $f2 'used-before-assignment'

# ---------------------------------------------------------------- 3 duplicate-global-decl
Write-Host 'shape 3: duplicate-global-decl (pointer to a type that names an uncompared record)' -ForegroundColor Cyan
$d3 = Join-Path $WorkDir 'c3'; [void][IO.Directory]::CreateDirectory($d3)
foreach ($u in @(@('uPtrA', 'string'), @('uPtrB', 'Integer'))) {
  Write-Ascii (Join-Path $d3 "$($u[0]).pas") (@'
unit UNITNAME;

interface

const
  Z14_MAX = 4;

type
  TRecDiff = record
    Letter: LETTERTYPE;
  end;
  TTableDiff = array [1..Z14_MAX] of TRecDiff;
  TPTableDiff = ^TTableDiff;
  TPlainArr = array [1..3] of Integer;
  TPPlainArr = ^TPlainArr;

implementation

end.
'@ -replace 'UNITNAME', $u[0] -replace 'LETTERTYPE', $u[1])
}
$db3 = Join-Path $WorkDir 'c3.sqlite'
$cfgEmpty = Join-Path $WorkDir 'empty.json'
Write-Ascii $cfgEmpty '{ }'
& { $ErrorActionPreference = 'Continue'; & $Exe index $d3 --db $db3 --quiet 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'shape 3 scratch index built' (Test-Path $db3)
$all3 = Get-Findings (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db3 --config $cfgEmpty --json --quiet --rules-dir $Rules --library-db none 2>&1 | ForEach-Object { "$_" } })
function Dup-Msg([string]$Name) { return ((@($all3 | Where-Object { $_.rule -eq 'duplicate-global-decl' -and $_.message -match ('^' + [regex]::Escape($Name) + '\b') }) | ForEach-Object { $_.message }) -join ' | ') }
$ptd = Dup-Msg 'TPTableDiff'
Check 'TPTableDiff (^TTableDiff, which names the uncompared TRecDiff) is reported and NOT called identical' `
  (($ptd -ne '') -and ($ptd -notmatch 'identical,') -and ($ptd -match 'NOT compared')) $ptd
$ppa = Dup-Msg 'TPPlainArr'
Check 'CONTROL: TPPlainArr (^TPlainArr, builtin element type) still says identical' `
  (($ppa -ne '') -and ($ppa -match 'identical,') -and ($ppa -notmatch 'NOT compared')) $ppa
$td = Dup-Msg 'TTableDiff'
Check 'TTableDiff (names TRecDiff directly, another body per unit) says DECLARATIONS DIFFER since 1.69 EXT-FP' ($td -cmatch 'DECLARATIONS DIFFER') $td

# ---------------------------------------------------------------- 4 hardcoded-connection-string
Write-Host 'shape 4: hardcoded-connection-string (no value inside the literal)' -ForegroundColor Cyan
$f4 = Join-Path $WorkDir 'uConnLog.pas'
Write-Ascii $f4 @'
unit uConnLog;

interface

implementation

uses System.SysUtils, System.Classes;

procedure Trace(const S: string);
begin
end;

procedure Run(const ADb, AServer: string; AParams: TStrings; AStatus: Integer);
begin
  Trace('ServiceCreate: INI loaded. DB=' + ADb + ' Server=' + AServer);
  Trace(Format('NetUserGetInfo server=<%s> status=%d', [AServer, AStatus]));
  Trace(Format('connect Server=%s', [AServer]));
  AParams.Add('Password=masterkey'); // TP
  AParams.Add('Data Source=.\SQLEXPRESS;Initial Catalog=Micronite'); // TP
  AParams.Add('Server=prod01;User ID=sa'); // TP
end;

end.
'@
Check-Exact 'hardcoded-connection-string' $f4 'hardcoded-connection-string'

Write-Host ''
if ($script:Failed) { Write-Host 'v160 FP-ORM3: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'v160 FP-ORM3: PASS' -ForegroundColor Green
exit 0
} finally {
  if (($WorkDir -like "$env:TEMP\drag-lint-v160-fporm3-$PID*") -and (Test-Path -LiteralPath $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
}
