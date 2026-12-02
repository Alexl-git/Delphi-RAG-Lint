<#
  run_v163_P1_guard_drift.ps1 -- 1.63 EXT163-PREP P1 (CONTRACTS-163 rule R4): proves the DRIFT check of
  run_extractor_version_guard.ps1 CAN fail. Every 1.63 fact writer must either extend PutExtFacts or be added to
  $emitRoutines in the same commit; this runner shows the guard catches one that is not.
  Builds a scratch copy of the repo's src\ + tests\ (guard, baselines), then:
    case A (positive control): unmodified copy -> the guard prints "[PASS] no storage writer is outside the emit list"
    case B: a top-level `procedure TSQLiteSymbolStore.PutV163Foo;` appended to the implementation of the COPY of
            Storage.SQLite.pas -> "[FAIL] no storage writer is outside the emit list -- PutV163Foo ..."
  Only that one line is asserted (the copy's hash lines are irrelevant here). The real tree is never written.
#>
[CmdletBinding()]
param([switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$work = V163-NewWork 'p1'
function Copy-Repo([string]$Dst) {
  New-Item -ItemType Directory -Force (Join-Path $Dst 'tests\autotest') | Out-Null
  & robocopy (Join-Path $repo 'src') (Join-Path $Dst 'src') *.pas /S /NFL /NDL /NJH /NJS /NP | Out-Null
  Copy-Item (Join-Path $repo 'tests\autotest\run_extractor_version_guard.ps1') (Join-Path $Dst 'tests\autotest')
  Copy-Item (Join-Path $repo 'tests\*.baseline') (Join-Path $Dst 'tests')
  if (Test-Path (Join-Path $repo 'tests\resolver-surface.txt')) { Copy-Item (Join-Path $repo 'tests\resolver-surface.txt') (Join-Path $Dst 'tests') }
}
function Guard-Line([string]$Dst) {
  $out = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File (Join-Path $Dst 'tests\autotest\run_extractor_version_guard.ps1') -Exe 'C:\none\drag-lint.exe' 2>&1 }   # exe-freshness: absent
  return @($out | ForEach-Object { "$_" } | Where-Object { $_ -match 'no storage writer is outside the emit list' }) -join ' '
}
try {
  $a = Join-Path $work 'a'; Copy-Repo $a
  $la = Guard-Line $a
  V163-Check 'case A (positive control): unmodified copy PASSes the drift check' ($la -match '^\[PASS\]') $la
  $b = Join-Path $work 'b'; Copy-Repo $b
  $sp = Join-Path $b 'src\storage\DRagLint.Storage.SQLite.pas'
  $t = [IO.File]::ReadAllText($sp)
  $k = $t.LastIndexOf("`r`nend.")
  $t = $t.Substring(0, $k) + "`r`nprocedure TSQLiteSymbolStore.PutV163Foo;`r`nbegin`r`nend;`r`n" + $t.Substring($k)
  [IO.File]::WriteAllText($sp, $t, [Text.Encoding]::ASCII)
  $lb = Guard-Line $b
  V163-Check 'case B: an unlisted PutV163Foo writer FAILs the drift check' (($lb -match '^\[FAIL\]') -and ($lb -match 'PutV163Foo')) $lb
}
finally { }
V163-Finish 'run_v163_P1_guard_drift' $work -Keep:$KeepScratch
