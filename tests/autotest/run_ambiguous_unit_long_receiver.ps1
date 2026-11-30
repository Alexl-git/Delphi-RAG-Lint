<#
  run_ambiguous_unit_long_receiver.ps1 -- rule `ambiguous-unit-reference` must not report a
  member call whose receiver the index does not keep (v159 RECV, follow-up of ASKFP).
  The parser stores no receiver past RECEIVER_TEXT_MAX = 512 (T-11) and a fluent chain
  continued on the next line leaves the resolver's line scan nothing either, so
  `S<NL> .Replace(..) x12<NL> .Twin('x')` stores the call `Twin` with receiver_text ''.
  The rule read '' as "bare name" and reported `.Twin` as the uA/uB uses-order case.
   * precondition: the chained Twin call and its member-access twin both carry the WHOLE chain as
     receiver_text (1.61 EXT item 10: the parser records receivers past 512 chars; on 1.59 both were '')
   * NEG: uChain (`.Twin` after the long chain) -> nothing
   * positive control: uBare (bare `Twin('y')`, same two units used) -> one finding
  Run from a NEUTRAL CWD, pwsh 7.
#>
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-ambig-longrcv-$PID"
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
Emit 'uA.pas' "unit uA;`ninterface`nprocedure Twin(const A: string);`nimplementation`nprocedure Twin(const A: string); begin end;`nend.`n"
Emit 'uB.pas' "unit uB;`ninterface`nprocedure Twin(const A: string);`nimplementation`nprocedure Twin(const A: string); begin end;`nend.`n"
# 12 links of 48+ chars each: the receiver of the 13th link is well past 512 chars.
$link  = "    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')`n"
$chain = $link * 12
Emit 'uChain.pas' "unit uChain;`ninterface`nimplementation`nuses uA, uB;`nprocedure P;`nvar S: string;`nbegin`n  S`n$chain    .Twin('x');`nend;`nend.`n"
Emit 'uBare.pas' "unit uBare;`ninterface`nimplementation`nuses uA, uB;`nprocedure P;`nbegin`n  Twin('y');`nend;`nend.`n"
$db = Join-Path $WorkDir 'ar.sqlite'
Push-Location C:\TEMP
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $srcDir --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  if (-not (Test-Path $db)) { $hint = Get-ExeStartFailureHint $LASTEXITCODE; if ($hint) { Write-Host "FATAL: $hint" -ForegroundColor Red }; Write-Host "FATAL: index did not produce $db" -ForegroundColor Red; exit 2 }
  # precondition: the fixture's receiver is past the OLD 512 cap and is now recorded (1.61 EXT item 10)
  $pre = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query "select count(*) n from refs r join files f on f.id=r.file_id where f.path like '%uChain.pas' and r.name_text='Twin' and length(coalesce(r.receiver_text,'')) > 512 and r.kind in ('call','member-access')" --db $db --json 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'precondition: chained Twin has call + member-access rows, both with the >512-char receiver recorded' ($pre -match '\[\s*\[\s*2\s*\]\s*\]') ($pre -replace '\s+', ' ')
  $out = @(& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --rule ambiguous-unit-reference 2>&1 | ForEach-Object { "$_" } } | Out-String) -split "`r?`n" |
    Where-Object { $_ -match 'ambiguous-unit-reference:' }
  Check 'NEG: .Twin after a receiver the index lost -> nothing' (@($out | Where-Object { $_ -match 'uChain\.pas' }).Count -eq 0) ($out -join ' | ')
  # positive-control: ambiguous-unit-reference
  $bare = @($out | Where-Object { $_ -match 'uBare\.pas:7:3' })
  Check 'bare Twin with uA and uB used -> one finding (1 in all)' (($out.Count -eq 1) -and ($bare.Count -eq 1) -and ($bare[0] -match 'Twin is declared by ua and by ub')) ($out -join ' | ')
} finally { Pop-Location }
if ($script:Failed) { Write-Host 'RESULT: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'RESULT: PASS' -ForegroundColor Green; exit 0
} finally { Remove-WorkDir $H01Root -Keep:($env:DL_KEEP_WORKDIR -eq '1') }