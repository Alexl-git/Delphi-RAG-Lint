<#
  run_v165_fp165_createprocess_quoted.ps1 -- 1.65 FP165 (e): unsafe-shellexecute on CreateProcess with a
  nil lpApplicationName whose command line PINS the program in quotes: '"' + AExe + '" ' + AArgs.
  Windows takes the quoted first token verbatim as the program, so the arguments cannot choose it --
  the same trust as passing AExe in lpApplicationName, which the rule already accepts.
  (ORM3 CLIENT uOcrProcessRunner.pas:102, CmdLine := '"' + AExe + '" ' + AArgs.)
  A fixture line ending in `// TP` must carry the finding; every other line must not.
  Controls: an unquoted program, an unclosed quote, a quoted interpreter, and a line assigned twice.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Rules = '', [string]$WorkDir = '')
$ErrorActionPreference = 'Stop'
if (-not $Rules)   { $Rules   = (Resolve-Path "$PSScriptRoot\..\..\rules").Path }
if (-not $Exe)     { $Exe     = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $WorkDir) { $WorkDir = "$env:TEMP\drag-lint-v165-cpq-$PID" }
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
  $f = Join-Path $WorkDir 'uRunQ.pas'
  $src = @'
unit uRunQ;

interface

implementation

uses Winapi.Windows;

procedure QuotedLocal(const AExe, AArgs: string; var SI: TStartupInfo; var PI: TProcessInformation);
var
  CmdLine: string;
begin
  CmdLine:= '"' + AExe + '" ' + AArgs;
  CreateProcess(nil, PChar(CmdLine), nil, nil, True, 0, nil, nil, SI, PI);
end;

procedure QuotedInline(const AExe, AArgs: string; var SI: TStartupInfo; var PI: TProcessInformation);
begin
  CreateProcess(nil, PChar('"' + AExe + '" ' + AArgs), nil, nil, True, 0, nil, nil, SI, PI);
end;

procedure TpUnquoted(const AExe, AArgs: string; var SI: TStartupInfo; var PI: TProcessInformation);
var
  CmdLine: string;
begin
  CmdLine:= AExe + ' ' + AArgs;
  CreateProcess(nil, PChar(CmdLine), nil, nil, True, 0, nil, nil, SI, PI); // TP
end;

procedure TpUnclosed(const AExe, AArgs: string; var SI: TStartupInfo; var PI: TProcessInformation);
begin
  CreateProcess(nil, PChar('"' + AExe + ' ' + AArgs), nil, nil, True, 0, nil, nil, SI, PI); // TP
end;

procedure TpQuotedShell(const AArgs: string; var SI: TStartupInfo; var PI: TProcessInformation);
begin
  CreateProcess(nil, PChar('"cmd.exe" /c ' + AArgs), nil, nil, True, 0, nil, nil, SI, PI); // TP
end;

procedure TpAssignedTwice(const AExe, AArgs: string; var SI: TStartupInfo; var PI: TProcessInformation);
var
  CmdLine: string;
begin
  CmdLine:= '"' + AExe + '" ' + AArgs;
  CmdLine:= AArgs;
  CreateProcess(nil, PChar(CmdLine), nil, nil, True, 0, nil, nil, SI, PI); // TP
end;

end.
'@
  [IO.File]::WriteAllText($f, ($src -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint $f --json --quiet --rules-dir $Rules --rule unsafe-shellexecute 2>&1 | ForEach-Object { "$_" } }
  $txt = $raw -join "`n"; $rows = @(); $b = $txt.IndexOf('['); if ($b -ge 0) { $rows = @(($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) }
  $got = (@($rows | Where-Object { $_.rule -eq 'unsafe-shellexecute' } | ForEach-Object { [int]$_.start_line } | Sort-Object -Unique)) -join ','
  $n = 0; $want = @(); foreach ($l in [IO.File]::ReadAllLines($f)) { $n++; if ($l -match '//\s*TP\b') { $want += $n } }
  $want = $want -join ','
  Check 'unsafe-shellexecute fires exactly on the TP lines (a quoted program token is pinned)' ($got -eq $want) "want [$want] got [$got]"
} finally { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:Failed) { Write-Host 'RESULT: FAIL'; exit 1 }
Write-Host 'RESULT: PASS'; exit 0
