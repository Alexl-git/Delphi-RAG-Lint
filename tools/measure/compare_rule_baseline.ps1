<#
  compare_rule_baseline.ps1 -- diff the BEFORE and AFTER rule-count baselines and check every
  movement against what the plan PREDICTED. Replaces compare_rule_baseline.py (no python).

  Phase 4 step 1 of docs/PLAN-MASTER-2026-08-30-reindex-first.md. The extractor batch ADDS refs,
  and several already-shipped rules read refs, so their counts move when the reindex lands. The
  plan predicts a DIRECTION for each; a rule that moves the OTHER way is an extractor defect, and
  this diff is the cheapest detector available for that.

  WHY A SCRIPT AND NOT AN EYEBALL: the interesting failure is a rule that moved the wrong way by a
  small amount, or one that vanished entirely. A rule that stops firing has NO row in the after
  file, and a missing row reads as "unchanged" to a human skimming two tables side by side.
  Absence is checked here explicitly, from the union of both files' keys.

  usage: pwsh -NoProfile -File compare_rule_baseline.ps1 <before.csv> <after.csv>
  CSV columns: corpus, rule, count, fingerprint (capture_rule_baseline.ps1).
  exit 0 = every movement matches its prediction; 1 = at least one does not; 2 = usage.
#>
param(
  [Parameter(Position = 0)][string]$BeforeCsv,
  [Parameter(Position = 1)][string]$AfterCsv
)
$ErrorActionPreference = 'Stop'
if (-not $BeforeCsv -or -not $AfterCsv) { [Console]::Error.WriteLine('usage: compare_rule_baseline.ps1 <before.csv> <after.csv>'); exit 2 }

# The master plan's section 1 table. 'flat' means the rule reads no refs and so must not move at
# all; an unlisted rule is unpredicted and only reported.
$Predicted = [ordered]@{
  'global-only-uses-edge'   = 'down'   # fires only when globals are the ONLY link; new refs are new links
  'uses-global-census'      = 'up'     # counts referenced globals per edge; more refs, bigger numbers
  'unused-public-symbol'    = 'down'   # a const used only in an array bound looked unreferenced
  'unused-private-member'   = 'down'   # same mechanism
  'duplicate-global-decl'   = 'flat'   # symbols only, no refs join
  'with-hides-outer-symbol' = 'flat'   # reads symbol surfaces and the AST, not refs
}

function Read-Baseline([string]$Path) {
  $counts = @{}; $fps = @{}
  foreach ($row in (Import-Csv -LiteralPath $Path -Encoding ascii)) {
    $counts["$($row.corpus)`t$($row.rule)"] = [int]$row.count
    $fps[[string]$row.corpus] = if ($row.PSObject.Properties['fingerprint']) { [string]$row.fingerprint } else { '' }
  }
  @{ Counts = $counts; Fps = $fps }
}
function Sort-Ordinal([string[]]$Items) { $a = [string[]]@($Items); [Array]::Sort($a, [StringComparer]::Ordinal); $a }

$b = Read-Baseline $BeforeCsv; $a = Read-Baseline $AfterCsv
$before = $b.Counts; $after = $a.Counts

'FINGERPRINTS (the two sides must differ, or the reindex did not land)'
foreach ($corpus in (Sort-Ordinal (@($b.Fps.Keys) + @($a.Fps.Keys) | Select-Object -Unique))) {
  $fb = if ($b.Fps.ContainsKey($corpus)) { $b.Fps[$corpus] } else { '?' }
  $fa = if ($a.Fps.ContainsKey($corpus)) { $a.Fps[$corpus] } else { '?' }
  $flag = if ($fb -ne $fa) { '' } else { '   <-- IDENTICAL: this corpus was NOT reindexed' }
  '  {0,-8} {1}  ->  {2}{3}' -f $corpus, $fb, $fa, $flag
}
''

$bad = New-Object System.Collections.Generic.List[object]
# Union of keys: a rule present on only ONE side is the case a side-by-side read misses, and it is
# the more alarming one.
$keys = Sort-Ordinal (@($before.Keys) + @($after.Keys) | Select-Object -Unique)
$byCorpus = @{}
foreach ($k in $keys) { $c = $k.Split("`t")[0]; if (-not $byCorpus.ContainsKey($c)) { $byCorpus[$c] = New-Object System.Collections.Generic.List[string] }; $byCorpus[$c].Add($k) }

foreach ($corpus in (Sort-Ordinal @($byCorpus.Keys))) {
  $rows = New-Object System.Collections.Generic.List[object]
  foreach ($key in $byCorpus[$corpus]) {
    $rule = $key.Split("`t")[1]
    $bv = if ($before.ContainsKey($key)) { $before[$key] } else { $null }
    $av = if ($after.ContainsKey($key)) { $after[$key] } else { $null }
    if ($bv -eq $av) { continue }
    $pred = if ($Predicted.Contains($rule)) { $Predicted[$rule] } else { $null }
    if ($null -eq $bv) { $verdict = 'NEW RULE (not in before)' }
    elseif ($null -eq $av) { $verdict = 'VANISHED (no row after)' }
    else {
      $moved = if ($av -gt $bv) { 'up' } else { 'down' }
      if ($null -eq $pred) { $verdict = 'unpredicted' }
      elseif ($pred -eq 'flat') { $verdict = 'VIOLATION: predicted flat' }
      elseif ($pred -ne $moved) { $verdict = "VIOLATION: predicted $pred" }
      else { $verdict = "ok ($pred)" }
    }
    if ($verdict.StartsWith('VIOLATION') -or $verdict.StartsWith('VANISHED')) { $bad.Add(@($corpus, $rule, $bv, $av, $verdict)) }
    $rows.Add(@($rule, $bv, $av, $verdict))
  }
  if ($rows.Count -eq 0) { continue }
  "=== $corpus ==="
  $sorted = @{}; foreach ($r in $rows) { $sorted[$r[0]] = $r }
  foreach ($rule in (Sort-Ordinal @($sorted.Keys))) {
    $r = $sorted[$rule]
    $bs = if ($null -eq $r[1]) { '-' } else { [string]$r[1] }
    $as = if ($null -eq $r[2]) { '-' } else { [string]$r[2] }
    '  {0,-34} {1,8} -> {2,8}   {3}' -f $rule, $bs, $as, $r[3]
  }
  ''
}

# Every PREDICTED rule that did not move at all is worth naming too: a prediction of "down" that
# produced no movement is not a violation, but it is evidence the fix did not reach that rule and
# should be explained.
'PREDICTED RULES THAT DID NOT MOVE'
$still = $false
foreach ($corpus in (Sort-Ordinal @($byCorpus.Keys))) {
  foreach ($rule in $Predicted.Keys) {
    $key = "$corpus`t$rule"
    if ($before.ContainsKey($key) -and $after.ContainsKey($key) -and $before[$key] -eq $after[$key] -and $Predicted[$rule] -ne 'flat') {
      '  {0,-8} {1,-34} {2} (predicted {3})' -f $corpus, $rule, $before[$key], $Predicted[$rule]
      $still = $true
    }
  }
}
if (-not $still) { '  (none)' }
''

if ($bad.Count -gt 0) {
  "VERDICT: $($bad.Count) movement(s) contradict the plan -- STOP and explain each"
  exit 1
}
'VERDICT: every movement matches its prediction'
exit 0
