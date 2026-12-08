<#
  golden_store_diff.ps1 -- v168 STORE2-HARNESS. Golden ROW-IDENTITY proof for a storage change: two engines must write
  the same rows into every table of the index.

    pwsh -File tests\autotest\golden_store_diff.ps1 -ExeA <base engine> -ExeB <changed engine> [-Mode fresh|inplace|both]
         [-Size small|full | -Corpus <dir>] [-WorkDir <dir>] [-Deep] [-PerturbB "<sql>"] [-KeepDumps] [-Quiet]
    pwsh -File tests\autotest\golden_store_diff.ps1 -CompareDbA <a.sqlite> -CompareDbB <b.sqlite> [-Root <indexed dir>]

  fresh   : index the corpus with A into one new DB and with B into another; compare.
  inplace : index the pristine corpus with A (base DB), apply the fixed edit set (touch / append / shift / add routine /
            delete unit / DFM caption / new unit, chosen by ordinal position so every run picks the same files), copy
            the base DB twice and re-index it in place once with A and once with B; compare the two results.
  Both engines index the SAME corpus path (WorkDir\corpus), with WorkDir as the current directory (no local
  .drag-lint.json is picked up from a repo above). Engine DBs live only under WorkDir.

  Comparison (per table, every table in sqlite_master, union of both DBs):
  * surrogate ids are REMAPPED to content keys: files -> path; symbols -> path:line:col:kind:qualified_name[:v];
    refs -> path:line:col-endline:endcol:kind:name[:v]; fb_relations -> name. Declared foreign keys plus the
    implicit ones below are followed; a table's own INTEGER PRIMARY KEY id is dropped. An id that points nowhere is
    written as <dangling> (0 / negative sentinels stay as they are). Paths lose the indexed root prefix.
  * masked: columns named *_at / *_at_unix / *_at_fingerprint (timestamps, engine stamp); schema_meta 10-digit unix
    times; schema_meta indexer_fingerprint / resolver_fingerprint / grammar_dlls / purity_inputs / concept_derived_stamp_unix (version stamps; -KeepVersionStamps
    compares them).
  * FTS5 tables: the virtual table is compared through fts5vocab ('col': term, column, docs, hits), so a rowid change
    is invisible but a different index is not; the FTS shadow tables (_data _idx _docsize _config) are skipped.
  * ~schema: every sqlite_master row (type, name, table, sql) except sqlite_autoindex_*.
  * rows are rendered as tab-separated text (NULL = \N, blob = x'hex'), sorted ordinally and diffed as multisets.
  Console: per-table counts "rows A / rows B / only-A / only-B" (non-empty tables; -Quiet: differing tables only),
  then "RESULT <mode>: IDENTICAL|DIFFERENT (<n> table(s): ...)". Diffs go to WorkDir\<mode>\diff\<table>.diff
  (first -MaxDiffLines lines per side). Dumps are deleted on IDENTICAL unless -KeepDumps.
  Exit: 0 identical, 1 any difference, 2 harness / engine error.

  -RenumberB: shift every files / symbols / refs id in B's DB (and every reference to it) before the compare: content is
  unchanged, so the result MUST stay IDENTICAL (proves the id remap). Compare mode works on a copy of -CompareDbB.
  -PerturbB "<sql>": run this SQL on B's DB after B's last index of each mode (positive control: a dropped edge or a
  changed row MUST give exit 1 and name the table). It must change at least one row, or the run is an error.
#>
[CmdletBinding()]
param(
  [string]$ExeA = '',
  [string]$ExeB = '',
  [ValidateSet('fresh', 'inplace', 'both')][string]$Mode = 'both',
  [ValidateSet('small', 'full')][string]$Size = 'small',
  [string]$Corpus = '',
  [string]$WorkDir = '',
  [switch]$Deep,
  [string]$PerturbB = '',
  [switch]$RenumberB,
  [string]$CompareDbA = '',
  [string]$CompareDbB = '',
  [string]$Root = '',
  [int]$MaxDiffLines = 200,
  [switch]$KeepDumps,
  [switch]$KeepVersionStamps,
  [switch]$Quiet,
  [string]$SqliteDll = ''
)
$ErrorActionPreference = 'Stop'

