<#
  check-catalog-sync.ps1 -- MAINTENANCE script (not a test runner, not in the battery).

  WHY: after the PowerShell-to-DLTester conversion wave the bookkeeping files go stale:
    1. tests\dltester\areas\<area>\catalog-rows.txt   "N tests" no longer matches the twin;
    2. tests\dltester\areas\<area>\skipped.lst        lists runners that are deleted or twinned since;
    3. comments in tests\fixtures\** and in the twins name runners that no longer exist.
  This script recomputes the truth from the twins and reports EVERY drift. -Fix repairs 1, 2 and the
  fixture comments of 3 (twin remarks are only reported: a rewrite would collide with the lanes that
  keep merging conversions).

  WHERE THE COUNT COMES FROM (a DUnitX fixture cannot be listed without running it; provider-fed
  tests are expanded at run time):
    MEASURED = distinct test ids per twin unit in the DLTester results file(s) (DLT.Results writes
               one line per test; a run id is one tester process). Per unit the NEWEST run that
               contains the unit wins. Default: C:\TEMP\dltester\results*.tsv, or pass -Results.
               Fresh evidence for the tip: run `run_dltester.ps1 -NoBuild` (full sharded run) first.
    STATIC   = [Test] + [TestCase(...)] attributes in the unit, plus the literal id list of
               TC4Registry.Add('<method>', ['id', ...]) for every [TestCaseProvider('DLTC4Checks')].
               STATIC is EXACT only when every provider method has a literal list in the unit.
  Verdict per row: OK | DRIFT (measured or exact-static differs; -Fix rewrites it) | CONFLICT (measured
  and exact-static disagree: nothing is rewritten, look at the unit) | UNMEASURED (no evidence, no fix).

  Usage (repo root = the folder two levels above this script, or -Repo):
    pwsh -File tests\tools\check-catalog-sync.ps1                     # report only, exit 0 clean / 1 drift
    pwsh -File tests\tools\check-catalog-sync.ps1 -Fix                # also rewrite what it can prove
    pwsh -File tests\tools\check-catalog-sync.ps1 -Report out.txt     # report also to a file
  Encoding of what it rewrites is preserved byte-for-byte except the changed text (7-bit ASCII, CRLF).
#>
[CmdletBinding()]
param(
  [string]   $Repo    = '',
  [string[]] $Results = @(),
  [string]   $Report  = '',
  [switch]   $Fix,
  [switch]   $ListTwins      # also list every twin remark line (thousands: they are provenance, not drift)
)
$ErrorActionPreference = 'Stop'
if (-not $Repo) { $Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }
$areas  = Join-Path $Repo 'tests\dltester\areas'
$tests  = Join-Path $Repo 'tests'
$ascii  = [Text.Encoding]::GetEncoding(28591)   # byte-transparent (latin1): never alters a non-ASCII byte
$out    = [Collections.Generic.List[string]]::new()
function Say([string]$pLine) { $out.Add($pLine); Write-Host $pLine }

# ---- live runners: every run_*.ps1 under tests\ -------------------------------------------------
$live = @{}
foreach ($f in Get-ChildItem -LiteralPath $tests -Recurse -Filter 'run_*' -File | Where-Object { $_.Extension -in '.ps1', '.bat', '.cmd' }) { $live[$f.BaseName] = $f.FullName }

