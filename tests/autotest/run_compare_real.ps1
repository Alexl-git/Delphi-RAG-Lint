<#
  run_compare_real.ps1 -- real questions through `drag-lint compare`, no stub, on a FROZEN fixture pair.

  The fixture is tests\fixtures\compare-real (in git; how it was made: its README.txt): a synthetic
  four-unit project (src\) plus one MS*.sql script (sql\) -- the BEFORE state -- and after\Blueprint4.pas,
  the AFTER state of one unit. The runner copies it to a temp folder, indexes it with -Exe into two
  PRIVATE DBs (Delphi + SQL script index), and asks:
    who-reads        Blueprint4.TfrmBlueprint4.FNoRecursion        old side by Ask-Report, compare -> exit 0
    feeds-from       frmCausFail.colREASON                          unpaired clone: both refuse, exit 2, same text
    crosses-boundary Blueprint4.ViewModel.TBlueprint_ViewModel.SendDeltaOperation   unpaired: exit 0 or 1
    who-reads AFTER  after\Blueprint4.pas copied in: not reindexed -> exit 3 (stale refusal); reindexed ->
                     exit 1 with the KNOWN diff (Rebuild no longer reads, Toggle does, Refresh moved 26 -> 28).
  The index is built fresh here, so there is no SKIP path: a missing fixture, Ask-Report.ps1 or pwsh FAILS.
  -Fixture names another fixture root (the mutant control of the DLTester twin DLT.T2c1.CompareReal).

  Run from any CWD, pwsh 7:  pwsh -File tests\autotest\run_compare_real.ps1 -Exe <drag-lint.exe>
