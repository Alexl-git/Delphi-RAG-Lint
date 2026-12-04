<#
  run_v165_doc_cache_per_db.ps1 -- 1.65 lane FIX165b: the in-process `document` verb must not keep
  run-level fact memos (keyed by store pointer + symbol id) across two --db files in ONE process.
  Builds tests\dltester\DLTester1.dpr (doccache area folded in at INT-165) (white-box, links the engine) and runs
  its two tests: document on DB A then DB B (and B then A) must each name their OWN callers.
  Source: INBOX-2026-12-03-document-cache-not-reset-per-db.md. Exit 0 only when every test passed.
#>
[CmdletBinding()]
param([switch]$NoBuild)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$dl = Join-Path $repo 'tests\dltester'
if (-not $NoBuild) {
  & pwsh -NoProfile -File (Join-Path $dl 'build_dltester.ps1') -Tester DLTester1 -Repo $repo
  if ($LASTEXITCODE -ne 0) { Write-Host 'FAIL: DLTester1 did not build' -ForegroundColor Red; exit 2 }
}
$exe = Join-Path $dl 'Win64\Debug\DLTester1.exe'
$out = & { $ErrorActionPreference = 'Continue'; & $exe --include:doccache --exitbehavior:Continue 2>&1 | ForEach-Object { "$_" } }
$rc = $LASTEXITCODE
$out | Select-Object -Last 25 | ForEach-Object { Write-Host $_ }
$txt = $out -join "`n"
$ok = ($rc -eq 0) -and ($txt -match 'Tests Passed\s*:\s*2') -and ($txt -match 'Tests Failed\s*:\s*0')
if ($ok) { Write-Host 'PASS (2 tests)' -ForegroundColor Green; exit 0 }
Write-Host ("FAIL (exit {0})" -f $rc) -ForegroundColor Red
exit 1