function Test-Live([string]$pName) { $live.ContainsKey($pName) -or $live.ContainsKey(($pName -replace '-.*$', '')) }
# ---- the twin catalog: runner -> unit/area/count --------------------------------------------------
function Get-UnitFile([string]$pArea, [string]$pUnit) {
  $p = Join-Path (Join-Path $areas $pArea) ($pUnit + '.pas'); if (Test-Path -LiteralPath $p) { return $p }
  return $null
}
$rows = [Collections.Generic.List[object]]::new()
$catalogByRunner = @{}
foreach ($cf in Get-ChildItem -LiteralPath $areas -Recurse -Filter 'catalog-rows.txt' -File) {
  $area = $cf.Directory.Name
  $lines = [IO.File]::ReadAllText($cf.FullName, $ascii) -split "`r?`n"
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -eq '') { continue }
    $c = $lines[$i] -split "`t"
    $row = [pscustomobject]@{ File = $cf.FullName; Area = $area; Line = $i; Runner = ($c[0] -replace '\.ps1$', ''); Unit = ''; Cols = $c; CountIdx = -1; Count = $null; Raw = $lines[$i] }
    for ($k = 1; $k -lt $c.Count; $k++) { if ($c[$k] -match '^(\d+) tests?\b') { $row.CountIdx = $k; $row.Count = [int]$Matches[1]; break } }
    if ($c.Count -ge 2 -and $c[1] -like 'DLT.*') { $row.Unit = $c[1] }
    else {                                   # 4-column rows carry no unit: infer it from the runner name
      $camel = ($row.Runner -replace '^run_', '' -replace '_', '').ToLowerInvariant()
      $hit = @(Get-ChildItem -LiteralPath $cf.Directory.FullName -Filter 'DLT.*.pas' -File | Where-Object { $_.BaseName -match '\.([^.]+)$' -and $Matches[1].ToLowerInvariant() -eq $camel })
      if ($hit.Count -eq 1) { $row.Unit = $hit[0].BaseName }
    }
    $rows.Add($row); $catalogByRunner[$row.Runner] = $row
  }
}

# ---- MEASURED: distinct test ids per unit from the results files ------------------------------
if ($Results.Count -eq 0) {
  $Results = @(Get-ChildItem 'C:\TEMP\dltester' -Filter 'results*.tsv' -File -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName)
}
$best = @{}     # unit -> @{ Ts; Run; Ids }
$rx = [regex]'^(DLT\.[A-Za-z0-9_]+\.[A-Za-z0-9_]+)\.T[A-Za-z0-9_]*\.'
foreach ($rf in $Results) {
  $fs = [IO.File]::Open($rf, 'Open', 'Read', 'ReadWrite'); $sr = [IO.StreamReader]::new($fs)
  try {
    while ($null -ne ($line = $sr.ReadLine())) {
      $p = $line.Split("`t"); if ($p.Count -lt 6 -or $p[4] -like 'RUN-*') { continue }
      $m = $rx.Match($p[4]); if (-not $m.Success) { continue }
      $u = $m.Groups[1].Value; $run = $p[1]
      if (-not $best.ContainsKey($u) -or $run -gt $best[$u].Run) { $best[$u] = @{ Run = $run; Ids = [Collections.Generic.HashSet[string]]::new() } }
      if ($best[$u].Run -eq $run) { [void]$best[$u].Ids.Add($p[4]) }
    }
  } finally { $sr.Close() }
}

# ---- STATIC count of one twin unit --------------------------------------------------------------
function Get-StaticCount([string]$pPath) {
  $s = [IO.File]::ReadAllText($pPath, $ascii)
  $n = ([regex]::Matches($s, '(?<![A-Za-z])\[Test\]')).Count + ([regex]::Matches($s, '(?m)^\s*\[TestCase\(')).Count
  $exact = $true
  $prov = [regex]::Matches($s, "(?m)^\s*\[TestCaseProvider\('(\w+)'\)\]\s*\r?\n\s*procedure\s+\w+\.?(\w+)")
  foreach ($pm in $prov) {
    if ($pm.Groups[1].Value -ne 'DLTC4Checks') { $exact = $false; continue }
    $reg = [regex]::Match($s, "TC4Registry\.Add\('" + [regex]::Escape($pm.Groups[2].Value) + "',\s*\[(.*?)\]\s*\)\s*;", 'Singleline')
    if (-not $reg.Success) { $exact = $false; continue }
    $n += ([regex]::Matches($reg.Groups[1].Value, "'(?:[^']|'')*'")).Count
  }
  [pscustomobject]@{ N = $n; Exact = $exact }
}

