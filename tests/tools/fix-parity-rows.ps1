# fix-parity-rows.ps1 -- re-runnable: rewrites hand PARITY.tsv rows the matcher disagrees with.
# For each tests\dltester\areas\<a> with TWINNED.txt:
#   1. runs DLBattery --match-parity <a> --out <scratch> (never into the area: without --out it overwrites PARITY.tsv)
#   2. rows whose key+label the matcher resolves to a test not among the hand tests -> test column := matcher's test
#      (only when the matcher confidence is >= -MinConf, default 0.50 (the matcher emits 0.60+ here); lower ones are listed, not rewritten)
#   3. identical duplicate rows within an area are dropped (first kept)
#   4. a key+label present in two areas is kept only where the matcher resolved it (twin really asserts it);
#      when both or neither resolve, the first area (alphabetical) keeps it and the other is listed
#   5. AGREE.tsv: a runner key listed twice keeps its first line
#   6. with -Stub <stub-engine.exe> (and optionally -Tester <DLTester1 repo, default -Repo>): P3 wants a RED.tsv row per mapped test.
#      Every test now mapped but without a row is run under the stub engine (run_dltester.ps1 -EngineMode exe -Exe <stub>); a test that FAILS there
#      gets a row (flip = engine replaced by a stub, observed = its own failure line). A mapped test that still passes under the stub is listed in
#      <Out>\red-missing.tsv and gets no row (P3 stays red for it: it needs a real flip-build-run).
#   7. with -RevertUnproven (after step 6, before committing): a row whose new test got no RED row goes back to the test git show HEAD: has for
#      the same key+label, so P3 stays green and no label is mapped to a test without flip proof; those rows are the work list in red-missing.tsv.
#   8. a row label that is not in the runner's .labels file but is when every '*' becomes '<*>' (the harvest writes a placeholder for a number) is renamed.
# Use -Report to change nothing and print the counts. Encoding stays 7-bit ASCII + CRLF.
param(
  [string]$Repo = (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent),
  [string]$Exe = '',
  [string]$Out = '',
  [double]$MinConf = 0.5,
  [switch]$Report,
  [string]$Stub = '',
  [switch]$RevertUnproven
)
$ErrorActionPreference = 'Stop'
if (-not $Exe) { $Exe = Join-Path $Repo 'tests\dltester\battery\Win64\Debug\DLBattery.exe' }
if (-not $Out) { $Out = Join-Path ([IO.Path]::GetTempPath()) 'fix-parity-rows' }
$areas = Join-Path $Repo 'tests\dltester\areas'
$enc = [Text.Encoding]::ASCII
$low = [Collections.Generic.List[string]]::new()
$stat = [ordered]@{ rewritten = 0; lowconf = 0; dupInArea = 0; dupAcross = 0; relabelled = 0; agreeDup = 0; areaFail = 0 }
$labelDir = Join-Path $Repo 'tests\dltester\parity\labels'
$labelCount = @{}
function Get-LabelCount([string]$pKey, [string]$pLabel) {
  if (-not $labelCount.ContainsKey($pKey)) {
    $m = @{}
    $lf = Join-Path $labelDir "$pKey.labels"
    if (Test-Path $lf) { foreach ($r in Get-Content $lf) { $c = $r -split "`t"; if ($c.Count -ge 3) { $n = 0; if ([int]::TryParse($c[2], [ref]$n)) { $m[$c[0]] = $n } } } }
    $labelCount[$pKey] = $m
  }
  if ($labelCount[$pKey].ContainsKey($pLabel)) { return $labelCount[$pKey][$pLabel] } else { return 1 }
}function Get-LabelSet([string]$pKey) {
  [void](Get-LabelCount $pKey '')
  return $labelCount[$pKey]
}
$autoByArea = @{}; $handLines = @{}
foreach ($a in Get-ChildItem $areas -Directory | Sort-Object Name) {
  if (-not (Test-Path (Join-Path $a.FullName 'TWINNED.txt'))) { continue }
  $pf = Join-Path $a.FullName 'PARITY.tsv'
  if (-not (Test-Path $pf)) { continue }
  $o = Join-Path $Out $a.Name
  $null = New-Item -ItemType Directory -Force $o
  $last = & $Exe --match-parity $a.Name --repo $Repo --out $o 2>&1 | Select-Object -Last 1
  if ($last -notmatch '^MATCH ') { Write-Warning "$($a.Name): $last (area left untouched)"; $stat.areaFail++; continue }
  $auto = @{}
  if (Test-Path "$o\PARITY.tsv") {
    foreach ($r in Get-Content "$o\PARITY.tsv") {
      $c = $r -split "`t"
      if ($c.Count -ge 5) { $conf = [double](($c[4] -replace '^auto\s+','') -replace ',', '.'); $auto["$($c[0])`t$($c[1])"] = @{ Test = $c[2]; Conf = $conf } }
    }
  }
  $autoByArea[$a.Name] = $auto
  $handLines[$a.Name] = @(Get-Content $pf)
}
# step 4 pre-pass: who holds each key first
$owner = @{}
foreach ($an in ($handLines.Keys | Sort-Object)) {
  foreach ($r in $handLines[$an]) {
    if ($r -match '^\s*(#|$)') { continue }
    $c = $r -split "`t"; if ($c.Count -lt 3) { continue }
    $k = "$($c[0])`t$($c[1])"
    if (-not $owner.ContainsKey($k)) { $owner[$k] = @() }
    if ($owner[$k] -notcontains $an) { $owner[$k] += $an }
  }
}
$across = @{}
foreach ($k in $owner.Keys) {
  if ($owner[$k].Count -lt 2) { continue }
  $res = @($owner[$k] | Where-Object { $autoByArea[$_].ContainsKey($k) })
  $keep = if ($res.Count -ge 1) { $res[0] } else { $owner[$k][0] }
  $across[$k] = $keep
}
foreach ($an in ($handLines.Keys | Sort-Object)) {
  $auto = $autoByArea[$an]
  $lines = $handLines[$an]
  # hand tests per key
  $hand = @{}
  foreach ($r in $lines) { if ($r -match '^\s*(#|$)') { continue }; $c = $r -split "`t"; if ($c.Count -lt 3) { continue }; $k = "$($c[0])`t$($c[1])"; if (-not $hand.ContainsKey($k)) { $hand[$k] = @() }; $hand[$k] += $c[2] }
  $seen = @{}; $outRows = [Collections.Generic.List[string]]::new(); $changed = $false
  foreach ($r in $lines) {
    if ($r -match '^\s*(#|$)') { $outRows.Add($r); continue }
    $c = $r -split "`t"
    if ($c.Count -lt 3) { $outRows.Add($r); continue }
    $k = "$($c[0])`t$($c[1])"
    if ($across.ContainsKey($k) -and $across[$k] -ne $an) { $stat.dupAcross++; $changed = $true; continue }
    if ($auto.ContainsKey($k) -and ($hand[$k] -notcontains $auto[$k].Test)) {
      if ($auto[$k].Conf -ge $MinConf) { $c[2] = $auto[$k].Test; $stat.rewritten++; $changed = $true } else { $stat.lowconf++; $low.Add("$an`t$k`thand=$($hand[$k] -join ',')`tauto=$($auto[$k].Test)`t$($auto[$k].Conf)") }
    }
    $lbl = Get-LabelSet $c[0]
    if ($lbl.Count -gt 0 -and -not $lbl.ContainsKey($c[1])) { $alt = ($c[1] -replace '(?<!<)\*(?!>)', '<*>'); if ($lbl.ContainsKey($alt)) { $c[1] = $alt; $stat.relabelled++; $changed = $true }
      else { $rx = '^' + ([regex]::Escape($c[1]) -replace '\\\*', '(?:\{\d+\}|<\*>)') + '$'; $hit = @($lbl.Keys | Where-Object { $_ -match $rx }); if ($hit.Count -eq 1) { $c[1] = $hit[0]; $stat.relabelled++; $changed = $true } } }
    $line = $c -join "`t"
    $dk = "$($c[0])`t$($c[1])`t$($c[2])"
    # a label printed n > 1 times needs its n rows (P1 multiplicity): only a label counted once (or unknown) loses an identical repeat
    if ($seen.ContainsKey($dk) -and (Get-LabelCount $c[0] $c[1]) -le 1) { $stat.dupInArea++; $changed = $true; continue }
    $seen[$dk] = 1
    $outRows.Add($line)
  }
  if ($changed -and -not $Report) {
    [IO.File]::WriteAllText((Join-Path $areas "$an\PARITY.tsv"), (($outRows -join "`r`n") + "`r`n"), $enc)
  }
}
[IO.File]::WriteAllLines((Join-Path $Out 'lowconf.tsv'), $low)
# step 5: AGREE.tsv
$ag = Join-Path $Repo 'tests\dltester\parity\AGREE.tsv'
$aseen = @{}; $aout = [Collections.Generic.List[string]]::new()
foreach ($r in Get-Content $ag) {
  if ($r -match '^\s*(#|$)') { $aout.Add($r); continue }
  $k = ($r -split "`t")[0]
  if ($aseen.ContainsKey($k)) { $stat.agreeDup++; continue }
  $aseen[$k] = 1; $aout.Add($r)
}
if ($stat.agreeDup -gt 0 -and -not $Report) { [IO.File]::WriteAllText($ag, (($aout -join "`r`n") + "`r`n"), $enc) }
$stat.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }
# step 6: RED rows for the newly mapped tests (needs DLTester1.exe built in -Repo and a stub engine)
if ($Stub -and -not $Report) {
  $runner = Join-Path $Repo 'tests\dltester\run_dltester.ps1'
  $flip = 'engine replaced by a stub (stub-engine.exe: prints nothing useful, exits 0, no index / sql output)'
  $missing = [Collections.Generic.List[string]]::new(); $added = 0
  foreach ($an in ($handLines.Keys | Sort-Object)) {
    $dir = Join-Path $areas $an
    $mapped = @{}
    foreach ($r in Get-Content (Join-Path $dir 'PARITY.tsv')) { if ($r -match '^\s*(#|$)') { continue }; $c = $r -split "`t"; if ($c.Count -ge 3) { $mapped[$c[2]] = 1 } }
    $redf = Join-Path $dir 'RED.tsv'
    $have = @{}
    if (Test-Path $redf) { foreach ($r in Get-Content $redf) { $c = $r -split "`t"; if ($c.Count -ge 1) { $have[$c[0]] = 1 } } }
    $need = @($mapped.Keys | Where-Object { -not $have.ContainsKey($_) } | Sort-Object)
    if ($need.Count -eq 0) { continue }
    $byClass = $need | Group-Object { ($_ -split '\.')[0] }
    $newRows = [Collections.Generic.List[string]]::new()
    foreach ($g in $byClass) {
      $hit = Get-ChildItem $dir -Filter '*.pas' | Select-String -Pattern "^\s*$($g.Name)\s*=\s*class" -List | Select-Object -First 1
      if (-not $hit) { foreach ($x in $g.Group) { $missing.Add("$an`t$x`tno unit declares the class") }; continue }
      $unit = [IO.Path]::GetFileNameWithoutExtension($hit.Path)
      $log = & pwsh -NoProfile -File $runner -NoBuild -EngineMode exe -Exe $Stub -Run $unit 2>&1 | Out-String -Stream
      $fails = @{}
      foreach ($ln in $log) { if ($ln -match '^\[FAIL\] (\S+)\s') { $fails[$Matches[1]] = $ln } }
      foreach ($x in $g.Group) {
        if ($fails.ContainsKey($x)) {
          $obs = ($fails[$x] -replace '[^\x20-\x7E]', '?'); if ($obs.Length -gt 300) { $obs = $obs.Substring(0, 300) }
          $newRows.Add("$x`t$flip`t1 of 1 cases failed; first: $obs"); $added++
        } else { $missing.Add("$an`t$x`tpasses under the stub engine") }
      }
    }
    if ($newRows.Count -gt 0) {
      $cur = if (Test-Path $redf) { [IO.File]::ReadAllText($redf) } else { '' }
      if ($cur -and -not $cur.EndsWith("`n")) { $cur += "`r`n" }
      [IO.File]::WriteAllText($redf, $cur + (($newRows -join "`r`n") + "`r`n"), $enc)
    }
  }
  [IO.File]::WriteAllLines((Join-Path $Out 'red-missing.tsv'), $missing)
  "redRowsAdded=$added"; "redMissing=$($missing.Count)"
}# step 7: put unproven rows back on their committed test
if ($RevertUnproven -and -not $Report -and (Test-Path (Join-Path $Out 'red-missing.tsv'))) {
  $unproven = @{}
  foreach ($r in Get-Content (Join-Path $Out 'red-missing.tsv')) { $c = $r -split "`t"; $unproven["$($c[0])`t$($c[1])"] = 1 }
  $reverted = 0
  foreach ($an in ($handLines.Keys | Sort-Object)) {
    $rel = "tests/dltester/areas/$an/PARITY.tsv"
    $headRows = @(& git -C $Repo show "HEAD:$rel" 2>$null)
    $headTest = @{}
    foreach ($r in $headRows) { $c = $r -split "`t"; if ($c.Count -ge 3 -and -not $headTest.ContainsKey("$($c[0])`t$($c[1])")) { $headTest["$($c[0])`t$($c[1])"] = $c[2] } }
    $pf = Join-Path $areas "$an\PARITY.tsv"; $cur = @(Get-Content $pf); $changed = $false
    for ($i = 0; $i -lt $cur.Count; $i++) {
      if ($cur[$i] -match '^\s*(#|$)') { continue }
      $c = $cur[$i] -split "`t"; if ($c.Count -lt 3) { continue }
      if ($unproven.ContainsKey("$an`t$($c[2])") -and $headTest.ContainsKey("$($c[0])`t$($c[1])") -and $headTest["$($c[0])`t$($c[1])"] -ne $c[2]) {
        $c[2] = $headTest["$($c[0])`t$($c[1])"]; $cur[$i] = $c -join "`t"; $reverted++; $changed = $true }
    }
    if ($changed) { [IO.File]::WriteAllText($pf, (($cur -join "`r`n") + "`r`n"), $enc) }
  }
  "revertedUnproven=$reverted"
}