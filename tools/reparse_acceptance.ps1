#Requires -Version 7.3
<#
  reparse_acceptance.ps1 -- v163 TESTINFRA4 (T8): the re-parse ACCEPTANCE TABLE. A tool, not a runner
  (it is not named run_*.ps1, so the battery never enters it); its guard is run_reparse_acceptance_selftest.ps1.

  Compares an OLD index DB (the 1.61 re-parse) with a NEW one (the 1.63 re-parse), both FILE COPIES in a
  scratch folder, and prints one table:
    0. the file set and the project copies (1.67 COND-SEL, table project_copies: library units re-parsed
       with the project's defines into a project index). Copy rows are counted APART, per DB: a row is a copy
       row when its OWNER is a copy file (file_id; files.id), a ref of one (ref_id) or a symbol of one
       (symbol_id, else the first *_symbol_id column) -- a common-file ref whose TYPE now resolves into a copy
       keeps its row, only the attribute changed; an *_edges row is a copy row when ANY ref / symbol / file
       link lands in a copy (a common-file call edge INTO a copy exists only because the copy resolved it).
       External-content FTS5 tables and their _docsize follow the content table; a schema_meta key ending
       in ':<copy path>' is a copy row. Section 1 then compares the NON-copy rows: when the copies
       are the only growth that is exactly the old file set, so the run is green and says 'N project copies'.
       A new file that is not a copy, or a drop on a common file, stays an UNEXPLAINED row; so does a
       common-file row a copy changed WITHOUT a link (an element type inferred through a copied container):
       explain it with an X row. init_deps names its target by TEXT: a row whose target_unit is a copy unit is
       a copy row, and an OLD '?' row the new DB replaced by rows into copies (the unit has no '?' row left and
       at least one row naming a copy unit) is a copy row of the old side; a '?' row gone with no row into a
       copy stays a common-row drop (1.67 COPYBIND-167). Checked here:
       project_copies rows = files rows that are copies, per DB. While copies are present the FTS5 segment
       tables (<fts>_data / <fts>_idx) cannot be attributed: reported as layout, not judged. No copy on
       either side = whole-table counts, exactly as before.
    1. per-table row counts (drag-lint schema --format json, read-only): old / new / delta; a table whose
       count changed must be EXPLAINED by an X row (-Explain), else it is UNEXPLAINED and the run fails;
       a table present on only one side is reported as ADDED / DROPPED and needs an explanation too: `up` for
       a new one (also when it is empty), `down` for one that is gone.
    2. the summary-line fields of the two re-parse logs (-OldLog / -NewLog; `=== name ... files=N symbols=N
       refs=N walked=N attempted=N up-to-date=N committed=N [..] parse-errors=N ===` per project): files,
       walked, committed, parse-errors per project, old vs new. Rule: committed must equal attempted (no
       rolled-back file) and parse-errors must not grow; a project missing on one side is reported.
    3. the X-row controls (-Controls): each is one read-only SELECT on the OLD or NEW copy compared to a
       number; a control that cannot run is a FAIL (never a skip).
    4. the real DBs are untouched (-RealDb): `-Snapshot <file>` writes size + mtime, `-Compare <file>`
       checks them again.

  Files for -Explain / -Controls are text, one entry per line, `#` starts a comment, fields split by `|`:
    Explain   <table>|<X row id>|<up|down|any>
    Controls  <id>|<old|new>|<SELECT returning one number>|<eq|ne|gt|ge|lt|le>|<number>
  -Explain takes SEVERAL files (comma-separated, also in one argument under pwsh -File): the release's base file
  first, then the pair's own file; a later file's row for a table OVERRIDES the earlier one, and the report notes
  each override (1.68 REPARSE-FINDINGS: ACCEPT-167 needed one hand-merged file per pair).
  Every changed table left UNEXPLAINED gets a sha split on its verdict line: the delta on files present in both
  DBs with the same files.sha256 ('unchanged') vs the rest (source-changed, new, gone; copies excluded), linked
  by file_id, else ref_id -> refs.file_id, else the symbol column -> symbols.file_id; FTS and unlinked tables
  get none. -WriteExplain <f> writes those tables as a per-pair Explain DRAFT: a delta that sits only on
  source-changed / new / gone files (0 on unchanged files, 0 on unlinked rows) is an ACTIVE row
  `<table>|SRC-EDIT auto: ...|up|down`; anything else is a COMMENTED `# <table>|TODO ...` row a human attributes.
  Review the draft, then pass it as the pair's -Explain layer.
  The two DBs must not be the same file and must not live in a _D-RAG folder (a real project DB): the tool
  refuses with exit 2 -- a lane works on copies (LANE-RULES rule 3). Two indexes whose indexer_fingerprint names
  a different plat= or cfg= are not comparable (ACCEPT-167 Cli: a Win32 1.65 OLD vs a Win64 NEW gave 27 red rows
  that meant nothing): exit 2.

  1.71 ACCEPTEXPL: an explain file may name the release its reasons were written for, in a comment line
    # release: 1.69.0-alpha. The FIRST file of -Explain (the release base) is compared with the extractor version
    (v=) of the NEW DB's indexer_fingerprint: a base written for an OLDER release prints a [warn] line (its reasons may
    not be true for this release); under -StrictExplain it is a [FAIL] (exit 1), and so is a base with no header or
    a new DB with no readable v=. -WriteExplain drafts carry the header of the NEW DB. -PairLayerRows <N> (default 0
    = off): a table whose |delta| is over N rows and is explained by the BASE file alone (no later pair layer
    row) prints a [warn] line, a [FAIL] under -StrictExplain -- a new release cannot pass on the old reasons alone.

  Exit: 0 every row green, 1 any UNEXPLAINED / FAIL, 2 setup.
  Run: pwsh -File tools\reparse_acceptance.ps1 -Exe <drag-lint.exe> -OldDb <1.61 copy> -NewDb <1.63 copy>
         [-OldLog <f>] [-NewLog <f>] [-Explain <base>[,<pair>...]] [-WriteExplain <draft>] [-Controls <f>] [-Out <report.txt>]
         [-StrictExplain] [-PairLayerRows <N>]
       pwsh -File ... -Snapshot <file> -RealDb <db>[,<db>...]     (before the re-parse)
       pwsh -File ... -Compare  <file>                             (after it)