# ---- 1. catalog-rows ----------------------------------------------------------------------------
Say "== 1. catalog-rows.txt: $($rows.Count) rows, $($Results.Count) results file(s), $($best.Count) measured unit(s) =="
$fixes = @{}   # file -> list of (line index, new text)
$cnt = @{ OK = 0; DRIFT = 0; CONFLICT = 0; UNMEASURED = 0; NOUNIT = 0 }
$groupSum = @{}; $groupRows = @{}   # one unit can twin several runners: the rows' counts then SUM to the unit
foreach ($r in $rows) { if ($null -ne $r.Count -and $r.Unit) { $gk = "$($r.Area)/$($r.Unit)"; $groupSum[$gk] = [int]$groupSum[$gk] + $r.Count; $groupRows[$gk] = [int]$groupRows[$gk] + 1 } }
$seenGroup = @{}
foreach ($r in $rows) {
  if ($null -eq $r.Count) { continue }
  if (-not $r.Unit) { $cnt.NOUNIT++; Say "NOUNIT  $($r.Area)  $($r.Runner)  (row names no fixture unit and none could be inferred)"; continue }
  $gk = "$($r.Area)/$($r.Unit)"; $shared = $groupRows[$gk] -gt 1
  if ($shared -and $seenGroup.ContainsKey($gk)) { continue }
  $seenGroup[$gk] = $true
  $catN = if ($shared) { $groupSum[$gk] } else { $r.Count }
  $uf = Get-UnitFile $r.Area $r.Unit
  $st = if ($uf) { Get-StaticCount $uf } else { $null }
  $me = if ($best.ContainsKey($r.Unit)) { $best[$r.Unit].Ids.Count } else { $null }
  $stTxt = if ($st) { "static=$($st.N)$(if (-not $st.Exact) { '(approx)' })" } else { 'static=n/a' }
  $truth = $null; $why = ''
  if ($null -ne $me -and $st -and $st.Exact -and $st.N -ne $me) { $cnt.CONFLICT++; Say "CONFLICT $($r.Area)  $($r.Unit)  catalog=$catN measured=$me $stTxt"; continue }
  if ($null -ne $me) { $truth = $me; $why = 'measured' } elseif ($st -and $st.Exact) { $truth = $st.N; $why = 'static' }
  if ($null -eq $truth) { $cnt.UNMEASURED++; Say "UNMEASURED $($r.Area)  $($r.Unit)  catalog=$catN $stTxt" + $(if ($uf) { '' } else { '  (unit file missing)' }); continue }
  if ($truth -eq $catN) { $cnt.OK++; continue }
  $cnt.DRIFT++; Say "DRIFT   $($r.Area)  $($r.Unit)  catalog=$catN$(if ($shared) { " (sum of $($groupRows[$gk]) rows)" }) $why=$truth $stTxt"
  if ($shared) { continue }     # a shared unit cannot be split per row from a unit total: report only
  $newC = $r.Cols.Clone(); $newC[$r.CountIdx] = ($newC[$r.CountIdx] -replace '^\d+', [string]$truth)
  if (-not $fixes.ContainsKey($r.File)) { $fixes[$r.File] = @{} }
  $fixes[$r.File][$r.Line] = ($newC -join "`t")
}
Say ("catalog: OK={0} DRIFT={1} CONFLICT={2} UNMEASURED={3} NOUNIT={4}" -f $cnt.OK, $cnt.DRIFT, $cnt.CONFLICT, $cnt.UNMEASURED, $cnt.NOUNIT)

# ---- 2. skipped.lst ------------------------------------------------------------------------------
Say ''
Say '== 2. skipped.lst: entries whose runner is deleted or twinned =='
$skipDrop = @{}; $skipN = 0; $skipTotal = 0
foreach ($sf in Get-ChildItem -LiteralPath $areas -Recurse -Filter 'skipped.lst' -File) {
  $lines = [IO.File]::ReadAllText($sf.FullName, $ascii) -split "`r?`n"
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -eq '') { continue }
    $skipTotal++
    $name = ($lines[$i] -split "`t")[0] -replace '\.ps1$', ''
    $reason = $null
    if ($catalogByRunner.ContainsKey($name)) { $reason = "twinned (catalog row in $($catalogByRunner[$name].Area))" }
    elseif (-not $live.ContainsKey($name)) { $reason = 'runner deleted' }
    if ($reason) {
      $skipN++; Say "STALE   $($sf.Directory.Name)  $name  -- $reason"
      if (-not $skipDrop.ContainsKey($sf.FullName)) { $skipDrop[$sf.FullName] = @{} }; $skipDrop[$sf.FullName][$i] = $true
    }
  }
}
Say "skipped.lst: $skipN stale of $skipTotal entries"