#>
[CmdletBinding()]
param(
  [string]$Exe  = '',
  [string]$Repo = '',
  [string]$Fixture = ''
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
if (-not $Repo) { $Repo = "$PSScriptRoot\..\.." }
$ErrorActionPreference = 'Continue'
$script:fail = $false
function Check($n,$ok,$d=''){
  Write-Host ("[{0}] {1}" -f (@('FAIL','PASS')[[int]$ok]),$n) -ForegroundColor (@('Red','Green')[[int]$ok])
  if(-not $ok){ if($d){ Write-Host "      $d" -ForegroundColor DarkGray }; $script:fail=$true }
}
function Run-Exe([string[]]$a){ & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String }

$Exe  = (Resolve-Path $Exe).Path
$Repo = (Resolve-Path $Repo).Path
if (-not $Fixture) { $Fixture = Join-Path $Repo 'tests\fixtures\compare-real' }
$Ask   = Join-Path $Repo 'charts\src\Ask-Report.ps1'
$Pwsh  = (Get-Command pwsh -ErrorAction SilentlyContinue).Source
$Target = 'Blueprint4.TfrmBlueprint4.FNoRecursion'

Check 'fixture present' (Test-Path (Join-Path $Fixture 'src\CmpReal.dproj')) "missing: $Fixture"
Check 'Ask-Report.ps1 present' (Test-Path $Ask) "missing: $Ask"
Check 'pwsh 7 on PATH' ([bool]$Pwsh)
if ($script:fail) { Write-Host 'run_compare_real: FAIL' -ForegroundColor Red; exit 1 }

$Work = Join-Path ([IO.Path]::GetTempPath()) ('dl-compare-real-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $Work | Out-Null
try {
  Remove-Item Env:\DRAGLINT_ASK_REPORT -ErrorAction SilentlyContinue   # the REAL script, not the stub
  # the engine resolves report-pairs.json from ITS charts home; pin it to the one Ask-Report.ps1 uses, so an engine
  # outside the tree (a private copy) reads the same pairs file and both refusals can be compared verbatim
  $env:DRAGLINT_CHARTS_DIR = Join-Path $Repo 'charts\src'
  Copy-Item -LiteralPath $Fixture -Destination (Join-Path $Work 'fx') -Recurse
  $Proj  = Join-Path $Work 'fx\src\CmpReal.dproj'
  $Clone = Join-Path $Work 'client.sqlite'
  $SqlClone = Join-Path $Work 'sql.sqlite'
  $null = Run-Exe @('index', '--project', $Proj, '--db', $Clone)
  Check 'fixture project indexed' ($LASTEXITCODE -eq 0 -and (Test-Path $Clone)) "exit=$LASTEXITCODE"
  $null = Run-Exe @('index', (Join-Path $Work 'fx\sql'), '--db', $SqlClone)
  Check 'fixture SQL scripts indexed' ($LASTEXITCODE -eq 0 -and (Test-Path $SqlClone)) "exit=$LASTEXITCODE"

  $old = Join-Path $Work 'old.txt'
  $txt = & $Pwsh -NoProfile -File $Ask -Question who-reads -Target $Target -DbPath $Clone -AllowStale -Plain -Engine $Exe | Out-String
  $made = $LASTEXITCODE -eq 0 -and $txt -match 'drag-lint report who-reads'
  Check 'old side produced by Ask-Report on the clone' $made "exit=$LASTEXITCODE first=[$(($txt -split "`r?`n")[0])]"
  Check 'old side names both readers' ($txt -match '(?m)^  TfrmBlueprint4\.Rebuild @Blueprint4\.pas:33 ' -and $txt -match '(?m)^  TfrmBlueprint4\.Refresh @Blueprint4\.pas:26 ') $txt
  [IO.File]::WriteAllText($old, $txt, [Text.UTF8Encoding]::new($false))
  $out = Run-Exe @('compare', '--old', $old, '--command', "who-reads -Target $Target", '--db', $Clone)
  $code = $LASTEXITCODE
  Check 'compare reruns the question: exit 0' ($code -eq 0) "exit=$code`n$out"
  Check 'compare prints a result line' ($out -match '(?m)^result: no differences') $out

  # feeds-from reads the SQL index too; compare passes only --db (R5), so the in-process producer
  # pairs it from report-pairs.json exactly as Ask-Report's step 2 does. A clone is in no pair, so
  # BOTH must refuse with exit 2 and the SAME message (before the fix compare said "feeds-from
  # needs -SqlDbPath", exit 1).
  $FfTarget = 'frmCausFail.colREASON'
  $oldFf = Join-Path $Work 'old-ff.txt'
  $txt = & $Pwsh -NoProfile -File $Ask -Question feeds-from -Target $FfTarget -DbPath $Clone -SqlDbPath $SqlClone -AllowStale -Plain -Engine $Exe | Out-String
  $made = $LASTEXITCODE -eq 0 -and $txt -match 'drag-lint report feeds-from'
  Check 'feeds-from old side produced by Ask-Report on the clones' $made "exit=$LASTEXITCODE first=[$(($txt -split "`r?`n")[0])]"
  Check 'feeds-from old side names the DFM binding' ($txt.Contains("frmCausFail.tvCausFail.colREASON.DataBinding.FieldName = 'REASON' @CausFail.dfm:")) $txt
  [IO.File]::WriteAllText($oldFf, $txt, [Text.UTF8Encoding]::new($false))
  $ps = & { $ErrorActionPreference = 'Continue'; & $Pwsh -NoProfile -File $Ask -Question feeds-from -Target $FfTarget -DbPath $Clone -AllowStale -Plain -Engine $Exe 2>&1 | ForEach-Object { "$_" } } | Out-String
  $psCode = $LASTEXITCODE
  $psMsg = (($ps -split "`r?`n") | Where-Object { $_ -like 'ask-report: *' } | Select-Object -First 1) -replace '^ask-report: ', ''
  Check 'Ask-Report refuses the unpaired clone with exit 2' ($psCode -eq 2 -and $psMsg -match 'also reads the SQL-script index') "exit=$psCode`n$ps"
  $out = Run-Exe @('compare', '--old', $oldFf, '--command', "feeds-from -Target $FfTarget", '--db', $Clone)
  $code = $LASTEXITCODE
  Check 'compare refuses it with exit 2' ($code -eq 2) "exit=$code`n$out"
  Check 'compare names Ask-Report''s pairing refusal verbatim' ($psMsg -and $out.Contains("the new run failed (exit 2): $psMsg")) "ask-report: $psMsg`ncompare: $out"

  # crosses-boundary: compare passes only --db, so the in-process producer pairs the counterpart
  # from report-pairs.json as Ask-Report's step 2 does. A clone is in no pair, so Ask-Report
  # proceeds with ONE side drawn (Ask-Report.ps1:262) and so must compare -- answered in-process,
  # no PowerShell fallback, same text.
  $CbTarget = 'Blueprint4.ViewModel.TBlueprint_ViewModel.SendDeltaOperation'
  $oldCb = Join-Path $Work 'old-cb.txt'
  $txt = & $Pwsh -NoProfile -File $Ask -Question crosses-boundary -Target $CbTarget -DbPath $Clone -AllowStale -Plain -Engine $Exe | Out-String
  $made = $LASTEXITCODE -eq 0 -and $txt -match 'drag-lint report crosses-boundary'
  Check 'crosses-boundary old side produced by Ask-Report on the clone (no pair)' $made "exit=$LASTEXITCODE first=[$(($txt -split "`r?`n")[0])]"
  [IO.File]::WriteAllText($oldCb, $txt, [Text.UTF8Encoding]::new($false))
  $out = Run-Exe @('compare', '--old', $oldCb, '--command', "crosses-boundary -Target $CbTarget", '--db', $Clone)
  $code = $LASTEXITCODE
  # exit 0 or 1: a no-row answer names its bundle folder, and the rerun's bundle lives elsewhere (known, see NOTES)
  Check 'compare answers crosses-boundary without the fallback (exit 0 or 1)' (($code -in 0,1) -and $out -match '(?m)^result: ') "exit=$code`n$out"

  # The AFTER half of the frozen pair: one unit replaced. Not reindexed -> the stale refusal; reindexed ->
  # the known diff against the BEFORE answer.
  Copy-Item -LiteralPath (Join-Path $Work 'fx\after\Blueprint4.pas') -Destination (Join-Path $Work 'fx\src\Blueprint4.pas') -Force
  $out = Run-Exe @('compare', '--old', $old, '--command', "who-reads -Target $Target", '--db', $Clone)
  $code = $LASTEXITCODE
  Check 'after, not reindexed: compare refuses the stale index (exit 3)' ($code -eq 3 -and $out -match 'stale-index') "exit=$code`n$out"
  $null = Run-Exe @('index', '--project', $Proj, '--db', $Clone)
  Check 'after state reindexed' ($LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"
  $out = Run-Exe @('compare', '--old', $old, '--command', "who-reads -Target $Target", '--db', $Clone)
  $code = $LASTEXITCODE
  Check 'after: compare finds differences (exit 1)' ($code -eq 1 -and $out -match '(?m)^result: differences found') "exit=$code`n$out"
  Check 'after: totals are the known diff' ($out -match '(?m)^= 2 unchanged, - 2 removed, \+ 2 added\r?$') $out
  Check 'after: Rebuild no longer reads' ($out -match '(?m)^-   TfrmBlueprint4\.Rebuild @Blueprint4\.pas:33 ') $out
  Check 'after: Refresh moved 26 -> 28' ($out -match '(?m)^-   TfrmBlueprint4\.Refresh @Blueprint4\.pas:26 ' -and $out -match '(?m)^\+   TfrmBlueprint4\.Refresh @Blueprint4\.pas:28 ') $out
  Check 'after: Toggle reads' ($out -match '(?m)^\+   TfrmBlueprint4\.Toggle @Blueprint4\.pas:45 -- 1 read site: 45:13') $out
}
finally {
  Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
}
if ($script:fail) { Write-Host 'run_compare_real: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_compare_real: done' -ForegroundColor Green
exit 0