if (-not ('DlGoldenStore1' -as [type])) {
  Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Globalization; using System.IO;
using System.Runtime.InteropServices; using System.Text; using System.Text.RegularExpressions;
public static class DlGoldenStore1 {
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string p);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_open_v2(byte[] f, out IntPtr db, int flags, IntPtr vfs);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_exec(IntPtr db, byte[] sql, IntPtr cb, IntPtr arg, IntPtr err);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_close(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_total_changes(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_errmsg(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_prepare_v2(IntPtr db, byte[] sql, int n, out IntPtr st, IntPtr tail);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_step(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_finalize(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_count(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_type(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern long sqlite3_column_int64(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern double sqlite3_column_double(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_column_text(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_column_blob(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_bytes(IntPtr st, int i);
  public static string DllPath = null;
  static bool loaded = false;
  static byte[] Z(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
  static string Err(IntPtr db) { return Marshal.PtrToStringUTF8(sqlite3_errmsg(db)); }
  static IntPtr Open(string file, int flags) {
    if (!loaded && DllPath != null) { if (LoadLibraryW(DllPath) == IntPtr.Zero) throw new Exception("cannot load " + DllPath); loaded = true; }
    IntPtr db; int rc = sqlite3_open_v2(Z(file), out db, flags, IntPtr.Zero);
    if (rc != 0) { sqlite3_close(db); throw new Exception("sqlite open rc=" + rc + " " + file); }
    return db;
  }
  // read-write; returns rows changed by the whole script (sqlite3_total_changes), throws on an error
  public static int Exec(string file, string sql) {
    IntPtr db = Open(file, 2);
    try {
      int rc = sqlite3_exec(db, Z(sql), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
      if (rc != 0) throw new Exception("sqlite exec rc=" + rc + " " + Err(db) + " : " + sql);
      return sqlite3_total_changes(db);
    } finally { sqlite3_close(db); }
  }
  static string Esc(string s) {
    if (s.IndexOfAny(new char[] { '\\', '\t', '\n', '\r' }) < 0) return s;
    return s.Replace("\\", "\\\\").Replace("\t", "\\t").Replace("\n", "\\n").Replace("\r", "\\r");
  }
  static List<string> Rows(IntPtr db, string sql, string root) {
    IntPtr st; int rc = sqlite3_prepare_v2(db, Z(sql), -1, out st, IntPtr.Zero);
    if (rc != 0) throw new Exception("sqlite prepare rc=" + rc + " " + Err(db) + " : " + sql);
    var rows = new List<string>(); var sb = new StringBuilder();
    try {
      while (true) {
        rc = sqlite3_step(st);
        if (rc == 101) break;
        if (rc != 100) throw new Exception("sqlite step rc=" + rc + " " + Err(db) + " : " + sql);
        int n = sqlite3_column_count(st); sb.Clear();
        for (int i = 0; i < n; i++) {
          if (i > 0) sb.Append('\t');
          int t = sqlite3_column_type(st, i);
          if (t == 1) sb.Append(sqlite3_column_int64(st, i).ToString(CultureInfo.InvariantCulture));
          else if (t == 2) sb.Append(sqlite3_column_double(st, i).ToString("R", CultureInfo.InvariantCulture));
          else if (t == 3) {
            IntPtr p = sqlite3_column_text(st, i); int len = sqlite3_column_bytes(st, i);
            byte[] b = new byte[len]; if (len > 0) Marshal.Copy(p, b, 0, len);
            string s = Encoding.UTF8.GetString(b);
            if (!string.IsNullOrEmpty(root)) s = s.Replace(root + "\\", "", StringComparison.OrdinalIgnoreCase).Replace(root, "<root>", StringComparison.OrdinalIgnoreCase);
            sb.Append(Esc(s));
          } else if (t == 4) {
            IntPtr p = sqlite3_column_blob(st, i); int len = sqlite3_column_bytes(st, i);
            byte[] b = new byte[len]; if (len > 0) Marshal.Copy(p, b, 0, len);
            sb.Append("x'").Append(Convert.ToHexString(b)).Append('\'');
          } else sb.Append("\\N");
        }
        rows.Add(sb.ToString());
      }
    } finally { sqlite3_finalize(st); }
    return rows;
  }
  // read-only; first column of the first row as text ("" when no row)
  public static string Scalar(string file, string sql) {
    IntPtr db = Open(file, 1);
    try { var r = Rows(db, sql, null); return r.Count > 0 ? r[0].Split('\t')[0] : ""; } finally { sqlite3_close(db); }
  }
  // read-only; all rows, tab-separated
  public static string[] Query(string file, string sql) {
    IntPtr db = Open(file, 1);
    try { return Rows(db, sql, null).ToArray(); } finally { sqlite3_close(db); }
  }
  // read-only (TEMP objects allowed): optional prep script, then one SELECT; rows sorted ordinally, written under a
  // "#<header>" first line. Returns the row count; dangling = rows holding a "<dangling>" remap.
  public static long Dump(string file, string prep, string sql, string header, string root, string maskRegex, string outFile, out long dangling) {
    IntPtr db = Open(file, 1);
    List<string> rows;
    try {
      if (!string.IsNullOrEmpty(prep)) {
        int rc = sqlite3_exec(db, Z(prep), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
        if (rc != 0) throw new Exception("sqlite prep rc=" + rc + " " + Err(db) + " : " + prep);
      }
      rows = Rows(db, sql, root);
    } finally { sqlite3_close(db); }
    if (!string.IsNullOrEmpty(maskRegex)) { var rx = new Regex(maskRegex); for (int i = 0; i < rows.Count; i++) rows[i] = rx.Replace(rows[i], "<unix>"); }
    rows.Sort(StringComparer.Ordinal);
    dangling = 0;
    using (var w = new StreamWriter(outFile, false, new UTF8Encoding(false))) {
      w.NewLine = "\n"; w.WriteLine("#" + header);
      foreach (var r in rows) { if (r.Contains("<dangling>")) dangling++; w.WriteLine(r); }
    }
    return rows.Count;
  }
  // multiset diff of two Dump files; returns { onlyA, onlyB, headerDiffers(0/1) }; writes at most maxLines per side
  public static long[] Diff(string a, string b, string diffFile, int maxLines) {
    long onlyA = 0, onlyB = 0, hdr = 0; int wa = 0, wb = 0;
    using (var ra = new StreamReader(a, Encoding.UTF8)) using (var rb = new StreamReader(b, Encoding.UTF8))
    using (var w = new StreamWriter(diffFile, false, new UTF8Encoding(false))) {
      w.NewLine = "\n";
      string ha = ra.ReadLine(), hb = rb.ReadLine();
      if (ha != hb) { hdr = 1; w.WriteLine("header A: " + ha); w.WriteLine("header B: " + hb); }
      string la = ra.ReadLine(), lb = rb.ReadLine();
      while (la != null || lb != null) {
        int c = la == null ? 1 : lb == null ? -1 : string.CompareOrdinal(la, lb);
        if (c == 0) { la = ra.ReadLine(); lb = rb.ReadLine(); }
        else if (c < 0) { onlyA++; if (wa < maxLines) { w.WriteLine("- " + la); wa++; } la = ra.ReadLine(); }
        else { onlyB++; if (wb < maxLines) { w.WriteLine("+ " + lb); wb++; } lb = rb.ReadLine(); }
      }
    }
    return new long[] { onlyA, onlyB, hdr };
  }
}
'@
}

# ---------------------------------------------------------------- schema knowledge -----------------------------------
# content key of one row of an entity table, as an SQL expression over alias x
$script:EntityKey = @{
  'files'        = "x.path"
  'symbols'      = "coalesce((SELECT f.path FROM files f WHERE f.id = x.file_id), '?') || ':' || coalesce(x.start_line, '') || ':' || coalesce(x.start_col, '') || ':' || coalesce(x.kind, '') || ':' || coalesce(x.qualified_name, x.name, '') || coalesce(':v' || x.inc_variant, '')"
  'refs'         = "coalesce((SELECT f.path FROM files f WHERE f.id = x.file_id), '?') || ':' || coalesce(x.start_line, '') || ':' || coalesce(x.start_col, '') || '-' || coalesce(x.end_line, '') || ':' || coalesce(x.end_col, '') || ':' || coalesce(x.kind, '') || ':' || coalesce(x.name_text, '') || coalesce(':v' || x.inc_variant, '')"
  'fb_relations' = "x.name"
}
# id columns the schema does not declare as foreign keys
$script:ImplicitFk = @{
  'data_flows.owner_id'               = 'symbols'
  'type_ancestors.ancestor_symbol_id' = 'symbols'
  'type_ancestors.ancestor_file_id'   = 'files'
  'type_helpers.target_file_id'       = 'files'
  'indirect_edges.bind_file_id'       = 'files'
}
# id-like columns that are NOT ids of this DB (kept raw on purpose)
$script:RawIdOk = @('orm_links.delphi_symbol_id', 'orm_links.sql_symbol_id', 'fb_datasets.ds_id')
$script:MaskColumn = '(_at|_at_unix|_at_fingerprint)$'
# 1.67 L2 T-06: purity_inputs (sha1 of the proc-type names) and concept_derived_stamp_unix (a hash, not a time) are derived stamps like the fingerprints
$script:VersionKeys = @('indexer_fingerprint', 'resolver_fingerprint', 'grammar_dlls', 'purity_inputs', 'concept_derived_stamp_unix')

function Get-TableSql([string]$Db, [string]$Table, [ref]$Masked, [ref]$Warn) {
  $cols = [DlGoldenStore1]::Query($Db, "SELECT name, pk, type FROM pragma_table_info('$Table') ORDER BY cid")
  $fks = @{}
  foreach ($r in [DlGoldenStore1]::Query($Db, "SELECT ""from"", ""table"" FROM pragma_foreign_key_list('$Table')")) {
    $p = $r.Split("`t"); $fks[$p[0]] = $p[1]
  }
  $sel = New-Object 'System.Collections.Generic.List[string]'; $hdr = New-Object 'System.Collections.Generic.List[string]'
  $pkCount = @($cols | Where-Object { $_.Split("`t")[1] -ne '0' }).Count
  foreach ($c in $cols) {
    $p = $c.Split("`t"); $name = $p[0]; $isPk = $p[1] -ne '0'
    $q = '"' + $name + '"'
    if ($isPk -and $pkCount -eq 1 -and $name -eq 'id' -and -not $fks.ContainsKey($name)) { continue }   # own surrogate id
    if ($name -match $script:MaskColumn) { $Masked.Value += "$Table.$name"; continue }
    $target = if ($fks.ContainsKey($name)) { $fks[$name] } elseif ($script:ImplicitFk.ContainsKey("$Table.$name")) { $script:ImplicitFk["$Table.$name"] } else { $null }
    if ($target -and $script:EntityKey.ContainsKey($target)) {
      $key = $script:EntityKey[$target]
      $sel.Add("CASE WHEN t.$q IS NULL THEN NULL ELSE coalesce((SELECT $key FROM ""$target"" x WHERE x.id = t.$q), CASE WHEN t.$q <= 0 THEN t.$q ELSE '<dangling>' END) END")
      $hdr.Add("$name->$target")
      continue
    }
    if ($target) { $Warn.Value += "$Table.$name -> $target (no content key: kept raw)" }
    elseif ($name -match '_id$' -and -not $isPk -and $script:RawIdOk -notcontains "$Table.$name") { $Warn.Value += "$Table.$name (id-like, no foreign key: kept raw)" }
    if ($Table -eq 'schema_meta' -and $name -eq 'value') {
      $vk = if ($KeepVersionStamps) { "''" } else { "'" + ($script:VersionKeys -join "','") + "'" }
      $sel.Add("CASE WHEN t.key IN ($vk) THEN '<version>' ELSE t.value END"); $hdr.Add('value'); continue
    }
    $sel.Add("t.$q"); $hdr.Add($name)
  }
  if ($sel.Count -eq 0) { $sel.Add("'<no column>'") }
  return @{ Sql = "SELECT " + ($sel -join ', ') + " FROM ""$Table"" t"; Header = ($hdr -join "`t") }
}

function Get-DumpPlan([string]$Db) {
  # one entry per compared item: Name, Prep, Sql, Header
  $plan = New-Object 'System.Collections.Generic.List[object]'
  $masked = @(); $warn = @()
  $objs = [DlGoldenStore1]::Query($Db, "SELECT name, coalesce(sql, '') FROM sqlite_master WHERE type = 'table' ORDER BY name")
  $fts = @{}
  foreach ($o in $objs) { $p = $o.Split("`t", 2); if ($p[1] -match '(?i)USING\s+fts5\s*\(') { $fts[$p[0]] = $true } }
  foreach ($o in $objs) {
    $t = $o.Split("`t", 2)[0]
    if ($fts.ContainsKey($t)) {
      $plan.Add(@{ Name = "$t~vocab"; Prep = "CREATE VIRTUAL TABLE temp.golden_vocab USING fts5vocab(main, '$t', 'col');"; Sql = 'SELECT term, col, doc, cnt FROM temp.golden_vocab'; Header = "term`tcol`tdoc`tcnt" })
      continue
    }
    $isShadow = $false
    foreach ($f in $fts.Keys) { if ($t -match ('^' + [regex]::Escape($f) + '_(data|idx|docsize|config|content)$')) { $isShadow = $true } }
    if ($isShadow) { continue }
    $ts = Get-TableSql $Db $t ([ref]$masked) ([ref]$warn)
    $plan.Add(@{ Name = $t; Prep = ''; Sql = $ts.Sql; Header = $ts.Header })
  }
  $plan.Add(@{ Name = '~schema'; Prep = ''; Sql = "SELECT type, name, tbl_name, coalesce(sql, '') FROM sqlite_master WHERE name NOT LIKE 'sqlite_autoindex%'"; Header = "type`tname`ttbl_name`tsql" })
  return @{ Plan = $plan; Masked = $masked; Warn = $warn }
}

function Compare-Dbs([string]$DbA, [string]$DbB, [string]$OutDir, [string]$IndexRoot, [string]$Label) {
  foreach ($d in "$OutDir\A", "$OutDir\B", "$OutDir\diff") { [IO.Directory]::CreateDirectory($d) | Out-Null }
  $pa = Get-DumpPlan $DbA; $pb = Get-DumpPlan $DbB
  $names = New-Object 'System.Collections.Generic.SortedSet[string]' ([StringComparer]::Ordinal)
  $byA = @{}; $byB = @{}
  foreach ($e in $pa.Plan) { $byA[$e.Name] = $e; [void]$names.Add($e.Name) }
  foreach ($e in $pb.Plan) { $byB[$e.Name] = $e; [void]$names.Add($e.Name) }
  if ($pa.Masked.Count) { Write-Host ("masked columns: " + (($pa.Masked | Sort-Object -Unique) -join ', ')) }
  foreach ($w in ($pa.Warn + $pb.Warn | Sort-Object -Unique)) { Write-Host "WARN unmapped: $w" }
  $differ = New-Object 'System.Collections.Generic.List[string]'
  $countLines = New-Object 'System.Collections.Generic.List[string]'
  $countLines.Add(("{0,-28} {1,10} {2,10} {3,8} {4,8}" -f 'table', 'rows A', 'rows B', 'only A', 'only B'))
  $totA = 0L; $totB = 0L; $dangA = 0L; $dangB = 0L
  foreach ($n in $names) {
    $safe = $n -replace '[^A-Za-z0-9_~.-]', '_'
    $fa = "$OutDir\A\$safe.txt"; $fb = "$OutDir\B\$safe.txt"
    $ea = $byA[$n]; $eb = $byB[$n]
    $ra = -1L; $rb = -1L; $x = 0L
    $mask = if ($n -eq 'schema_meta') { '\b1[6-9]\d{8}\b' } else { '' }   # unix times inside meta values
    if ($ea) { $ra = [DlGoldenStore1]::Dump($DbA, $ea.Prep, $ea.Sql, $ea.Header, $IndexRoot, $mask, $fa, [ref]$x); $dangA += $x } else { [IO.File]::WriteAllText($fa, "#<table missing>`n") }
    # B is dumped with B's own plan (its own columns); a column-set change shows as a header difference
    if ($eb) { $rb = [DlGoldenStore1]::Dump($DbB, $eb.Prep, $eb.Sql, $eb.Header, $IndexRoot, $mask, $fb, [ref]$x); $dangB += $x } else { [IO.File]::WriteAllText($fb, "#<table missing>`n") }
    $d = [DlGoldenStore1]::Diff($fa, $fb, "$OutDir\diff\$safe.diff", $MaxDiffLines)
    $bad = ($d[0] + $d[1] + $d[2]) -gt 0
    if ($bad) { $differ.Add($n) } else { [IO.File]::Delete("$OutDir\diff\$safe.diff") }
    $totA += [Math]::Max($ra, 0); $totB += [Math]::Max($rb, 0)
    $line = ("{0,-28} {1,10} {2,10} {3,8} {4,8}{5}" -f $n, $ra, $rb, $d[0], $d[1], $(if ($d[2]) { '  HEADER DIFFERS' } else { '' }))
    $countLines.Add($line)
    if ($bad -or (-not $Quiet -and ($ra -gt 0 -or $rb -gt 0))) { Write-Host $line }
  }
  $countLines.Add(("{0,-28} {1,10} {2,10}" -f 'TOTAL', $totA, $totB))
  [IO.File]::WriteAllLines("$OutDir\counts.txt", [string[]]$countLines)
  Write-Host ("{0,-28} {1,10} {2,10}   (dangling-id rows: A {3}, B {4})" -f 'TOTAL', $totA, $totB, $dangA, $dangB)
  if ($differ.Count -eq 0) {
    Write-Host "RESULT ${Label}: IDENTICAL ($($names.Count) tables, $totA rows)"
    if (-not $KeepDumps) { [IO.Directory]::Delete("$OutDir\A", $true); [IO.Directory]::Delete("$OutDir\B", $true) }
  } else {
    Write-Host "RESULT ${Label}: DIFFERENT ($($differ.Count) table(s): $($differ -join ', ')) -- diffs in $OutDir\diff"
  }
  return $differ.Count
}

function Get-KeyCollisions([string]$Db) {
  $out = @()
  foreach ($t in 'symbols', 'refs') {
    $n = [DlGoldenStore1]::Scalar($Db, "SELECT count(*) - count(DISTINCT k) FROM (SELECT $($script:EntityKey[$t]) AS k FROM $t x)")
    $out += "$t $n"
  }
  return ($out -join ', ')
}

# ---------------------------------------------------------------- engine runs ----------------------------------------
function Copy-Db([string]$From, [string]$To) {
  Copy-Item -LiteralPath $From -Destination $To -Force
  foreach ($s in '-wal', '-shm') { if (Test-Path -LiteralPath "$From$s") { Copy-Item -LiteralPath "$From$s" -Destination "$To$s" -Force } }
}

function Invoke-Index([string]$Exe, [string]$Db, [string]$Tag) {
  $log = Join-Path $script:LogDir "$Tag.log"
  $extra = @(); if ($Deep) { $extra += '--deep' }
  Push-Location -LiteralPath $WorkDir
  $sw = [Diagnostics.Stopwatch]::StartNew()
  try {
    & { $ErrorActionPreference = 'Continue'; & $Exe index $script:CorpusDir --db $Db @extra *> $log }
    $code = $LASTEXITCODE
  } finally { Pop-Location }
  $sec = [Math]::Round($sw.Elapsed.TotalSeconds, 1)
  $done = (Select-String -LiteralPath $log -Pattern '^Done\.' | Select-Object -Last 1).Line
  Write-Host ("index {0,-12} exit {1}  {2,7} s  {3}" -f $Tag, $code, $sec, $done)
  $script:Timing += ("{0}={1}s" -f $Tag, $sec)
  if ($code -ne 0) { throw "index $Tag failed: exit $code (log $log)" }
}

# Test hook (negative control for the id remap): shift every surrogate id of files / symbols / refs in one DB, and every
# declared or implicit reference to it, by a large offset. Content is unchanged, so the comparison MUST stay identical.
function Invoke-Renumber([string]$Db) {
  $off = @{ 'files' = 100000000; 'symbols' = 200000000; 'refs' = 300000000 }
  $sql = New-Object 'System.Text.StringBuilder'
  [void]$sql.Append('BEGIN;')
  foreach ($t in [DlGoldenStore1]::Query($Db, "SELECT name FROM sqlite_master WHERE type = 'table' AND upper(coalesce(sql, '')) NOT LIKE 'CREATE VIRTUAL%'")) {
    $refs = @{}
    foreach ($r in [DlGoldenStore1]::Query($Db, "SELECT ""from"", ""table"" FROM pragma_foreign_key_list('$t')")) { $p = $r.Split("`t"); $refs[$p[0]] = $p[1] }
    foreach ($k in $script:ImplicitFk.Keys) { $p = $k.Split('.'); if ($p[0] -eq $t) { $refs[$p[1]] = $script:ImplicitFk[$k] } }
    foreach ($c in $refs.Keys) { if ($off.ContainsKey($refs[$c])) { [void]$sql.Append("UPDATE ""$t"" SET ""$c"" = ""$c"" + $($off[$refs[$c]]) WHERE ""$c"" > 0;") } }
  }
  foreach ($e in $off.Keys) { [void]$sql.Append("UPDATE ""$e"" SET id = id + $($off[$e]);") }
  [void]$sql.Append('COMMIT;')
  return [DlGoldenStore1]::Exec($Db, $sql.ToString())
}

function Invoke-Perturb([string]$Db, [string]$Tag) {
  if ($RenumberB) { $n = Invoke-Renumber $Db; Write-Host "renumber ${Tag}: $n row(s) changed (files / symbols / refs ids shifted)"; if ($n -lt 1) { throw 'renumber changed no row' } }
  if (-not $PerturbB) { return }
  $n = [DlGoldenStore1]::Exec($Db, $PerturbB)
  Write-Host "perturb ${Tag}: $n row(s) changed by: $PerturbB"
  if ($n -lt 1) { throw "perturbation changed no row: the positive control is void" }
}

function Restore-Corpus {
  if (Test-Path -LiteralPath $script:CorpusDir) { [IO.Directory]::Delete($script:CorpusDir, $true) }
  Copy-Item -LiteralPath $script:CorpusSrc -Destination $script:CorpusDir -Recurse
}

# The fixed in-place edit set. Files are picked by their position in the ordinal-sorted list, so the same corpus
# always gets the same edits. Text is read/written as Latin-1 (byte-preserving), CRLF kept.
function Invoke-GoldenEdits([string]$Dir) {
  $lat = [Text.Encoding]::Latin1
  $rel = @(Get-ChildItem -LiteralPath $Dir -Recurse -File | ForEach-Object { $_.FullName.Substring($Dir.Length + 1) })
  [Array]::Sort($rel, [StringComparer]::Ordinal)
  $pas = @($rel | Where-Object { $_ -match '(?i)\.pas$' })
  $dfm = @($rel | Where-Object { $_ -match '(?i)\.dfm$' })
  $stride = [Math]::Max(25, [int][Math]::Floor($pas.Count / 30))
  $kinds = @{ 1 = 'touch'; 3 = 'append'; 5 = 'shift'; 7 = 'addproc'; 9 = 'delete' }
  $plan = New-Object 'System.Collections.Generic.List[object]'
  $big = ($pas | Sort-Object { (Get-Item -LiteralPath (Join-Path $Dir $_)).Length } -Descending | Select-Object -First 1)
  for ($i = 0; $i -lt $pas.Count; $i++) {
    if ($pas[$i] -eq $big) { continue }
    $k = $i % $stride
    if ($kinds.ContainsKey($k)) { $plan.Add(@($kinds[$k], $pas[$i], $i)) }
  }
  $plan.Add(@('shift', $big, -1))
  $dstride = [Math]::Max(3, [int][Math]::Floor($dfm.Count / 10))
  for ($i = 0; $i -lt $dfm.Count; $i++) { if (($i % $dstride) -eq 1) { $plan.Add(@('dfm', $dfm[$i], $i)) } }
  $log = New-Object 'System.Collections.Generic.List[string]'
  $count = @{}
  foreach ($p in $plan) {
    $kind = $p[0]; $f = Join-Path $Dir $p[1]
    if (-not (Test-Path -LiteralPath $f)) { continue }
    $text = $lat.GetString([IO.File]::ReadAllBytes($f))
    $done = $kind
    switch ($kind) {
      'touch' { $it = Get-Item -LiteralPath $f; $it.LastWriteTimeUtc = $it.LastWriteTimeUtc.AddHours(1) }
      'append' { [IO.File]::WriteAllBytes($f, $lat.GetBytes($text + "`r`n// golden-edit append`r`n")) }
      'shift' { [IO.File]::WriteAllBytes($f, $lat.GetBytes("// golden-edit shift`r`n" + $text)) }
      'addproc' {
        $lines = [Collections.Generic.List[string]]($text -split "`r`n")
        $impl = -1; $at = -1
        for ($j = 0; $j -lt $lines.Count; $j++) {
          if ($impl -lt 0 -and $lines[$j] -match '(?i)^\s*implementation\b') { $impl = $j; continue }
          if ($impl -ge 0 -and $lines[$j] -match '(?i)^(procedure|function)\s') { $at = $j; break }
        }
        if ($at -lt 0) {
          [IO.File]::WriteAllBytes($f, $lat.GetBytes($text + "`r`n// golden-edit append`r`n")); $done = 'addproc-as-append'
        } else {
          $n = $p[2]
          $lines.InsertRange($at, [string[]]@("procedure GoldenEditAdded$n;", 'begin', "  GoldenEditAdded$n;", 'end;', ''))
          [IO.File]::WriteAllBytes($f, $lat.GetBytes(($lines -join "`r`n")))
        }
      }
      'delete' {
        [IO.File]::Delete($f)
        $form = [IO.Path]::ChangeExtension($f, '.dfm')
        if (Test-Path -LiteralPath $form) { [IO.File]::Delete($form); $done = 'delete+dfm' }
      }
      'dfm' {
        $rx = [regex]"(?m)^(\s*Caption = ')"
        if ($rx.IsMatch($text)) { $text = $rx.Replace($text, '${1}G', 1) }
        else {
          $rx2 = [regex]'(?m)^(\s*Left = )(\d+)'
          if ($rx2.IsMatch($text)) { $text = $rx2.Replace($text, { param($m) $m.Groups[1].Value + ([int]$m.Groups[2].Value + 1) }, 1); $done = 'dfm-left' }
          else { $done = 'dfm-skipped' }
        }
        [IO.File]::WriteAllBytes($f, $lat.GetBytes($text))
      }
    }
    $count[$done] = 1 + [int]$count[$done]
    $log.Add("$done`t$($p[1])")
  }
  $newDir = Join-Path $Dir 'golden_added'
  [IO.Directory]::CreateDirectory($newDir) | Out-Null
  $unit = "unit GoldenAdded;`r`n`r`ninterface`r`n`r`ntype`r`n  TGoldenAdded = class`r`n  public`r`n    procedure Run;`r`n    function Twice(const pValue: Integer): Integer;`r`n  end;`r`n`r`nimplementation`r`n`r`nprocedure TGoldenAdded.Run;`r`nbegin`r`n  Twice(21);`r`nend;`r`n`r`nfunction TGoldenAdded.Twice(const pValue: Integer): Integer;`r`nbegin`r`n  Result := pValue * 2;`r`nend;`r`n`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $newDir 'GoldenAdded.pas'), $unit, [Text.Encoding]::ASCII)
  $count['add'] = 1; $log.Add("add`tgolden_added\GoldenAdded.pas")
  [IO.File]::WriteAllLines((Join-Path $WorkDir 'edits.txt'), [string[]]$log)
  Write-Host ("edits: " + (($count.Keys | Sort-Object | ForEach-Object { "$_ $($count[$_])" }) -join ', ') + "  (list: $WorkDir\edits.txt)")
}

function Get-Stamp([string]$Db) {
  return [DlGoldenStore1]::Scalar($Db, "SELECT value FROM schema_meta WHERE key = 'indexer_fingerprint'") + ' / ' +
         [DlGoldenStore1]::Scalar($Db, "SELECT value FROM schema_meta WHERE key = 'resolver_fingerprint'")
}

# ---------------------------------------------------------------- main -----------------------------------------------
try {
  $here = $PSScriptRoot
  if (-not $WorkDir) { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) "dl-golden-store-$PID" }
  [IO.Directory]::CreateDirectory($WorkDir) | Out-Null
  $WorkDir = (Resolve-Path -LiteralPath $WorkDir).Path
  if (-not $SqliteDll) {
    $cands = @()
    if ($ExeA) { $cands += Join-Path (Split-Path -Parent $ExeA) 'sqlite3.dll' }
    $cands += "$here\..\..\src\cli\Win64\Debug\sqlite3.dll", 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\sqlite3.dll'
    $SqliteDll = $cands | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  }
  if (-not $SqliteDll) { Write-Host 'ERROR: no sqlite3.dll found (pass -SqliteDll)'; exit 2 }
  [DlGoldenStore1]::DllPath = (Resolve-Path -LiteralPath $SqliteDll).Path

  if ($CompareDbA -or $CompareDbB) {
    if (-not ((Test-Path -LiteralPath $CompareDbA) -and (Test-Path -LiteralPath $CompareDbB))) { Write-Host 'ERROR: -CompareDbA and -CompareDbB must both exist'; exit 2 }
    $dbB = (Resolve-Path -LiteralPath $CompareDbB).Path
    if ($PerturbB -or $RenumberB) {
      # never touch the caller's DB: perturb a copy
      [IO.Directory]::CreateDirectory((Join-Path $WorkDir 'compare')) | Out-Null
      $copy = Join-Path $WorkDir 'compare\b-perturbed.sqlite'; Copy-Db $dbB $copy; $dbB = $copy
      Invoke-Perturb $dbB 'compare-B'
    }
    $n = Compare-Dbs (Resolve-Path -LiteralPath $CompareDbA).Path $dbB (Join-Path $WorkDir 'compare') $Root 'compare'
    exit $(if ($n) { 1 } else { 0 })
  }

  if (-not $ExeA) { $ExeA = "$here\..\..\src\cli\Win64\Debug\drag-lint.exe" }
  if (-not $ExeB) { $ExeB = $ExeA }
  foreach ($e in $ExeA, $ExeB) { if (-not (Test-Path -LiteralPath $e)) { Write-Host "ERROR: engine not found: $e"; exit 2 } }
  $ExeA = (Resolve-Path -LiteralPath $ExeA).Path; $ExeB = (Resolve-Path -LiteralPath $ExeB).Path
  foreach ($e in $ExeA, $ExeB) {
    $j = Join-Path (Split-Path -Parent $e) 'drag-lint.json'
    if (Test-Path -LiteralPath $j) { Write-Host "note: $j exists (it configures that engine's walk; A and B should match)" }
  }
  $script:LogDir = Join-Path $WorkDir 'logs'; [IO.Directory]::CreateDirectory($script:LogDir) | Out-Null
  $script:Timing = @()

  if ($Corpus) {
    $script:CorpusSrc = (Resolve-Path -LiteralPath $Corpus).Path
  } else {
    $script:CorpusSrc = Join-Path $WorkDir "corpus-src-$Size"
    if (-not (Test-Path -LiteralPath (Join-Path $script:CorpusSrc 'corpus.manifest.txt'))) {
      if (Test-Path -LiteralPath $script:CorpusSrc) { [IO.Directory]::Delete($script:CorpusSrc, $true) }
      & pwsh -NoProfile -File "$here\golden_store_corpus.ps1" -Dest $script:CorpusSrc -Size $Size
      if ($LASTEXITCODE -ne 0) { Write-Host 'ERROR: corpus build failed'; exit 2 }
    }
  }
  $script:CorpusDir = Join-Path $WorkDir 'corpus'
  $load = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
  Write-Host "golden store diff: mode $Mode, corpus $($script:CorpusSrc), deep $([bool]$Deep), CPU load at start $load %"
  Write-Host "  A: $ExeA"
  Write-Host "  B: $ExeB$(if ($ExeA -eq $ExeB) { '   (same engine: self-check)' })"

  $bad = 0
  if ($Mode -in 'fresh', 'both') {
    Restore-Corpus
    $dir = Join-Path $WorkDir 'fresh'; if (Test-Path -LiteralPath $dir) { [IO.Directory]::Delete($dir, $true) }
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    Invoke-Index $ExeA "$dir\a.sqlite" 'fresh-A'
    Invoke-Index $ExeB "$dir\b.sqlite" 'fresh-B'
    Invoke-Perturb "$dir\b.sqlite" 'fresh-B'
    Write-Host "stamps: A $(Get-Stamp "$dir\a.sqlite") | B $(Get-Stamp "$dir\b.sqlite")"
    Write-Host "content-key collisions (A): $(Get-KeyCollisions "$dir\a.sqlite")"
    $bad += Compare-Dbs "$dir\a.sqlite" "$dir\b.sqlite" $dir $script:CorpusDir 'fresh'
  }
  if ($Mode -in 'inplace', 'both') {
    Restore-Corpus
    $dir = Join-Path $WorkDir 'inplace'; if (Test-Path -LiteralPath $dir) { [IO.Directory]::Delete($dir, $true) }
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    Invoke-Index $ExeA "$dir\base.sqlite" 'inplace-base'
    Invoke-GoldenEdits $script:CorpusDir
    Copy-Db "$dir\base.sqlite" "$dir\a.sqlite"; Copy-Db "$dir\base.sqlite" "$dir\b.sqlite"
    Invoke-Index $ExeA "$dir\a.sqlite" 'inplace-A'
    Invoke-Index $ExeB "$dir\b.sqlite" 'inplace-B'
    Invoke-Perturb "$dir\b.sqlite" 'inplace-B'
    $sa = Get-Stamp "$dir\a.sqlite"; $sb = Get-Stamp "$dir\b.sqlite"
    Write-Host "stamps: A $sa | B $sb"
    if ($sa -ne $sb) { Write-Host 'note: A and B stamp differently: B''s in-place run may have re-parsed everything (incremental vs re-parse)' }
    $bad += Compare-Dbs "$dir\a.sqlite" "$dir\b.sqlite" $dir $script:CorpusDir 'inplace'
  }
  Write-Host ("timing: " + ($script:Timing -join ', '))
  if ($bad) { Write-Host "GOLDEN STORE DIFF: DIFFERENT ($bad table(s) over all modes)"; exit 1 }
  Write-Host 'GOLDEN STORE DIFF: IDENTICAL'
  exit 0
} catch {
  Write-Host "ERROR: $_"
  exit 2
}
