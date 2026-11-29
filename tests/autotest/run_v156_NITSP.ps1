<#
  run_v156_NITSP.ps1 -- 1.56 lane NITS-P: REV-1 nits 11 and 14 (no change to what the indexer emits).
    N11  the by-routine readers (GetDsFieldAccesses / GetLoopFacts / GetIndirectEdges) name one
         `col = :param` term per GIVEN filter instead of `(:p <= 0 OR col = :p)`. EXPLAIN QUERY PLAN of
         every variant (file / routine / both; caller / target / both) on a COPY of an indexed DB shows an
         index or the primary key, never a SCAN of the table. Positive control: a predicate on an
         unindexed column of the same table DOES plan as a SCAN (so the plan check can fail).
    N14  array appends in TRoutinePass (FieldLineage) and the except-context cache (DataFlowExc) are now
         list appends. With -BaseExe (an engine built from the base): ds_field_accesses, loop_facts and
         data_flows of every fixture are IDENTICAL (row counts and content) to the base engine's, and
         the fixtures hold rows (VACUITY checks) incl. a data_flows row of src_kind 'except'.
    N11b the store self-check (DRAGLINT_TEST_V156_STORE=1) runs the readers by routine on a fixture and
         exits 0.
  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$BaseExe = '', [string[]]$Fixtures = @(), [switch]$KeepScratch)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'run_v156_NITSP: needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if ($Exe -eq '') {
  $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe'
  if (-not (Test-Path $Exe)) { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
}
if (-not (Test-Path $Exe)) { Write-Host "run_v156_NITSP: no engine at $Exe" -ForegroundColor Red; exit 2 }
if ($Fixtures.Count -eq 0) { $Fixtures = @('b14', 'v156-extb1', 'v156-extb2', 'v156-fa1') }
$work = Join-Path $env:TEMP ('dl-v156-nitsp-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null
$script:fail = 0
$script:pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "  PASS  $Name  $Detail" -ForegroundColor Green }
  else     { $script:fail++; Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red }
}
# the `sql --json` object (columns + positional rows); $null when the query fails
function Lane-Raw([string]$With, [string]$Db, [string]$Query) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $With sql --query $Query --db $Db --json 2>$null }
  if ($LASTEXITCODE -ne 0 -or -not $raw) { return $null }
  try { return (($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return $null }
}
function Lane-Count([string]$With, [string]$Db, [string]$Query) {
  $j = Lane-Raw $With $Db $Query
  if ($null -eq $j) { return -1 }
  return [int]@($j.rows)[0][0]
}
function Lane-Index([string]$With, [string]$Dir, [string]$Db, [string]$Log, [bool]$Seed = $false) {
  if ($Seed) { $env:DRAGLINT_TEST_V156_STORE = '1' }
  try { & { $ErrorActionPreference = 'Continue'; & $With index $Dir --db $Db *> (Join-Path $work $Log) } }
  finally { if ($Seed) { $env:DRAGLINT_TEST_V156_STORE = $null } }
  return $LASTEXITCODE
}
$dumps = [ordered]@{
  ds   = 'SELECT * FROM ds_field_accesses ORDER BY file_id, ordinal'
  loop = 'SELECT * FROM loop_facts ORDER BY file_id, ordinal'
  flow = 'SELECT * FROM data_flows ORDER BY 1'
}
Write-Host "run_v156_NITSP: engine $Exe" -ForegroundColor Cyan

# ---- N14: identical emission ----------------------------------------------------
$nDs = 0; $nLoop = 0; $nExc = 0; $firstDb = ''
foreach ($fx in $Fixtures) {
  $src = Join-Path $repo "tests\fixtures\$fx"
  if (-not (Test-Path $src)) { Check "fixture $fx exists" $false; continue }
  $dir = Join-Path $work "fx-$fx"; Copy-Item -Recurse $src $dir
  $db  = Join-Path $work "$fx.sqlite"
  $rc  = Lane-Index $Exe $dir $db "idx-$fx.log"
  Check "N14 $fx indexed" ($rc -eq 0) "(rc $rc)"
  if ($firstDb -eq '') { $firstDb = $db }
  $nDs   += [Math]::Max(0, (Lane-Count $Exe $db 'SELECT COUNT(*) FROM ds_field_accesses'))
  $nLoop += [Math]::Max(0, (Lane-Count $Exe $db 'SELECT COUNT(*) FROM loop_facts'))
  $nExc  += [Math]::Max(0, (Lane-Count $Exe $db "SELECT COUNT(*) FROM data_flows WHERE src_kind = 'except'"))
  if ($BaseExe -ne '') {
    $dirB = Join-Path $work "fxb-$fx"; Copy-Item -Recurse $src $dirB
    $dbB  = Join-Path $work "$fx-base.sqlite"
    $rcB  = Lane-Index $BaseExe $dirB $dbB "idxb-$fx.log"
    foreach ($k in $dumps.Keys) {
      $a = Lane-Raw $Exe $db $dumps[$k]
      $b = Lane-Raw $BaseExe $dbB $dumps[$k]
      # the scratch folder name is part of the stored paths: mask it
      $ja = [string]((@($a.rows) | ConvertTo-Json -Depth 6 -Compress) -replace [regex]::Escape("fx-$fx"), 'FX')
      $jb = [string]((@($b.rows) | ConvertTo-Json -Depth 6 -Compress) -replace [regex]::Escape("fxb-$fx"), 'FX')
      $cnt = if ($null -eq $a) { -1 } else { @($a.rows).Count }
      Check "N14 $fx $k identical to base" (($null -ne $a) -and ($null -ne $b) -and ($ja -eq $jb) -and ($rcB -eq 0)) "($cnt rows)"
    }
  }
}
Check 'VACUITY N14 fixtures hold ds_field_accesses rows' ($nDs -gt 0) "($nDs)"
Check 'VACUITY N14 fixtures hold loop_facts rows' ($nLoop -gt 0) "($nLoop)"
Check "VACUITY N14 fixtures hold data_flows rows of src_kind 'except'" ($nExc -gt 0) "($nExc)"

# ---- N11: query plans on a COPY of an indexed DB ------------------------------------
$planDb = Join-Path $work 'plan-copy.sqlite'
Copy-Item $firstDb $planDb
function Plan([string]$Sql) {
  $j = Lane-Raw $Exe $planDb ('EXPLAIN QUERY PLAN ' + $Sql)
  if ($null -eq $j) { return $null }
  return (@($j.rows) | ForEach-Object { $_ -join ' ' }) -join ' | '
}
$variants = [ordered]@{
  'ds file'      = 'SELECT * FROM ds_field_accesses WHERE file_id = 1 ORDER BY file_id, ordinal'
  'ds routine'   = 'SELECT * FROM ds_field_accesses WHERE symbol_id = 1 ORDER BY file_id, ordinal'
  'ds both'      = 'SELECT * FROM ds_field_accesses WHERE file_id = 1 AND symbol_id = 1 ORDER BY file_id, ordinal'
  'loop file'    = 'SELECT * FROM loop_facts WHERE file_id = 1 ORDER BY file_id, ordinal'
  'loop routine' = 'SELECT * FROM loop_facts WHERE symbol_id = 1 ORDER BY file_id, ordinal'
  'loop both'    = 'SELECT * FROM loop_facts WHERE file_id = 1 AND symbol_id = 1 ORDER BY file_id, ordinal'
  'edges caller' = 'SELECT * FROM indirect_edges WHERE caller_symbol_id = 1 ORDER BY id'
  'edges target' = 'SELECT * FROM indirect_edges WHERE target_symbol_id = 1 ORDER BY id'
  'edges both'   = 'SELECT * FROM indirect_edges WHERE caller_symbol_id = 1 AND target_symbol_id = 1 ORDER BY id'
}
foreach ($k in $variants.Keys) {
  $p = Plan $variants[$k]
  Check "N11 plan $k uses an index" (($null -ne $p) -and ($p -match 'USING (COVERING )?INDEX|PRIMARY KEY') -and ($p -notmatch 'SCAN \w+ *(\||$)')) "($p)"
}
# the OLD form: a parameter stands in as a subquery the planner cannot fold (the real one is a bound parameter)
$oldForm = Plan 'SELECT * FROM ds_field_accesses WHERE ((SELECT 0) <= 0 OR file_id = 1) AND ((SELECT 0) <= 0 OR symbol_id = 1) ORDER BY file_id, ordinal'
Check 'N11 positive control: the OLD (:p <= 0 OR col = :p) form plans as SCAN' (($null -ne $oldForm) -and ($oldForm -match 'SCAN ds_field_accesses')) "($oldForm)"
$ctl = Plan "SELECT * FROM ds_field_accesses WHERE shape = 'x'"
Check 'N11 positive control: an unindexed predicate plans as SCAN' (($null -ne $ctl) -and ($ctl -match 'SCAN')) "($ctl)"

# ---- N11b: readers by routine through the store self-check ------------------------------
$fxS = Join-Path $work 'fx-self'; Copy-Item -Recurse (Join-Path $repo "tests\fixtures\$($Fixtures[0])") $fxS
$rcS = Lane-Index $Exe $fxS (Join-Path $work 'self.sqlite') 'idx-self.log' $true
$logS = Get-Content -Raw (Join-Path $work 'idx-self.log')
Check 'N11b store self-check (readers by routine) exits 0, nothing reads back differently' (($rcS -eq 0) -and ($logS -notmatch 'reads back differently')) "(rc $rcS)"

if (-not $KeepScratch) { try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "  note  scratch not removed: $work" } }
Write-Host ("run_v156_NITSP: {0} passed, {1} failed" -f $script:pass, $script:fail) -ForegroundColor $(if ($script:fail -eq 0) { 'Green' } else { 'Red' })
exit $(if ($script:fail -eq 0) { 0 } else { 1 })
