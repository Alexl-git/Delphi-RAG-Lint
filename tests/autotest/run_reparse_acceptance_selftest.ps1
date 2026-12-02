#Requires -Version 7.3
<#
  run_reparse_acceptance_selftest.ps1 -- v163 TESTINFRA4 (T8): guard for reparse_acceptance.ps1, the re-parse
  acceptance table. Builds two tiny scratch DBs with the engine (OLD = one unit, NEW = the same plus one
  unit) and drives the tool through every verdict it must be able to reach:
    A  unexplained table delta -> exit 1 (the positive control: the tool CAN fail)
    B  the same delta with an Explain row (right direction) -> exit 0; wrong direction -> exit 1
    C  OldDb == NewDb -> exit 2; a DB inside a _D-RAG folder -> exit 2
    D  logs: equal summaries -> 0; parse-errors grown -> 1; committed != attempted -> 1; a project in one log only -> 1;
       logs with no summary line at all -> 1 (never a vacuous green)
    E  controls: a true one -> 0; a false one -> 1; a query that fails -> 1; an empty controls file -> 1
    F  real-DB fingerprint: -Snapshot then -Compare unchanged -> 0; after a write -> 1
  Run: pwsh -File tests\autotest\run_reparse_acceptance_selftest.ps1 [-Exe <drag-lint.exe>] [-WorkDir <dir>]
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$WorkDir = "$env:TEMP\drag-lint-reparse-acc-$PID")
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
$ErrorActionPreference = 'Stop'; $script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
try {
  if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\DefaultEngineExe.ps1" }
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
  $Exe = (Resolve-Path -LiteralPath $Exe).Path
  $Tool = Join-Path $PSScriptRoot 'reparse_acceptance.ps1'
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  [void](New-Item -ItemType Directory -Path $WorkDir)
  $fa = Join-Path $WorkDir 'fxa'; $fb = Join-Path $WorkDir 'fxb'
  [void](New-Item -ItemType Directory -Path $fa, $fb)
  $unitA = "unit A;`r`ninterface`r`nprocedure PA;`r`nimplementation`r`nprocedure PA; begin end;`r`nend.`r`n"
  $unitB = "unit B;`r`ninterface`r`nprocedure PB;`r`nimplementation`r`nprocedure PB; begin end;`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $fa 'A.pas'), $unitA, [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $fb 'A.pas'), $unitA, [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $fb 'B.pas'), $unitB, [Text.Encoding]::ASCII)
  $old = Join-Path $WorkDir 'old.sqlite'; $new = Join-Path $WorkDir 'new.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fa --db $old 2>&1 | Out-Null; & $Exe index $fb --db $new 2>&1 | Out-Null }
  Check 'setup: both scratch DBs exist' ((Test-Path -LiteralPath $old) -and (Test-Path -LiteralPath $new))

  function Run-Tool([string[]]$a) {
    $o = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File $Tool -Exe $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
    return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $o }
  }
  function Write-Scratch([string]$name, [string]$text) { $p = Join-Path $WorkDir $name; [IO.File]::WriteAllText($p, $text, [Text.Encoding]::ASCII); return $p }

  # A
  $r = Run-Tool @('-OldDb', $old, '-NewDb', $new)
  Check 'A: an unexplained table delta fails (exit 1)' ($r.Code -eq 1 -and $r.Out -match 'UNEXPLAINED') "exit=$($r.Code)"
  $oldCopy = Join-Path $WorkDir 'oldcopy.sqlite'; Copy-Item -LiteralPath $old -Destination $oldCopy
  $r0 = Run-Tool @('-OldDb', $old, '-NewDb', $oldCopy)
  Check 'A: CONTROL: old vs an identical copy passes (exit 0)' ($r0.Code -eq 0) "exit=$($r0.Code)"
  # B
  $changed = @([regex]::Matches($r.Out, '(?m)^\s{2}(\S+)\s+\d+\s+\d+\s+(-?\d+)\s+changed UNEXPLAINED') | ForEach-Object { [pscustomobject]@{ T = $_.Groups[1].Value; D = [int]$_.Groups[2].Value } })
  Check 'B: at least one table changed between the two DBs' ($changed.Count -gt 0) "tables=$($changed.Count)"
  $up = (($changed | ForEach-Object { '{0}|X-TEST|{1}' -f $_.T, $(if ($_.D -gt 0) { 'up' } else { 'down' }) }) -join "`r`n") + "`r`n"
  $bad = (($changed | ForEach-Object { '{0}|X-TEST|{1}' -f $_.T, $(if ($_.D -gt 0) { 'down' } else { 'up' }) }) -join "`r`n") + "`r`n"
  $rb = Run-Tool @('-OldDb', $old, '-NewDb', $new, '-Explain', (Write-Scratch 'explain-ok.txt' $up))
  Check 'B: every changed table explained in the right direction -> exit 0' ($rb.Code -eq 0 -and $rb.Out -match 'explained by X-TEST') "exit=$($rb.Code)"
  $rb = Run-Tool @('-OldDb', $old, '-NewDb', $new, '-Explain', (Write-Scratch 'explain-bad.txt' $bad))
  Check 'B: CONTROL: an Explain row with the wrong direction does not explain (exit 1)' ($rb.Code -eq 1) "exit=$($rb.Code)"
  # C
  $rc = Run-Tool @('-OldDb', $old, '-NewDb', $old)
  Check 'C: OldDb == NewDb -> exit 2' ($rc.Code -eq 2) "exit=$($rc.Code)"
  $realish = Join-Path $WorkDir '_D-RAG'; [void](New-Item -ItemType Directory -Path $realish)
  Copy-Item -LiteralPath $new -Destination (Join-Path $realish 'R.sqlite')
  $rc = Run-Tool @('-OldDb', $old, '-NewDb', (Join-Path $realish 'R.sqlite'))
  Check 'C: a DB inside a _D-RAG folder is refused -> exit 2' ($rc.Code -eq 2 -and $rc.Out -match '_D-RAG') "exit=$($rc.Code)"
  # D
  function Get-SumLine([string]$n, [int]$files, [int]$walked, [int]$att, [int]$com, [int]$perr) { "=== $n [X] -> C:\x.sqlite : files=$files symbols=5 refs=3 walked=$walked attempted=$att up-to-date=0 committed=$com [1.0s, 4 attempted/min] parse-errors=$perr ===`r`n" }
  $exp = Write-Scratch 'explain-all.txt' $up
  $lg1 = Write-Scratch 'old.log' ((Get-SumLine 'P1' 10 10 10 10 2) + (Get-SumLine 'P2' 5 5 5 5 0))
  $lgOk = Write-Scratch 'new-ok.log' ((Get-SumLine 'P1' 10 10 10 10 2) + (Get-SumLine 'P2' 5 5 5 5 0))
  $lgPe = Write-Scratch 'new-perr.log' ((Get-SumLine 'P1' 10 10 10 10 3) + (Get-SumLine 'P2' 5 5 5 5 0))
  $lgRb = Write-Scratch 'new-rb.log' ((Get-SumLine 'P1' 10 10 10 9 2) + (Get-SumLine 'P2' 5 5 5 5 0))
  $lgMs = Write-Scratch 'new-missing.log' (Get-SumLine 'P1' 10 10 10 10 2)
  $lgNo = Write-Scratch 'new-empty.log' "nothing to see here`r`n"
  $b = @('-OldDb', $old, '-NewDb', $new, '-Explain', $exp, '-OldLog', $lg1)
  Check 'D: equal summaries pass' ((Run-Tool ($b + @('-NewLog', $lgOk))).Code -eq 0) ''
  Check 'D: parse-errors grown fails' ((Run-Tool ($b + @('-NewLog', $lgPe))).Code -eq 1) ''
  Check 'D: committed != attempted fails' ((Run-Tool ($b + @('-NewLog', $lgRb))).Code -eq 1) ''
  Check 'D: a project in one log only fails' ((Run-Tool ($b + @('-NewLog', $lgMs))).Code -eq 1) ''
  Check 'D: logs with no summary line fail (not vacuous)' ((Run-Tool @('-OldDb', $old, '-NewDb', $oldCopy, '-OldLog', $lgNo, '-NewLog', $lgNo)).Code -eq 1) ''
  # E
  $good = Write-Scratch 'ctl-good.txt' "# comment`r`nX-A|new|select count(*) from symbols|ge|1`r`nX-B|old|select count(*) from symbols|lt|100000`r`n"
  $false1 = Write-Scratch 'ctl-false.txt' "X-C|new|select count(*) from symbols|eq|123456`r`n"
  $broken = Write-Scratch 'ctl-broken.txt' "X-D|new|select count(*) from no_such_table|ge|0`r`n"
  $empty = Write-Scratch 'ctl-empty.txt' "# nothing`r`n"
  $e = @('-OldDb', $old, '-NewDb', $new, '-Explain', $exp)
  Check 'E: true controls pass' ((Run-Tool ($e + @('-Controls', $good))).Code -eq 0) ''
  Check 'E: a false control fails' ((Run-Tool ($e + @('-Controls', $false1))).Code -eq 1) ''
  Check 'E: a control whose query fails is a FAIL, not a skip' ((Run-Tool ($e + @('-Controls', $broken))).Code -eq 1) ''
  Check 'E: an empty controls file fails' ((Run-Tool ($e + @('-Controls', $empty))).Code -eq 1) ''
  # F
  $snap = Join-Path $WorkDir 'real.snap'
  $rf = Run-Tool @('-Snapshot', $snap, '-RealDb', $old)
  Check 'F: -Snapshot writes the fingerprint' ($rf.Code -eq 0 -and (Test-Path -LiteralPath $snap)) "exit=$($rf.Code)"
  Check 'F: -Compare on an untouched DB passes' ((Run-Tool @('-Compare', $snap)).Code -eq 0) ''
  [IO.File]::AppendAllText($old, 'x')
  Check 'F: -Compare after a write fails' ((Run-Tool @('-Compare', $snap)).Code -eq 1) ''
}
finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
if ($script:Failed) { Write-Host 'run_reparse_acceptance_selftest: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_reparse_acceptance_selftest: PASS' -ForegroundColor Green
exit 0