# ---- 3. comments naming deleted runners ----------------------------------------------------------
Say ''
Say '== 3. comments naming a deleted runner (fixtures: fixed with -Fix; twin remarks: report only) =='
function Get-CommentHits([string]$pPath, [bool]$pIsPascalOrSql) {
  # returns line indexes + the match text of run_* tokens that sit inside a comment
  $res = [Collections.Generic.List[object]]::new()
  $lines = [IO.File]::ReadAllText($pPath, $ascii) -split "`r?`n"
  $inBrace = $false; $inStar = $false
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]; if ($l -notmatch 'run_[A-Za-z0-9_]+' -and -not $inBrace -and -not $inStar) { continue }
    $cmt = [Text.StringBuilder]::new(); $q = $false; $j = 0
    while ($j -lt $l.Length) {
      $ch = $l[$j]; $two = if ($j + 1 -lt $l.Length) { $l.Substring($j, 2) } else { '' }
      if ($inBrace) { [void]$cmt.Append($ch); if ($ch -eq '}') { $inBrace = $false }; $j++; continue }
      if ($inStar)  { [void]$cmt.Append($ch); if ($two -eq '*)') { [void]$cmt.Append(')'); $inStar = $false; $j += 2 } else { $j++ }; continue }
      if ($q) { if ($ch -eq "'") { $q = $false }; $j++; continue }
      if ($ch -eq "'") { $q = $true; $j++; continue }
      if ($two -eq '//' -or ($pIsPascalOrSql -and $two -eq '--')) { [void]$cmt.Append($l.Substring($j)); break }
      if ($ch -eq '{') { $inBrace = $true; [void]$cmt.Append($ch); $j++; continue }
      if ($two -eq '(*') { $inStar = $true; [void]$cmt.Append($two); $j += 2; continue }
      $j++
    }
    if ($cmt.Length -gt 0 -and $cmt.ToString() -match 'run_[A-Za-z0-9_]+') { $res.Add([pscustomobject]@{ Line = $i; Text = $lines[$i] }) }
  }
  $res
}
$tokRx = [regex]'(?<!retired runner )(?:tests[\\/](?:autotest[\\/])?)?\b(run_[A-Za-z0-9_]+(?:-[A-Za-z0-9]+)*)(\.ps1|\.bat|\.cmd)?'
$unitByRunner = @{}
foreach ($r in $rows) { if ($r.Unit) { $unitByRunner[$r.Runner] = $r.Unit } }
$fixEdits = @{}; $fxN = 0; $twN = 0; $fxSkip = 0
$srcText = $null      # lazy: every test source outside fixtures\ (for the byte-compare heuristic)
$byteRx = 'GetFileHash|Get-FileHash|THashSHA|THashMD5|ReadAllBytes|CompareFiles|Compare-Object|golden|start_byte|byte_off'
function Test-ByteCompared([string]$pBase) {
  # a fixture whose file name appears in a test source that also hashes / byte-compares / diffs against a golden
  # is NOT touched (editing a comment would move offsets or change the bytes the test pins)
  if ($null -eq $script:srcText) {
    $script:srcText = @{}
    foreach ($sf in Get-ChildItem -LiteralPath $tests -Recurse -Include '*.pas', '*.ps1' -File | Where-Object { $_.FullName -notmatch '\\fixtures\\' -and $_.FullName -ne $PSCommandPath }) { $script:srcText[$sf.FullName] = [IO.File]::ReadAllText($sf.FullName, $ascii) }
  }
  foreach ($kv in $script:srcText.GetEnumerator()) { if ($kv.Value.Contains($pBase) -and $kv.Value -match $byteRx) { return $kv.Key } }
  return $null
}
foreach ($ff in Get-ChildItem -LiteralPath (Join-Path $tests 'fixtures') -Recurse -File -Include '*.pas', '*.dpr', '*.inc', '*.sql' -ErrorAction SilentlyContinue) {
  $isSql = $ff.Extension -eq '.sql'
  foreach ($h in (Get-CommentHits $ff.FullName ($true))) {
    $dead = @($tokRx.Matches($h.Text) | Where-Object { -not (Test-Live $_.Groups[1].Value) })
    if ($dead.Count -eq 0) { continue }
    $rel = $ff.FullName.Substring($Repo.Length + 1)
    $bc = Test-ByteCompared $ff.Name
    if ($bc) { $fxSkip++; Say "FIXTURE-SKIP ${rel}:$($h.Line + 1)  $(($dead | ForEach-Object { $_.Groups[1].Value }) -join ', ')  (name appears in byte-comparing test $($bc.Substring($Repo.Length + 1)))"; continue }
    $fxN++
    $new = $tokRx.Replace($h.Text, {
        param($m) $rn = $m.Groups[1].Value
        if (Test-Live $rn) { return $m.Value }
        if ($unitByRunner.ContainsKey($rn)) { return 'DLTester twin ' + $unitByRunner[$rn] }
        return "retired runner $rn"
      })
    Say "FIXTURE ${rel}:$($h.Line + 1)  $(($dead | ForEach-Object { $_.Groups[1].Value }) -join ', ')"
    if (-not $fixEdits.ContainsKey($ff.FullName)) { $fixEdits[$ff.FullName] = @{} }; $fixEdits[$ff.FullName][$h.Line] = $new
  }
}
foreach ($tf in Get-ChildItem -LiteralPath $areas -Recurse -Filter 'DLT.*.pas' -File) {
  foreach ($h in (Get-CommentHits $tf.FullName $false)) {
    $dead = @($tokRx.Matches($h.Text) | Where-Object { -not (Test-Live $_.Groups[1].Value) })
    if ($dead.Count -eq 0) { continue }
    $twN++; if ($ListTwins) { Say "TWIN   $($tf.FullName.Substring($Repo.Length + 1)):$($h.Line + 1)  $(($dead | ForEach-Object { $_.Groups[1].Value }) -join ', ')" }
  }
}
Say "comments: fixture comment lines=$fxN (skipped as byte-compared: $fxSkip) twin remark lines=$twN"