#>
[CmdletBinding()]
param(
  [string]$Exe = '', [string]$OldDb = '', [string]$NewDb = '', [string]$OldLog = '', [string]$NewLog = '',
  [string[]]$Explain = @(), [string]$WriteExplain = '', [string]$Controls = '', [string]$Out = '',
  [string]$Snapshot = '', [string]$Compare = '', [string[]]$RealDb = @(),
  [switch]$StrictExplain, [int]$PairLayerRows = 0
)
$ErrorActionPreference = 'Stop'
$script:Bad = 0
function Say([string]$s) { Write-Host $s; if ($Out) { [IO.File]::AppendAllText($Out, $s + "`r`n") } }
function Bad([string]$s) { $script:Bad++; Say ("  [FAIL] " + $s) }
function Ok([string]$s) { Say ("  [ok]   " + $s) }
function Setup([string]$s) { Write-Host ("SETUP: " + $s) -ForegroundColor Red; exit 2 }
if ($Out) { [IO.File]::WriteAllText($Out, '') }

# ---- the real-DB fingerprint (size + mtime) -------------------------------------------------------
if ($Snapshot -or $Compare) {
  if ($Snapshot) {
    if ($RealDb.Count -eq 0) { Setup '-Snapshot needs -RealDb' }
    $lines = foreach ($d in $RealDb) {
      if (-not (Test-Path -LiteralPath $d)) { Setup "no such DB: $d" }
      $i = Get-Item -LiteralPath $d
      '{0}|{1}|{2}' -f $i.FullName, $i.Length, $i.LastWriteTimeUtc.Ticks
    }
    [IO.File]::WriteAllText($Snapshot, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
    Say "snapshot of $($RealDb.Count) real DB(s) written: $Snapshot"; exit 0
  }
  if (-not (Test-Path -LiteralPath $Compare)) { Setup "no snapshot: $Compare" }
  $n = 0
  foreach ($ln in (Get-Content -LiteralPath $Compare)) {
    if (-not $ln.Trim()) { continue }
    $f = $ln.Split('|'); $n++
    if (-not (Test-Path -LiteralPath $f[0])) { Bad "real DB vanished: $($f[0])"; continue }
    $i = Get-Item -LiteralPath $f[0]
    if ($i.Length -eq [long]$f[1] -and $i.LastWriteTimeUtc.Ticks -eq [long]$f[2]) { Ok "unchanged (size + mtime): $($f[0])" }
    else { Bad "real DB CHANGED: $($f[0]) size $($f[1]) -> $($i.Length)" }
  }
  if ($n -eq 0) { Bad 'the snapshot lists no DB (a compare of nothing proves nothing)' }
  if ($script:Bad -gt 0) { exit 1 } else { exit 0 }
}

# ---- setup ------------------------------------------------------------------------------------------
foreach ($p in @($Exe, $OldDb, $NewDb)) { if (-not $p -or -not (Test-Path -LiteralPath $p)) { Setup "not found: '$p'" } }
$oldFull = (Resolve-Path -LiteralPath $OldDb).ProviderPath; $newFull = (Resolve-Path -LiteralPath $NewDb).ProviderPath
if ($oldFull -ieq $newFull) { Setup 'OldDb and NewDb are the same file' }
foreach ($p in @($oldFull, $newFull)) { if ($p -match '(?i)\\_D-RAG\\') { Setup "refusing a DB inside a _D-RAG folder (a real project DB, not a copy): $p" } }

function Get-Tables([string]$Db) {
  $j = (& { $ErrorActionPreference = 'Continue'; & $Exe schema --db $Db --format json 2>&1 } | Out-String)
  try { $o = $j | ConvertFrom-Json -NoEnumerate } catch { Setup "schema JSON unreadable for ${Db}: $($j.Substring(0, [Math]::Min(200, $j.Length)))" }
  $h = [ordered]@{}
  foreach ($t in $o.tables) {
    $h[[string]$t.name] = [long]$t.row_count
    $script:Cols["$Db|$($t.name)"] = @($t.columns | ForEach-Object { if ($_ -is [string]) { $_ } else { [string]$_.name } })
  }
  return $h
}
$script:Cols = @{}
# Every row of a read-only SELECT, positional (rows[][]); a query that cannot run stops the tool (exit 2):
# counts that could not be attributed must never turn into a verdict.
function Get-Rows([string]$Db, [string]$Sql) {
  $all = @(& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $Db --json --limit 0 --timeout-ms 600000 --query $Sql 2>&1 })
  $txt = ($all | Where-Object { $_ -isnot [Management.Automation.ErrorRecord] } | ForEach-Object { "$_" }) -join "`n"
  $o = $null; try { $o = $txt | ConvertFrom-Json -NoEnumerate } catch { $o = $null }
  if ($null -eq $o -or $null -eq $o.rows) {
    $err = ($all | ForEach-Object { "$_" }) -join ' '
    Setup "sql failed on ${Db}: $($err.Substring(0, [Math]::Min(300, $err.Length))) :: $($Sql.Substring(0, [Math]::Min(160, $Sql.Length)))"
  }
  return ,@($o.rows)
}
# The copy-row predicate of one table on one DB (see section 0 in the header), or $null when the table
# has no link to a file. CTEs cf / cs / cr = the copy files / their symbols / their refs. No double quote in the SQL:
# pwsh passes it to the engine as \" and the engine's command line does not unescape it.
function Get-CopyPred([string]$Db, [string]$Table, $Fts) {
  $cols = @($script:Cols["$Db|$Table"])
  if ($Fts.Contains($Table) -or ($Table -match '^(?<b>.+)_docsize$' -and $Fts.Contains($Matches['b']))) {
    $isDoc = -not $Fts.Contains($Table); $f = if ($isDoc) { $Fts[$Table.Substring(0, $Table.Length - 8)] } else { $Fts[$Table] }
    $p = Get-CopyPred $Db $f.Content $Fts
    if (-not $p) { return $null }
    return ('{0} IN (SELECT {1} FROM {2} WHERE {3})' -f $(if ($isDoc) { 'id' } else { 'rowid' }), $f.RowId, $f.Content, $p)
  }
  if ($Table -eq 'files') { return 'id IN (SELECT id FROM cf)' }
  if ($cols -contains 'key' -and $cols -contains 'value') {
    $ofCopy = "IN (SELECT lower(path) FROM files WHERE id IN (SELECT id FROM cf))"
    # 2.13: include_search:<hash> is a list of folders; the file_includes rows of the units that searched it carry the hash.
    # It exists because of the copies when copies carry it and no other unit does.
    $user = "SELECT 1 FROM $Table m WHERE m.key LIKE 'file_includes:%' AND instr(m.value, substr($Table.key, 16)) > 0 AND lower(substr(m.key, 15))"
    return "(lower(substr(key, instr(key, ':') + 1)) $ofCopy OR (key LIKE 'include_search:%' AND EXISTS ($user $ofCopy) AND NOT EXISTS ($user NOT $ofCopy)))"
  }
  if ($cols -contains 'file_id') { return 'file_id IN (SELECT id FROM cf)' }
  # 1.69 PP-INC: pp_inc_variants / pp_inc_regions are shared by host files (pp_inc_hosts). A variant whose
  # every host is a copy exists only because of the copies; one any non-copy host links stays a common row.
  $copyVariant = 'SELECT variant_id FROM pp_inc_hosts GROUP BY variant_id HAVING sum(CASE WHEN file_id IN (SELECT id FROM cf) THEN 0 ELSE 1 END) = 0'
  if ($Table -eq 'pp_inc_variants') { return "id IN ($copyVariant)" }
  if ($Table -eq 'pp_inc_regions') { return "variant_id IN ($copyVariant)" }
  # 1.71 NAMESTABLE: one row per distinct symbol name. A name only copy symbols carry exists because of the copies; a name no
  # symbol carries is not a copy row and stays judged.
  if ($Table -eq 'symbol_names') { return '(name IN (SELECT name FROM symbols WHERE file_id IN (SELECT id FROM cf)) AND name NOT IN (SELECT name FROM symbols WHERE file_id NOT IN (SELECT id FROM cf)))' }
  $symCols = @($cols | Where-Object { $_ -eq 'symbol_id' -or $_ -like '*_symbol_id' })
  if ($Table -like '*_edges') {
    $parts = @($cols | ForEach-Object {
      if ($_ -eq 'ref_id' -or $_ -like '*_ref_id') { "$_ IN (SELECT id FROM cr)" }
      elseif ($_ -eq 'symbol_id' -or $_ -like '*_symbol_id') { "$_ IN (SELECT id FROM cs)" }
      elseif ($_ -like '*_file_id') { "$_ IN (SELECT id FROM cf)" } })
    if ($parts.Count -gt 0) { return '(' + ($parts -join ' OR ') + ')' }
  }
  if ($cols -contains 'ref_id') { return 'ref_id IN (SELECT id FROM cr)' }
  $own = if ($symCols -contains 'symbol_id') { 'symbol_id' } elseif ($symCols.Count -gt 0) { $symCols[0] } else { $null }
  # COPYBIND-167 C2: a row naming a copy UNIT by text (init_deps.target_unit) exists only because the copy bound it.
  if ($cols -contains 'target_unit') {
    $tu = "lower(target_unit) IN (SELECT lower(name) FROM symbols WHERE kind = 'unit' AND file_id IN (SELECT id FROM cf))"
    return $(if ($own) { "($own IN (SELECT id FROM cs) OR $tu)" } else { $tu })
  }
  if ($own) { return "$own IN (SELECT id FROM cs)" }
  return $null
}
# External-content FTS5 tables of one DB: name -> @{ Content; RowId }.
function Get-Fts([string]$Db) {
  $h = @{}
  foreach ($r in (Get-Rows $Db "SELECT name, sql FROM sqlite_master WHERE type = 'table' AND sql LIKE 'CREATE VIRTUAL TABLE%fts5%'")) {
    $m = [regex]::Match([string]$r[1], "content\s*=\s*'(?<c>[^']+)'")
    if (-not $m.Success) { continue }
    $ri = [regex]::Match([string]$r[1], "content_rowid\s*=\s*'(?<r>[^']+)'")
    $h[[string]$r[0]] = @{ Content = $m.Groups['c'].Value; RowId = $(if ($ri.Success) { $ri.Groups['r'].Value } else { 'rowid' }) }
  }
  return $h
}
# Copy rows per table of one DB (tables without a predicate are absent), counted in chunks of 20 tables.
function Get-CopyRows([string]$Db, $Tables, $Fts) {
  $h = @{}; $preds = [ordered]@{}
  foreach ($t in $Tables.Keys) { $p = Get-CopyPred $Db $t $Fts; if ($p) { $preds[$t] = $p } }
  $names = @($preds.Keys)
  $cte = 'WITH cf AS (SELECT file_id AS id FROM project_copies), cs AS (SELECT id FROM symbols WHERE file_id IN (SELECT id FROM cf)), cr AS (SELECT id FROM refs WHERE file_id IN (SELECT id FROM cf)) SELECT '
  for ($i = 0; $i -lt $names.Count; $i += 20) {
    $chunk = @($names[$i..([Math]::Min($i + 19, $names.Count - 1))])
    $sql = $cte + (($chunk | ForEach-Object { "(SELECT count(*) FROM $_ WHERE $($preds[$_]))" }) -join ', ')
    $rows = Get-Rows $Db $sql; $row = $rows[0]
    for ($k = 0; $k -lt $chunk.Count; $k++) { $h[$chunk[$k]] = [long]$row[$k] }
  }
  return $h
}
function Get-Scalar([string]$Db, [string]$Sql) {
  $j = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $Db --json --query $Sql 2>&1 } | Out-String)
  try { $o = $j | ConvertFrom-Json -NoEnumerate } catch { return $null }
  if ($null -eq $o.rows -or @($o.rows).Count -lt 1) { return $null }
  return [double]@($o.rows)[0][0]   # rows are POSITIONAL arrays
}
# The JOIN that links one row of a table to its owning file (alias f), or $null (FTS, unlinked tables).
function Get-FileJoin([string]$Db, [string]$Table) {
  $cols = @($script:Cols["$Db|$Table"])
  if ($Table -eq 'files') { return 'JOIN files f ON f.id = x.id' }
  if ($cols -contains 'file_id') { return 'JOIN files f ON f.id = x.file_id' }
  if ($cols -contains 'ref_id') { return 'JOIN refs lr ON lr.id = x.ref_id JOIN files f ON f.id = lr.file_id' }
  $sc = @($cols | Where-Object { $_ -eq 'symbol_id' }) + @($cols | Where-Object { $_ -like '*_symbol_id' })
  if ($sc.Count -gt 0) { return "JOIN symbols ls ON ls.id = x.$($sc[0]) JOIN files f ON f.id = ls.file_id" }
  return $null
}
# Per-file row counts of one table (copies excluded): lower(path) -> @{ Sha; N }, plus the unlinked remainder.
function Get-FileCounts([string]$Db, [string]$Table, [long]$NonCopyTotal, [bool]$HasCopies) {
  $j = Get-FileJoin $Db $Table
  if (-not $j) { return $null }
  $w = if ($HasCopies) { 'WHERE f.id NOT IN (SELECT file_id FROM project_copies)' } else { '' }
  $h = @{}; $sum = 0L
  foreach ($r in (Get-Rows $Db "SELECT lower(f.path), count(*) FROM $Table x $j $w GROUP BY f.id")) {
    $h[[string]$r[0]] = @{ N = [long]$r[1] }; $sum += [long]$r[1]
  }
  return @{ Files = $h; Unlinked = $NonCopyTotal - $sum }
}
# The sha split of one table's delta (see the header), or $null when either side cannot be linked.
function Get-ShaSplit([string]$Table, [long]$OldN, [long]$NewN) {
  if (-not ($ot.Contains($Table) -and $nt.Contains($Table) -and $ot.Contains('files') -and $nt.Contains('files'))) { return $null }
  $co = Get-FileCounts $oldFull $Table $OldN $so.Has; $cn = Get-FileCounts $newFull $Table $NewN $sn.Has
  if ($null -eq $co -or $null -eq $cn) { return $null }
  if ($null -eq $script:Sha) {
    $script:Sha = @{}
    foreach ($k in @('old', 'new')) { $m = @{}; foreach ($r in (Get-Rows $side[$k].Db 'SELECT lower(path), sha256 FROM files')) { $m[[string]$r[0]] = [string]$r[1] }; $script:Sha[$k] = $m }
  }
  $u = 0L; $c = 0L; $cf = 0
  foreach ($p in (@($co.Files.Keys) + @($cn.Files.Keys) | Sort-Object -Unique)) {
    $a = $co.Files[$p]; $b = $cn.Files[$p]
    $dn = $(if ($b) { $b.N } else { 0L }) - $(if ($a) { $a.N } else { 0L })
    $sa = $script:Sha['old'][$p]; $sb = $script:Sha['new'][$p]
    $same = $sa -and ($sa -eq $sb)
    if ($same) { $u += $dn } elseif ($dn -ne 0) { $c += $dn; $cf++ }
  }
  return @{ Unchanged = $u; Changed = $c; ChangedFiles = $cf; Unlinked = $cn.Unlinked - $co.Unlinked }
}
# 'v=1.70.0-alpha' / '1.69.0-alpha' -> [version] of the numeric part, $null when it has none.
function Get-VersionKey([string]$s) {
  $m = [regex]::Match($s, '^v?(?<n>\d+(?:\.\d+){1,3})')
  if (-not $m.Success) { return $null }
  $v = $null; if ([version]::TryParse($m.Groups['n'].Value, [ref]$v)) { return $v } else { return $null }
}
function Read-Rules([string]$Path) {
  if (-not $Path) { return @() }
  if (-not (Test-Path -LiteralPath $Path)) { Setup "not found: $Path" }
  @(Get-Content -LiteralPath $Path | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
}

# ---- 0. the file set and the project copies (1.67 COND-SEL) ------------------------------------------------
$ot = Get-Tables $oldFull; $nt = Get-Tables $newFull
# 1.68 REPARSE-FINDINGS: a pair parsed for a different platform / config is not comparable (ACCEPT-167 Cli).
$newExtV = ''
if ($ot.Contains('schema_meta') -and $nt.Contains('schema_meta')) {
  $fpq = "SELECT value FROM schema_meta WHERE key = 'indexer_fingerprint'"
  $fo = @(Get-Rows $oldFull $fpq); $fn = @(Get-Rows $newFull $fpq)
  if ($fn.Count -gt 0) { $mv = [regex]::Match([string]$fn[0][0], '(?:^|;)v=(?<v>[^;]*)'); if ($mv.Success) { $newExtV = $mv.Groups['v'].Value } }
  if ($fo.Count -gt 0 -and $fn.Count -gt 0) {
    foreach ($fk in @('plat', 'cfg')) {
      $mo = [regex]::Match([string]$fo[0][0], "(?:^|;)$fk=(?<v>[^;]*)"); $mn = [regex]::Match([string]$fn[0][0], "(?:^|;)$fk=(?<v>[^;]*)")
      if ($mo.Success -and $mn.Success -and $mo.Groups['v'].Value -ine $mn.Groups['v'].Value) {
        Setup "not comparable: indexer_fingerprint $fk=$($mo.Groups['v'].Value) (old) vs $fk=$($mn.Groups['v'].Value) (new) -- re-copy an OLD index of the same platform / config"
      }
    }
  }
}
Say '== 0. file set and project copies (COND-SEL) =='
$side = @{}
foreach ($s in @(@{ K = 'old'; Db = $oldFull; T = $ot }, @{ K = 'new'; Db = $newFull; T = $nt })) {
  $has = $s.T.Contains('project_copies') -and $s.T.Contains('files')
  $q = if ($has) { 'SELECT lower(path), CASE WHEN id IN (SELECT file_id FROM project_copies) THEN 1 ELSE 0 END FROM files' } else { 'SELECT lower(path), 0 FROM files' }
  $paths = @{}
  if ($s.T.Contains('files')) { foreach ($r in (Get-Rows $s.Db $q)) { $paths[[string]$r[0]] = ([long]$r[1] -eq 1) } }
  $side[$s.K] = @{ Db = $s.Db; T = $s.T; Has = $has; Paths = $paths; Rows = $(if ($has) { [long]$s.T['project_copies'] } else { 0L }); Files = @($paths.Values | Where-Object { $_ }).Count }
}
$so = $side['old']; $sn = $side['new']
$onlyNew = @($sn.Paths.Keys | Where-Object { -not $so.Paths.ContainsKey($_) } | Sort-Object)
$onlyOld = @($so.Paths.Keys | Where-Object { -not $sn.Paths.ContainsKey($_) } | Sort-Object)
$newCopies = @($onlyNew | Where-Object { $sn.Paths[$_] }); $newPlain = @($onlyNew | Where-Object { -not $sn.Paths[$_] })
Say ('  files old {0} -> new {1}: common {2}, only-new {3} ({4} project copies, {5} not a copy), only-old {6}' -f $so.Paths.Count, $sn.Paths.Count, ($so.Paths.Count - $onlyOld.Count), $onlyNew.Count, $newCopies.Count, $newPlain.Count, $onlyOld.Count)
foreach ($k in @('old', 'new')) {
  $s = $side[$k]
  if ($s.Has -and $s.Rows -ne $s.Files) { Bad "${k}: project_copies holds $($s.Rows) row(s) but $($s.Files) files row(s) are copies (orphan or duplicate copy rows)" }
}
$copyMode = ($so.Rows + $sn.Rows) -gt 0
$copyRows = @{}; $layout = @{}
if ($copyMode) {
  Say ('  {0} project copies in the new DB (old {1}): their rows are counted apart, section 1 compares the rows of the files that are not copies' -f $sn.Files, $so.Files)
  foreach ($k in @('old', 'new')) {
    $s = $side[$k]
    if ($s.Rows -le 0) { continue }
    $fts = Get-Fts $s.Db
    foreach ($f in $fts.Keys) { $layout["${f}_data"] = $true; $layout["${f}_idx"] = $true }
    $copyRows[$k] = Get-CopyRows $s.Db $s.T $fts
  }
  # COPYBIND-167 C2: an OLD init_deps '?' row (a reaching unit's unbound names) that the new DB REPLACED by rows
  # naming copy units -- the unit has no '?' row any more and at least one row into a copy -- is a copy row of
  # the old side: the copy bound those names. A '?' row that vanished with no copy row stays a common-row drop.
  if ($so.T.Contains('init_deps') -and $sn.T.Contains('init_deps') -and $sn.Rows -gt 0) {
    $qn = "WITH cf AS (SELECT file_id AS id FROM project_copies) SELECT lower(u.qualified_name), lower(d.target_unit), " +
          "CASE WHEN lower(d.target_unit) IN (SELECT lower(name) FROM symbols WHERE kind = 'unit' AND file_id IN (SELECT id FROM cf)) THEN 1 ELSE 0 END " +
          "FROM init_deps d JOIN symbols u ON u.id = d.unit_symbol_id WHERE u.file_id NOT IN (SELECT id FROM cf)"
    $newQ = @{}; $newCopyT = @{}
    foreach ($r in (Get-Rows $sn.Db $qn)) { if ([string]$r[1] -eq '?') { $newQ[[string]$r[0]] = $true }; if ([long]$r[2] -eq 1) { $newCopyT[[string]$r[0]] = $true } }
    $replaced = 0L
    foreach ($r in (Get-Rows $so.Db "SELECT lower(u.qualified_name) FROM init_deps d JOIN symbols u ON u.id = d.unit_symbol_id WHERE d.target_unit = '?'")) {
      if (-not $newQ.ContainsKey([string]$r[0]) -and $newCopyT.ContainsKey([string]$r[0])) { $replaced++ }
    }
    if ($replaced -gt 0) {
      if (-not $copyRows['old']) { $copyRows['old'] = @{} }
      $copyRows['old']['init_deps'] = $(if ($copyRows['old'].Contains('init_deps')) { [long]$copyRows['old']['init_deps'] } else { 0L }) + $replaced
    }
  }
  if ($newPlain.Count -gt 0) { Say ('  only-new, NOT a copy (judged in section 1): ' + (($newPlain | Select-Object -First 5) -join ' | ')) }
  if ($onlyOld.Count -gt 0) { Say ('  only-old (judged in section 1): ' + (($onlyOld | Select-Object -First 5) -join ' | ')) }
} else { Say '  no project copies on either side: section 1 compares whole tables' }
Say ''

# ---- 1. per-table row counts --------------------------------------------------------------------------
Say '== 1. per-table row counts =='
if ($ot.Count -eq 0 -or $nt.Count -eq 0) { Bad "a DB reports no tables (old=$($ot.Count) new=$($nt.Count))" }
$expl = @{}
$explFiles = @($Explain | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if ($explFiles.Count -gt 0) {
  $bf = $explFiles[0]
  if (-not (Test-Path -LiteralPath $bf)) { Setup "not found: $bf" }
  $hm = [regex]::Match([IO.File]::ReadAllText($bf), '(?m)^#\s*release:\s*(?<r>\S+)')
  $msg = $null
  if (-not $hm.Success) { $msg = "explain base $([IO.Path]::GetFileName($bf)) names no release (add '# release: <version>'); its reasons cannot be tied to this release" }
  elseif (-not $newExtV) { $msg = "explain base says release $($hm.Groups['r'].Value), but the new DB has no readable indexer_fingerprint v=" }
  else {
    $vb = Get-VersionKey $hm.Groups['r'].Value; $vn = Get-VersionKey $newExtV
    if ($vb -and $vn -and $vb -lt $vn) { $msg = "explain base $([IO.Path]::GetFileName($bf)) was written for release $($hm.Groups['r'].Value), the new DB is ${newExtV}: its reasons may not be true for this release" }
    elseif (-not $vb -or -not $vn) { $msg = "explain base release '$($hm.Groups['r'].Value)' / new DB v '$newExtV' cannot be compared" }
  }
  if ($msg) { if ($StrictExplain) { Bad $msg } else { Say ('  [warn] ' + $msg) } }
}
foreach ($xf in $explFiles) {
  foreach ($r in (Read-Rules $xf)) {
    $f = $r.Split('|'); if ($f.Count -lt 3) { Setup "bad Explain line: $r" }
    $key = $f[0].Trim().ToLowerInvariant()
    if ($expl.Contains($key) -and $expl[$key].File -ne $xf) { Say "  note: override of '$key': $($expl[$key].X) ($([IO.Path]::GetFileName($expl[$key].File))) -> $($f[1].Trim()) ($([IO.Path]::GetFileName($xf)))" }
    $expl[$key] = @{ X = $f[1].Trim(); Dir = $f[2].Trim().ToLowerInvariant(); File = $xf }
  }
}
$usedExpl = @{}; $script:Sha = $null
$draft = [Collections.Generic.List[string]]::new()
Say ('  {0,-34} {1,12} {2,12} {3,12}  {4}' -f 'table', 'old', 'new', 'delta', 'verdict')
foreach ($name in (@($ot.Keys) + @($nt.Keys) | Sort-Object -Unique)) {
  $oc = if ($copyRows['old'] -and $copyRows['old'].Contains($name)) { [long]$copyRows['old'][$name] } else { 0L }
  $nc = if ($copyRows['new'] -and $copyRows['new'].Contains($name)) { [long]$copyRows['new'][$name] } else { 0L }
  $attr = ($copyRows['old'] -and $copyRows['old'].Contains($name)) -or ($copyRows['new'] -and $copyRows['new'].Contains($name))
  $o = if ($ot.Contains($name)) { $ot[$name] - $oc } else { $null }
  $n = if ($nt.Contains($name)) { $nt[$name] - $nc } else { $null }
  $nv = if ($null -eq $n) { 0 } else { $n }; $ov = if ($null -eq $o) { 0 } else { $o }; $d = ([long]$nv) - ([long]$ov)
  $tag = if ($null -eq $o) { 'ADDED' } elseif ($null -eq $n) { 'DROPPED' } elseif ($d -eq 0) { 'same' } else { 'changed' }
  $verdict = $tag
  $sfx = if (-not $copyMode) { '' } elseif (($oc + $nc) -gt 0) { "  [copy rows $oc -> $nc]" } elseif (-not $attr -and -not $layout.ContainsKey($name)) { '  [whole table]' } else { '' }
  # a table on one side only has a direction of its own: a new table can be empty (2.9)
  $dir = if ($tag -eq 'ADDED') { 'up' } elseif ($tag -eq 'DROPPED') { 'down' } elseif ($d -gt 0) { 'up' } else { 'down' }
  if ($copyMode -and $tag -eq 'changed' -and $layout.ContainsKey($name)) { $verdict = 'layout: FTS5 segment rows, not attributable while project copies are present (not judged)' }
  elseif ($tag -ne 'same') {
    $e = $expl[$name.ToLowerInvariant()]
    $dirOk = $e -and ($e.Dir -eq 'any' -or $e.Dir -eq $dir)
    if ($dirOk) {
      $verdict = "$tag explained by $($e.X)"; $usedExpl[$name.ToLowerInvariant()] = $true
      if ($PairLayerRows -gt 0 -and [Math]::Abs($d) -gt $PairLayerRows -and $explFiles.Count -gt 0 -and $e.File -eq $explFiles[0]) {
        $pm = "table $name delta $d (over $PairLayerRows rows) is explained by the base layer alone ($($e.X)): add a per-pair row for this release"
        if ($StrictExplain) { Bad $pm } else { Say ('  [warn] ' + $pm) }
      }
    }
    else {
      $verdict = if ($e) { "$tag UNEXPLAINED (X row $($e.X) says $($e.Dir), got delta $d)" } else { "$tag UNEXPLAINED" }
      $script:Bad++
      $sp = if ($tag -eq 'changed') { Get-ShaSplit $name $o $n } else { $null }
      if ($null -eq $sp) { $draft.Add("# $name|TODO $tag delta $d, no sha split (not linked to a file)|$dir") }
      else {
        $verdict += "  [sha split: unchanged $($sp.Unchanged), source-changed/new/gone $($sp.Changed) on $($sp.ChangedFiles) file(s), unlinked $($sp.Unlinked)]"
        if ($sp.Unchanged -eq 0 -and $sp.Unlinked -eq 0 -and $sp.Changed -eq $d) { $draft.Add("$name|SRC-EDIT auto: delta $d all on $($sp.ChangedFiles) source-changed/new/gone file(s), 0 on sha-unchanged files|$dir") }
        else { $draft.Add("# $name|TODO delta ${d}: $($sp.Unchanged) on sha-unchanged files, $($sp.Changed) on source-changed/new/gone, $($sp.Unlinked) unlinked|$dir") }
      }
    }
  }
  Say ('  {0,-34} {1,12} {2,12} {3,12}  {4}{5}' -f $name, $(if ($null -eq $o) { '-' } else { $o }), $(if ($null -eq $n) { '-' } else { $n }), $d, $verdict, $sfx)
}
foreach ($k in $expl.Keys) { if (-not $usedExpl.ContainsKey($k)) { Say "  note: Explain row for '$k' ($($expl[$k].X)) matched no changed table" } }
if ($WriteExplain) {
  $hdr = @($(if ($newExtV) { "# release: $newExtV" }),
           "# reparse_acceptance.ps1 -WriteExplain DRAFT $(Get-Date -Format s): review, then pass as this pair's -Explain layer",
           "# old $oldFull", "# new $newFull", '# active rows: delta only on source-changed / new / gone files; # TODO rows need a human X row')
  [IO.File]::WriteAllText($WriteExplain, ((@($hdr) + @($draft)) -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
  Say "  draft Explain written: $WriteExplain ($($draft.Count) row(s), $(@($draft | Where-Object { -not $_.StartsWith('#') }).Count) active)"
}

# ---- 2. summary lines of the re-parse logs --------------------------------------------------------------
Say ''
Say '== 2. re-parse summary lines (files / walked / committed / parse-errors) =='
$rx = '===\s*(?<name>\S+)[^\r\n]*?\sfiles=(?<files>\d+)\s+symbols=(?<symbols>\d+)\s+refs=(?<refs>\d+)\s+walked=(?<walked>\d+)\s+attempted=(?<attempted>\d+)\s+up-to-date=(?<utd>\d+)\s+committed=(?<committed>\d+)\s+\[[^\]]*\]\s*parse-errors=(?<perr>\d+)(?:\s+skipped-non-unit=\d+)?\s*==='
function Read-Summary([string]$Path) {
  $h = [ordered]@{}
  if (-not $Path) { return $h }
  if (-not (Test-Path -LiteralPath $Path)) { Setup "not found: $Path" }
  foreach ($m in [regex]::Matches([IO.File]::ReadAllText($Path), $rx)) {
    $h[$m.Groups['name'].Value] = @{ files = [long]$m.Groups['files'].Value; walked = [long]$m.Groups['walked'].Value; attempted = [long]$m.Groups['attempted'].Value; committed = [long]$m.Groups['committed'].Value; perr = [long]$m.Groups['perr'].Value }
  }
  return $h
}
if ($OldLog -or $NewLog) {
  $os = Read-Summary $OldLog; $ns = Read-Summary $NewLog
  if ($os.Count -eq 0 -and $ns.Count -eq 0) { Bad 'neither log holds a summary line (the pattern matched nothing; a vacuous section is a defect)' }
  Say ('  {0,-26} {1,15} {2,15} {3,15} {4,13}' -f 'project', 'files o->n', 'walked o->n', 'committed o->n', 'perr o->n')
  foreach ($name in (@($os.Keys) + @($ns.Keys) | Sort-Object -Unique)) {
    $o = $os[$name]; $n = $ns[$name]
    if ($null -eq $o -or $null -eq $n) { Bad "project '$name' is in only one log (old=$($null -ne $o) new=$($null -ne $n))"; continue }
    Say ('  {0,-26} {1,15} {2,15} {3,15} {4,13}' -f $name, "$($o.files)->$($n.files)", "$($o.walked)->$($n.walked)", "$($o.committed)->$($n.committed)", "$($o.perr)->$($n.perr)")
    if ($n.committed -ne $n.attempted) { Bad "$name (new): committed=$($n.committed) != attempted=$($n.attempted) (rolled-back files)" }
    if ($n.perr -gt $o.perr) { Bad "${name}: parse-errors grew $($o.perr) -> $($n.perr)" }
    if ($n.files -gt $n.walked -and $n.walked -gt 0) { Bad "$name (new): files=$($n.files) > walked=$($n.walked) (a once-widened DB: needs --rebuild)" }
  }
} else { Say '  (no logs given: section skipped)' }

# ---- 3. the X-row controls ------------------------------------------------------------------------------------
Say ''
Say '== 3. X-row controls =='
$ctl = @(Read-Rules $Controls)
if ($Controls -and $ctl.Count -eq 0) { Bad 'the controls file holds no control (an empty set passes anything)' }
foreach ($c in $ctl) {
  $f = $c.Split('|'); if ($f.Count -lt 5) { Setup "bad Controls line: $c" }
  $id = $f[0].Trim(); $side = $f[1].Trim().ToLowerInvariant(); $sql = $f[2].Trim(); $op = $f[3].Trim().ToLowerInvariant(); $want = [double]$f[4].Trim()
  $db = if ($side -eq 'old') { $oldFull } elseif ($side -eq 'new') { $newFull } else { Setup "bad side in: $c" }
  $v = Get-Scalar $db $sql
  if ($null -eq $v) { Bad "${id} : the query returned nothing / failed on the $side copy: $sql"; continue }
  $pass = switch ($op) { 'eq' { $v -eq $want } 'ne' { $v -ne $want } 'gt' { $v -gt $want } 'ge' { $v -ge $want } 'lt' { $v -lt $want } 'le' { $v -le $want } default { Setup "bad op in: $c" } }
  if ($pass) { Ok "${id} : $v $op $want ($side)" } else { Bad "${id} : got $v, wanted $op $want ($side)" }
}
if (-not $Controls) { Say '  (no controls given: section skipped)' }

Say ''
if ($script:Bad -gt 0) { Say "REPARSE ACCEPTANCE: FAIL ($($script:Bad) red row(s))"; exit 1 }
Say 'REPARSE ACCEPTANCE: PASS'
exit 0
