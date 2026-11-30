<#
  run_heavy_init_long_receiver.ps1 -- rule `heavy-initialization` must judge a member call whose
  receiver the index does not keep as a MEMBER (v159 RECV, follow-up of ASKFP).
  The parser stores no receiver past RECEIVER_TEXT_MAX = 512 (T-11) and a fluent chain continued
  on the next line leaves the resolver's line scan nothing either, so `S<NL> .Replace(..) x12<NL>
  .Reset` stores `Reset` with receiver_text ''. HeavyCategoryOfRef read '' as a bare routine:
  the file-system `Reset(F)` (false positive), and `.ExecSQL` was not a member (false negative).
   * precondition: the chained Reset carries the >512-char chain as receiver_text (1.61 EXT item 10;
     '' on 1.59)
   * NEG: uLong (`.Reset` after the long chain) -> nothing
   * NEG: uShort (`.Reset` after a short receiver) -> nothing
   * POS: uLongDb (`.ExecSQL` after the long chain) -> one database finding
   * positive control: uBare (`Reset(F)`) -> one file-system finding
  Run from a NEUTRAL CWD, pwsh 7.
#>
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-heavy-longrcv-$PID"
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
Emit 'System.pas' "unit System;`ninterface`nimplementation`nend.`n"
# 12 links of 48+ chars each: the receiver of the 13th link is well past 512 chars.
$link  = "    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')`n"
$chain = $link * 12
Emit 'uLong.pas'   "unit uLong;`ninterface`nimplementation`nvar S: string;`ninitialization`n  S`n$chain    .Reset;`nend.`n"
Emit 'uLongDb.pas' "unit uLongDb;`ninterface`nimplementation`nvar S: string;`ninitialization`n  S`n$chain    .ExecSQL;`nend.`n"
Emit 'uShort.pas'  "unit uShort;`ninterface`nimplementation`nvar S: string;`ninitialization`n  S.Replace('a','b').Reset;`nend.`n"
Emit 'uBare.pas'   "unit uBare;`ninterface`nimplementation`nvar F: Text;`ninitialization`n  Reset(F);`nend.`n"
$db = Join-Path $WorkDir 'hi.sqlite'
Push-Location C:\TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $srcDir --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  if (-not (Test-Path $db)) { $hint = Get-ExeStartFailureHint $LASTEXITCODE; if ($hint) { Write-Host "FATAL: $hint" -ForegroundColor Red }; Write-Host "FATAL: index did not produce $db" -ForegroundColor Red; exit 2 }
  $pre = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query "select count(*) n from refs r join files f on f.id=r.file_id where f.path like '%uLong.pas' and r.name_text='Reset' and length(coalesce(r.receiver_text,'')) > 512" --db $db --json 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'precondition: the chained Reset carries its >512-char receiver text' ($pre -notmatch '\[\s*\[\s*0\s*\]\s*\]' -and $pre -match '"rows"') ($pre -replace '\s+', ' ')
  $out = @(& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --rule heavy-initialization 2>&1 | ForEach-Object { "$_" } } | Out-String) -split "`r?`n" |
    Where-Object { $_ -match 'heavy-initialization:' }
  Check 'NEG: .Reset after a receiver the index lost -> nothing' (@($out | Where-Object { $_ -match '\\uLong\.pas' }).Count -eq 0) ($out -join ' | ')
  Check 'NEG: .Reset after a short receiver -> nothing' (@($out | Where-Object { $_ -match '\\uShort\.pas' }).Count -eq 0) ($out -join ' | ')
  $dbHit = @($out | Where-Object { $_ -match '\\uLongDb\.pas' })
  Check 'POS: .ExecSQL after a receiver the index lost -> one database finding' (($dbHit.Count -eq 1) -and ($dbHit[0] -match 'database')) ($out -join ' | ')
  # positive-control: heavy-initialization
  $bare = @($out | Where-Object { $_ -match '\\uBare\.pas:6:3' })
  Check 'bare Reset(F) -> one file-system finding (2 findings in all)' (($out.Count -eq 2) -and ($bare.Count -eq 1) -and ($bare[0] -match 'file system')) ($out -join ' | ')
} finally { Pop-Location }
if ($script:Failed) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'RESULT: PASS' -ForegroundColor Green; exit 0
} finally { Remove-WorkDir $H01Root -Keep:($env:DL_KEEP_WORKDIR -eq '1') }