# ---- -Fix ----------------------------------------------------------------------------------------
function Set-Lines([string]$pPath, [hashtable]$pEdits, [hashtable]$pDrop) {
  $raw = [IO.File]::ReadAllText($pPath, $ascii)
  $crlf = $raw.Contains("`r`n"); $lines = $raw -split "`r?`n"
  $keep = [Collections.Generic.List[string]]::new()
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($pDrop -and $pDrop.ContainsKey($i)) { continue }
    $keep.Add($(if ($pEdits -and $pEdits.ContainsKey($i)) { $pEdits[$i] } else { $lines[$i] }))
  }
  [IO.File]::WriteAllText($pPath, ($keep -join $(if ($crlf) { "`r`n" } else { "`n" })), $ascii)
}
if ($Fix) {
  foreach ($f in $fixes.Keys) { Set-Lines $f $fixes[$f] $null }
  foreach ($f in $skipDrop.Keys) { Set-Lines $f $null $skipDrop[$f] }
  foreach ($f in $fixEdits.Keys) { Set-Lines $f $fixEdits[$f] $null }
  Say ''; Say "FIXED: $($fixes.Count) catalog file(s), $($skipDrop.Count) skipped.lst file(s), $($fixEdits.Count) fixture file(s)"
}
$drift = $cnt.DRIFT + $cnt.CONFLICT + $skipN + $fxN
Say ''; Say "TOTAL drift items (catalog DRIFT+CONFLICT, stale skipped.lst, fixture comments): $drift; twin remarks to review: $twN"
if ($Report) { [IO.File]::WriteAllText($Report, (($out -join "`r`n") + "`r`n"), $ascii) }
exit $(if ($drift -gt 0 -and -not $Fix) { 1 } else { 0 })
