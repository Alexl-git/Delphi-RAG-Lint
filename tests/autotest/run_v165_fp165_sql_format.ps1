<#
  run_v165_fp165_sql_format.ps1 -- 1.65 FP165 (d): sql-injection-concat on a digits-only local
  (F:= IntToStr(Id)) that the same routine ALSO hands to Format(.., [.., F]). Format takes an
  `array of const` -- a value, never a var / out binding -- so the local stays digits-only.
  ORM3 SERVER uPipeSessionBuilder.pas HandleVerifyFolder: 2977 `Format(.., [NewPp, OpId, F])` made
  6 splices of F (2895, 2916, 2996, 2998, 3008, 3012) report CWE-89.
  A fixture line ending in `// TP` must carry the finding; every other line must not.
  Controls: F passed BARE to a var-parameter routine still fires; a parameter splice still fires.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Rules = '', [string]$WorkDir = '')
$ErrorActionPreference = 'Stop'
if (-not $Rules)   { $Rules   = (Resolve-Path "$PSScriptRoot\..\..\rules").Path }
if (-not $Exe)     { $Exe     = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $WorkDir) { $WorkDir = "$env:TEMP\drag-lint-v165-sqlfmt-$PID" }
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $Name, $(if ($Ok) { '' } else { $Detail }))
  if (-not $Ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: engine not found: $Exe"; exit 2 }
$Exe = (Resolve-Path $Exe).Path
[void][IO.Directory]::CreateDirectory($WorkDir)
try {
  $f = Join-Path $WorkDir 'uSqlFmt.pas'
  $src = @'
unit uSqlFmt;

interface

implementation

uses System.SysUtils;

procedure ExecSQL(const ASQL: string);
begin
end;

procedure Mangle(var S: string);
begin
end;

procedure FpFormatArrayArg(AFldrId, AOpId: Int64);
var
  F: string;
begin
  F:= IntToStr(AFldrId);
  ExecSQL('DELETE FROM MSCLIST WHERE FLDRID=' + F);
  ExecSQL(Format('UPDATE OPERAT SET COPARAMSET=%d WHERE FLDRID=%s', [AOpId, F]));
end;

procedure TpFormatThenBare(AFldrId: Int64);
var
  F: string;
begin
  F:= IntToStr(AFldrId);
  ExecSQL(Format('UPDATE OPERAT SET X=1 WHERE FLDRID=%s', [F]));
  Mangle(F);
  ExecSQL('DELETE FROM MSCLIST WHERE FLDRID=' + F); // TP
end;

procedure TpParameterSplice(const AName: string);
begin
  ExecSQL('DELETE FROM MSCLIST WHERE NAME = ' + AName); // TP
end;

end.
'@
  [IO.File]::WriteAllText($f, ($src -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint $f --json --quiet --rules-dir $Rules --rule sql-injection-concat 2>&1 | ForEach-Object { "$_" } }
  $txt = $raw -join "`n"; $rows = @(); $b = $txt.IndexOf('['); if ($b -ge 0) { $rows = @(($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) }
  $got = (@($rows | Where-Object { $_.rule -eq 'sql-injection-concat' } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)) -join ','
  $n = 0; $want = @(); foreach ($l in [IO.File]::ReadAllLines($f)) { $n++; if ($l -match '//\s*TP\b') { $want += $n } }
  $want = $want -join ','
  Check 'sql-injection-concat fires exactly on the TP lines (Format array arg binds nothing)' ($got -eq $want) "want [$want] got [$got]"
} finally { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:Failed) { Write-Host 'RESULT: FAIL'; exit 1 }
Write-Host 'RESULT: PASS'; exit 0
