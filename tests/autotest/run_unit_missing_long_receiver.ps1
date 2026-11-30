<#
  run_unit_missing_long_receiver.ps1 -- rule `unit-missing-from-uses` must not report a
  member call whose receiver is longer than the parser records (RECEIVER_TEXT_MAX = 512).
  INBOX-lint-unit-missing-from-uses-chained-replace: the parser stores an over-long receiver
  as '' (T-11), and the checker read '' as "no receiver", so the 13th `.Replace(...)` of a
  long chain in DRagLint.Charts.Ask.pas was reported as "declared in unit IBX.IBServices".
   * NEG: `.CsPad(...)` after a > 512-char receiver -> nothing (the dot is in the source)
   * NEG: `.CsPad` whose dot ends the PREVIOUS line, same long receiver -> nothing
   * positive control: a bare `CsPad(...)` in the same unit -> one finding (uCsLog)
   * positive control: `0..CsMax` (a range, not a member) -> one finding (uCsLog)
   * positive control (REV-159 S4): a bare `CsPad` under `// Load the rows.` and under
     `T := T; { don't } // done.` -> one finding each (a comment period is no member dot)
  Run from a NEUTRAL CWD, pwsh 7.
#>
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-missinguses-longrcv-$PID"
)
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
$H01Root = $WorkDir
try {
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
. (Join-Path $PSScriptRoot 'exe-hint.ps1')
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' })
  if (-not $ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$WorkDir = Join-Path $WorkDir ([guid]::NewGuid().ToString('N'))
$srcDir = Join-Path $WorkDir 'src'
New-Item -ItemType Directory $srcDir -Force | Out-Null
function Emit([string]$name, [string]$text) {
  [IO.File]::WriteAllText((Join-Path $srcDir $name), (($text -replace "`r`n", "`n") -replace "`n", "`r`n"), [Text.Encoding]::ASCII)
}
Emit 'System.pas' @'
unit System;
interface
implementation
end.
'@
Emit 'uCsLog.pas' @'
unit uCsLog;
interface
function CsPad(const S: string): string;
const
  CsMax = 3;
implementation
function CsPad(const S: string): string;
begin
  Result := S;
end;
end.
'@
# 12 links of 48+ chars each: the receiver of the 13th link is well past 512 chars.
$link = "    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')`n"
$chain = $link * 12
Emit 'uLongRcv.pas' (@'
unit uLongRcv;
interface
implementation
procedure P;
var S, T: string;
begin
  T := S
'@ + "`n" + $chain + @'
    .CsPad('x');
  T := S
'@ + "`n" + $chain.TrimEnd("`n") + ".`n" + @'
    CsPad('y');
  T := CsPad('z');
end;
procedure Q;
var A: array[0..CsMax] of Integer;
begin
end;
procedure R;
var T: string;
begin
  // Load the rows.
  CsPad('c');
  T := T; { don't } // done.
  CsPad('d');
end;
end.
'@)
$db = Join-Path $WorkDir 'lr.sqlite'
Push-Location C:\TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $srcDir --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  if (-not (Test-Path $db)) { $hint = Get-ExeStartFailureHint $LASTEXITCODE; if ($hint) { Write-Host "FATAL: $hint" -ForegroundColor Red }; Write-Host "FATAL: index did not produce $db" -ForegroundColor Red; exit 2 }
  # precondition: the two chained CsPad calls carry the >512-char receiver (1.61 EXT item 10 records it;
  # 1.59 stored '' for all five, which is what the reader-side AfterDot check in MissingUses covers)
  $rcv = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query "select count(*) n from refs r join files f on f.id=r.file_id where f.path like '%uLongRcv.pas' and r.name_text='CsPad' and r.kind='call' and length(coalesce(r.receiver_text,'')) > 512" --db $db --json 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'precondition: the two chained CsPad call refs carry their >512-char receiver' ($rcv -match '\[\s*\[\s*2\s*\]\s*\]') ($rcv -replace '\s+', ' ')
  $out = @(& { $ErrorActionPreference = 'Continue'; & $Exe lint (Join-Path $srcDir 'uLongRcv.pas') --db $db --rule unit-missing-from-uses --quiet 2>&1 | ForEach-Object { "$_" } } | Out-String) -split "`r?`n" |
    Where-Object { $_ -match 'unit-missing-from-uses' }
  Write-Host 'FINDINGS' -ForegroundColor Cyan
  $bare = @($out | Where-Object { $_ -match 'uLongRcv\.pas:35:8' })
  Check 'NEG: .CsPad after a > 512-char receiver -> nothing' (@($out | Where-Object { $_ -match 'uLongRcv\.pas:20:' }).Count -eq 0) ($out -join ' | ')
  Check 'NEG: CsPad after a dot that ends the previous line -> nothing' (@($out | Where-Object { $_ -match 'uLongRcv\.pas:34:' }).Count -eq 0) ($out -join ' | ')
  Check 'NEG: no chained .Replace link is reported (receiver past the cap)' (@($out | Where-Object { $_ -match "'Replace'" }).Count -eq 0) ($out -join ' | ')
  # positive-control: unit-missing-from-uses
  $range = @($out | Where-Object { $_ -match 'uLongRcv\.pas:38:17' })
  Check 'range 0..CsMax -> one finding naming uCsLog' (($range.Count -eq 1) -and ($range[0] -match "'CsMax' is declared in unit uCsLog")) ($out -join ' | ')
  $c1 = @($out | Where-Object { $_ -match 'uLongRcv\.pas:45:3' }); $c2 = @($out | Where-Object { $_ -match 'uLongRcv\.pas:47:3' })
  Check 'PC: bare CsPad under a // comment ending in a period -> one finding' ($c1.Count -eq 1) ($out -join ' | ')
  Check 'PC: bare CsPad under { don''t } // done. -> one finding' ($c2.Count -eq 1) ($out -join ' | ')
  Check 'bare CsPad in the same unit -> one finding naming uCsLog (4 findings in all)' (($out.Count -eq 4) -and ($bare.Count -eq 1) -and ($bare[0] -match "'CsPad' is declared in unit uCsLog")) ($out -join ' | ')
} finally { Pop-Location }
if ($script:Failed) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'RESULT: PASS' -ForegroundColor Green; exit 0
} finally { Remove-WorkDir $H01Root -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
