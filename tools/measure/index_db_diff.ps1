<#
  index_db_diff.ps1 -- compare two drag-lint index databases of the SAME source tree, table by table.
  Replaces index_db_diff.py (no python): the engine's own sqlite3.dll through a small embedded C#
  reader, so a multi-million-row index streams through one prepared statement per table.

  Used to prove an indexer performance change is output-neutral. Rows are compared by NATURAL KEY,
  not by id: every id column is translated in SQL into what it names (a file -> its path; a symbol ->
  file, kind, qualified name, position; a ref -> file, kind, name, span; a literal -> file, position,
  kind, source), so an edit to ONE source file between the two runs -- which shifts every id allocated
  after it -- shows up as that file's rows and nothing else.

  Memory stays flat on a multi-million-row index: each row is hashed and summed into one
  order-independent digest per (table, owning file), and only the groups whose digests differ are
  re-read to print sample rows.

  FTS5 shadow tables are skipped -- their segment layout depends on flush order, not content -- and
  each FTS5 index is compared through its fts5vocab 'instance' view instead: (term, column, offset)
  per literal. Wall-clock values (*_at columns, schema_meta *_unix keys, project_copies.copied_at_unix),
  sqlite_stat1 and the closure_cache table with its schema_meta key and the symbol_names_upto id high-water mark (an incremental run keeps the ids of deleted symbols, a fresh walk does not) are excluded.

  Files whose sha256 differs between the two databases are reported as SOURCE CHANGED and their own
  groups are excluded; rows in OTHER files that differ because they point into a changed file are
  still reported, marked as such.

  usage: pwsh -NoProfile -File index_db_diff.ps1 <a.sqlite> <b.sqlite> [-Show N] [-SqliteDll <sqlite3.dll>]
  Both databases are opened READ ONLY. -SqliteDll defaults to the DRAGLINT_SQLITE3 environment variable,
  else third_party\dll-win64\sqlite3.dll of this checkout.
  exit 0 = identical (outside changed sources), 1 = differences found, 2 = a table has no comparison
  (or a usage error).

  Columns (2.5 INDEXDIFFKIND25): every column of a $Tables table is compared (the select, $OptionalCols for columns an older DB may lack,
  or $ExemptCols with a reason: wall clocks, per-file ordinals). A column none of those names stops the tool with exit 2, so a new
  column cannot be silently ignored (call_edges.edge_kind was: 458 call -> address changes read IDENTICAL). A table that DIFFERs also prints
  one 'column N [name]: differs in K file(s)' line per changed column.

  Coverage: tests\autotest\run_index_db_diff_coverage_guard.ps1 requires every table the schema
  creates to appear as a quoted word below (a $Tables key, $Generic / $FileGeneric member, or $Skip
  member with its reason).
#>
param(
  [Parameter(Position = 0)][string]$DbA,
  [Parameter(Position = 1)][string]$DbB,
  [int]$Show = 3,
  [string]$SqliteDll = ''
)
$ErrorActionPreference = 'Stop'
if (-not $DbA -or -not $DbB) { [Console]::Error.WriteLine('usage: index_db_diff.ps1 <a.sqlite> <b.sqlite> [-Show N] [-SqliteDll <sqlite3.dll>]'); exit 2 }
if (-not $SqliteDll) { $SqliteDll = $env:DRAGLINT_SQLITE3 }
if (-not $SqliteDll) { $SqliteDll = Join-Path $PSScriptRoot '..\..\third_party\dll-win64\sqlite3.dll' }
$SqliteDll = (Resolve-Path -LiteralPath $SqliteDll).Path

if (-not ('DlDbDiff' -as [type])) {
  Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Security.Cryptography; using System.Text;
public static class DlDbDiff {
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string p);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_open_v2(byte[] f, out IntPtr db, int flags, IntPtr vfs);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_exec(IntPtr db, byte[] sql, IntPtr cb, IntPtr arg, IntPtr err);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_close(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_errmsg(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_prepare_v2(IntPtr db, byte[] sql, int n, out IntPtr st, IntPtr tail);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_bind_text(IntPtr st, int i, byte[] v, int n, IntPtr dtor);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_step(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_finalize(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_count(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_column_name(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_type(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern long sqlite3_column_int64(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern double sqlite3_column_double(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_column_text(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_column_blob(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_bytes(IntPtr st, int i);
  static byte[] Z(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
  static string Err(IntPtr db) { return Marshal.PtrToStringAnsi(sqlite3_errmsg(db)); }
  public static void Load(string dll) { if (LoadLibraryW(dll) == IntPtr.Zero) throw new Exception("cannot load " + dll); }
  // SQLITE_OPEN_READONLY (1): the databases under comparison are never written.
  public static long OpenRo(string file) {
    IntPtr db; int rc = sqlite3_open_v2(Z(file), out db, 1, IntPtr.Zero);
    if (rc != 0) throw new Exception("sqlite open failed (" + rc + "): " + file);
    return db.ToInt64();
  }
  public static void Close(long h) { sqlite3_close(new IntPtr(h)); }
  public static void Exec(long h, string sql) {
    IntPtr db = new IntPtr(h);
    if (sqlite3_exec(db, Z(sql), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero) != 0) throw new Exception("sqlite exec failed: " + Err(db) + " :: " + sql);
  }
  // Canonical form of one column: type tag + value, so NULL / '' / 0 / 0.0 never collide.
  static string Col(IntPtr st, int i) {
    switch (sqlite3_column_type(st, i)) {
      case 1: return "i" + sqlite3_column_int64(st, i).ToString(System.Globalization.CultureInfo.InvariantCulture);
      case 2: return "r" + sqlite3_column_double(st, i).ToString("R", System.Globalization.CultureInfo.InvariantCulture);
      case 5: return "n";
      case 4: { int n = sqlite3_column_bytes(st, i); byte[] b = new byte[n]; if (n > 0) Marshal.Copy(sqlite3_column_blob(st, i), b, 0, n); return "b" + BitConverter.ToString(b); }
      default: { int n = sqlite3_column_bytes(st, i); byte[] b = new byte[n]; if (n > 0) Marshal.Copy(sqlite3_column_text(st, i), b, 0, n); return "t" + Encoding.UTF8.GetString(b); }
    }
  }
  static string Show(string c) {
    if (c == "n") return "None";
    if (c[0] == 't') return "'" + c.Substring(1).Replace("\\", "\\\\").Replace("'", "\\'") + "'";
    if (c[0] == 'b') return "b'" + c.Substring(1) + "'";
    return c.Substring(1);
  }
  static IntPtr Prepare(IntPtr db, string sql, string bind) {
    IntPtr st; if (sqlite3_prepare_v2(db, Z(sql), -1, out st, IntPtr.Zero) != 0) throw new Exception("sqlite prepare failed: " + Err(db) + " :: " + sql);
    if (bind != null) { byte[] v = Encoding.UTF8.GetBytes(bind); sqlite3_bind_text(st, 1, v, v.Length, new IntPtr(-1)); }
    return st;
  }
  // Small result sets (PRAGMA table_info, sqlite_master, files): every row as type-tagged strings.
  public static List<string[]> Rows(long h, string sql) {
    IntPtr db = new IntPtr(h); IntPtr st = Prepare(db, sql, null);
    try {
      var res = new List<string[]>(); int n = sqlite3_column_count(st); int rc;
      while ((rc = sqlite3_step(st)) == 100) { var r = new string[n]; for (int i = 0; i < n; i++) r[i] = Col(st, i); res.Add(r); }
      if (rc != 101) throw new Exception("sqlite step failed rc=" + rc + " " + Err(db) + " :: " + sql);
      return res;
    } finally { sqlite3_finalize(st); }
  }
  // One order-independent digest per group (column 0): [row count, sum of 64-bit row hashes mod 2^64].
  public static Dictionary<string, ulong[]> Digests(long h, string sql) {
    IntPtr db = new IntPtr(h); IntPtr st = Prepare(db, sql, null);
    try {
      var res = new Dictionary<string, ulong[]>(StringComparer.Ordinal); int n = sqlite3_column_count(st); int rc;
      var sb = new StringBuilder();
      while ((rc = sqlite3_step(st)) == 100) {
        string g = Col(st, 0); sb.Length = 0;
        for (int i = 1; i < n; i++) { sb.Append(Col(st, i)); sb.Append('\u001f'); }
        ulong hash = BitConverter.ToUInt64(SHA256.HashData(Encoding.UTF8.GetBytes(sb.ToString())), 0);
        ulong[] d; if (!res.TryGetValue(g, out d)) { d = new ulong[2]; res[g] = d; }
        d[0]++; unchecked { d[1] += hash; }
      }
      if (rc != 101) throw new Exception("sqlite step failed rc=" + rc + " " + Err(db) + " :: " + sql);
      return res;
    } finally { sqlite3_finalize(st); }
  }
  // Per-column digests (2.5 INDEXDIFFKIND25): key = group + U+001E + column index (1..n-1); same [count, hash sum] shape as Digests,
  // so a column whose value changed in some rows differs here even when only that one column moved. ColNames gives the select's names.
  public static Dictionary<string, ulong[]> ColDigests(long h, string sql) {
    IntPtr db = new IntPtr(h); IntPtr st = Prepare(db, sql, null);
    try {
      var res = new Dictionary<string, ulong[]>(StringComparer.Ordinal); int n = sqlite3_column_count(st); int rc;
      while ((rc = sqlite3_step(st)) == 100) {
        string g = Col(st, 0);
        for (int i = 1; i < n; i++) {
          ulong hash = BitConverter.ToUInt64(SHA256.HashData(Encoding.UTF8.GetBytes(Col(st, i))), 0);
          string k = g + "\u001e" + i; ulong[] d; if (!res.TryGetValue(k, out d)) { d = new ulong[2]; res[k] = d; }
          d[0]++; unchecked { d[1] += hash; }
        }
      }
      if (rc != 101) throw new Exception("sqlite step failed rc=" + rc + " " + Err(db) + " :: " + sql);
      return res;
    } finally { sqlite3_finalize(st); }
  }
  public static string[] ColNames(long h, string sql) {
    IntPtr db = new IntPtr(h); IntPtr st = Prepare(db, sql, null);
    try { int n = sqlite3_column_count(st); var r = new string[n]; for (int i = 0; i < n; i++) r[i] = Marshal.PtrToStringAnsi(sqlite3_column_name(st, i)); return r; }
    finally { sqlite3_finalize(st); }
  }
  // The distinct rows (columns 1..n) of one group, as "(a, b, ...)" display strings (set semantics).
  // group == null: the query has no group filter (gexpr is null) and is read whole.
  public static HashSet<string> RowSet(long h, string sql, string group) {
    IntPtr db = new IntPtr(h); IntPtr st = Prepare(db, sql, group);
    try {
      var res = new HashSet<string>(StringComparer.Ordinal); int n = sqlite3_column_count(st); int rc;
      while ((rc = sqlite3_step(st)) == 100) {
        var parts = new string[n - 1]; for (int i = 1; i < n; i++) parts[i - 1] = Show(Col(st, i));
        res.Add("(" + string.Join(", ", parts) + (n == 2 ? "," : "") + ")");
      }
      if (rc != 101) throw new Exception("sqlite step failed rc=" + rc + " " + Err(db) + " :: " + sql);
      return res;
    } finally { sqlite3_finalize(st); }
  }
}
'@
}
[DlDbDiff]::Load($SqliteDll)

function SK($a, $f) { # natural key of the symbol aliased $a, whose file is aliased $f
  "lower($f.path), $a.kind, $a.qualified_name, $a.start_line, $a.start_col"
}
function SYM($a, $f, $col) { "LEFT JOIN symbols $a ON $a.id = $col LEFT JOIN files $f ON $f.id = $a.file_id" }
function RK($a, $f) { # natural key of the ref aliased $a, whose file is aliased $f (the file's path comes first)
  "lower($f.path), $a.kind, $a.name_text, $a.start_line, $a.start_col, $a.end_line, $a.end_col"
}
function REF($a, $f, $col) { "JOIN refs $a ON $a.id = $col JOIN files $f ON $f.id = $a.file_id" }
function T([string]$Sel, [string]$From, $GroupExpr) { , @($Sel, $From, $GroupExpr) }
$LP = 'lower(f.path)'

# name -> (select list with the GROUP expression first, FROM/JOIN clause, group expression)
$Tables = [ordered]@{
  'files' = T "lower(f.path), f.path, f.mtime_unix, f.sha256, f.language, f.last_compiled_unix, f.indexed_at_fingerprint" 'files f' $LP
  'symbols' = T ("lower(f.path), s.kind, s.name, s.qualified_name, s.signature, s.modifiers, s.section, s.heritage, " +
      "s.is_virtual, s.start_line, s.start_col, s.end_line, s.end_col, s.impl_start_line, s.impl_end_line, " +
      "s.prop_access, s.directives, s.vis_explicit, s.generic_params, s.is_helper, " + (SK 'p' 'pf')) `
    ("symbols s JOIN files f ON f.id = s.file_id " + (SYM 'p' 'pf' 's.parent_id')) $LP
  'refs' = T ("lower(f.path), r.kind, r.name_text, r.start_line, r.start_col, r.end_line, r.end_col, r.receiver_text, " +
      "r.external_target, " + (SK 't' 'tf') + ", " + (SK 'e' 'ef')) `
    ("refs r JOIN files f ON f.id = r.file_id " + (SYM 't' 'tf' 'r.symbol_id') + " " + (SYM 'e' 'ef' 'r.enclosing_symbol_id')) $LP
  'call_edges' = T ("lower(f.path), r.kind, r.name_text, r.start_line, r.start_col, r.end_line, r.end_col, c.confidence, " +
      (SK 't' 'tf') + ", " + (SK 'v' 'vf')) `
    ("call_edges c JOIN refs r ON r.id = c.ref_id JOIN files f ON f.id = r.file_id " +
      (SYM 't' 'tf' 'c.target_symbol_id') + " " + (SYM 'v' 'vf' 'c.receiver_type_symbol_id')) $LP
  'member_accesses' = T ("lower(f.path), r.kind, r.name_text, r.start_line, r.start_col, r.end_line, r.end_col, m.mode, " +
      "m.accessor_kind, " + (SK 't' 'tf') + ", " + (SK 'a' 'af') + ", " + (SK 'v' 'vf')) `
    ("member_accesses m JOIN refs r ON r.id = m.ref_id JOIN files f ON f.id = r.file_id " +
      (SYM 't' 'tf' 'm.member_symbol_id') + " " + (SYM 'a' 'af' 'm.accessor_symbol_id') + " " + (SYM 'v' 'vf' 'm.receiver_type_symbol_id')) $LP
  'string_literals' = T ("lower(f.path), l.source, l.kind, l.owner_name, l.text, l.start_line, l.start_col, l.end_line, l.end_col, " + (SK 't' 'tf')) `
    ("string_literals l JOIN files f ON f.id = l.file_id " + (SYM 't' 'tf' 'l.symbol_id')) $LP
  # 1.69 INT-ROLL1: the EXT169-ALIAS tables (ordinal is a per-file position, left out; every symbol id is compared by natural key).
  'alias_slots' = T ("lower(f.path), x.set_no, x.slot_kind, x.slot_name, x.slot_index, x.ref_kind, x.type_text, x.line, x.col, " + (SK 't' 'tf') + ", " + (SK 's' 'sf')) `
    ("alias_slots x JOIN files f ON f.id = x.file_id " + (SYM 't' 'tf' 'x.symbol_id') + " " + (SYM 's' 'sf' 'x.slot_sym')) $LP
  'alias_events' = T ("lower(f.path), x.set_no, x.ev_kind, x.via_kind, x.line, x.col, x.callee, x.arg_index, x.cond, " + (SK 't' 'tf')) `
    ("alias_events x JOIN files f ON f.id = x.file_id " + (SYM 't' 'tf' 'x.symbol_id')) $LP
  'alias_summaries' = T ("lower(f.path), x.slot_kind, x.slot_index, x.effect, x.target, x.depth, x.cond, " + (SK 't' 'tf') + ", " + (SK 'v' 'vf')) `
    ("alias_summaries x JOIN files f ON f.id = x.file_id " + (SYM 't' 'tf' 'x.symbol_id') + " " + (SYM 'v' 'vf' 'x.via_symbol_id')) $LP
  'string_fts_docsize' = T 'lower(f.path), l.source, l.kind, l.start_line, l.start_col, d.sz' `
    'string_fts_docsize d JOIN string_literals l ON l.id = d.id JOIN files f ON f.id = l.file_id' $LP
  'string_fts_tri_docsize' = T 'lower(f.path), l.source, l.kind, l.start_line, l.start_col, d.sz' `
    'string_fts_tri_docsize d JOIN string_literals l ON l.id = d.id JOIN files f ON f.id = l.file_id' $LP
  'symbol_docs' = T ("lower(f.path), " + (SK 's' 'f') + ", d.format, d.raw_block, d.summary, d.remarks, d.returns_text, " +
      "d.params_json, d.exceptions_json, d.example_text, d.seealso_json, d.since_text, d.deprecated, d.start_line, d.end_line") `
    'symbol_docs d JOIN symbols s ON s.id = d.symbol_id JOIN files f ON f.id = s.file_id' $LP
  'symbol_facts' = T ("lower(f.path), " + (SK 's' 'f') + ", x.reads_fields, x.writes_fields, x.returns_owner, x.cyclomatic, " +
      "x.body_loc, x.dfm_event, x.sql_reads, x.sql_writes, x.covered_by, x.mutates_params, x.ui_affinity, " +
      "x.touches, x.wiring, x.effect_free, x.effect_summary, x.effect_witness") `
    'symbol_facts x JOIN symbols s ON s.id = x.symbol_id JOIN files f ON f.id = s.file_id' $LP
  'symbol_trigrams' = T ("lower(f.path), " + (SK 's' 'f') + ", g.trigram") `
    'symbol_trigrams g JOIN symbols s ON s.id = g.symbol_id JOIN files f ON f.id = s.file_id' $LP
  # 1.71 NAMESTABLE: one row per distinct symbols.name. Compared per file that declares the name, so a changed source excludes
  # its own names; a name no symbol carries (a trigger that missed a delete) falls in group '*'.
  'symbol_names' = T "coalesce(lower(f.path), '*'), n.name" `
    'symbol_names n LEFT JOIN symbols s ON s.name = n.name LEFT JOIN files f ON f.id = s.file_id' "coalesce(lower(f.path), '*')"
  'type_ancestors' = T ("lower(f.path), " + (SK 's' 'f') + ", a.ordinal, a.ancestor_name, a.ancestor_kind, " + (SK 't' 'tf') +
      ", lower(af.path), a.ancestor_type_args") `
    ("type_ancestors a JOIN symbols s ON s.id = a.symbol_id JOIN files f ON f.id = s.file_id " +
      (SYM 't' 'tf' 'a.ancestor_symbol_id') + " LEFT JOIN files af ON af.id = a.ancestor_file_id") $LP
  'type_helpers' = T ("lower(f.path), " + (SK 's' 'f') + ", h.target_name, " + (SK 't' 'tf') + ", lower(hf.path), h.helper_kind") `
    ("type_helpers h JOIN symbols s ON s.id = h.helper_symbol_id JOIN files f ON f.id = s.file_id " +
      (SYM 't' 'tf' 'h.target_symbol_id') + " LEFT JOIN files hf ON hf.id = h.target_file_id") $LP
  'unit_uses' = T ("lower(f.path), u.unit_name, u.unit_name_norm, u.section, u.in_path, lower(tf.path), u.start_line, " +
      "u.start_col, u.end_line, u.end_col") `
    'unit_uses u JOIN files f ON f.id = u.file_id LEFT JOIN files tf ON tf.id = u.target_file_id' $LP
  'di_bindings' = T 'lower(f.path), b.interface_name, b.impl_name, b.lifetime, b.start_line, b.start_col, b.end_line, b.end_col' `
    'di_bindings b JOIN files f ON f.id = b.file_id' $LP
  'compiler_findings' = T 'lower(coalesce(f.path, c.raw_path)), c.raw_path, c.code, c.severity, c.line_no, c.col_no, c.message' `
    'compiler_findings c LEFT JOIN files f ON f.id = c.file_id' 'lower(coalesce(f.path, c.raw_path))'
  # prop_types_filled is '<version>;<unix time of the fill>': the version is compared, the time is not.
  'schema_meta' = T ("'*', key, CASE WHEN key = 'prop_types_filled' AND instr(value, ';') > 0 THEN substr(value, 1, instr(value, ';')) ELSE value END") `
    "schema_meta WHERE key NOT LIKE '%_unix' AND key <> 'closure_cache_fp' AND key <> 'symbol_names_upto'" $null
  # 1.52.1 INCR18: the tables the resolve pass and the later extractors added since this tool was
  # written. Without them the tool stopped at the first one ('attributes') with exit 1 -- the same
  # code as "differences found".
  'ref_types' = T ((RK 'r' 'f') + ", x.type_qname, x.via, " + (SK 't' 'tf')) `
    ("ref_types x " + (REF 'r' 'f' 'x.ref_id') + " " + (SYM 't' 'tf' 'x.type_symbol_id')) $LP
  'ref_element_types' = T ((RK 'r' 'f') + ", x.type_qname, " + (SK 't' 'tf')) `
    ("ref_element_types x " + (REF 'r' 'f' 'x.ref_id') + " " + (SYM 't' 'tf' 'x.type_symbol_id')) $LP
  # 1.63 FOLD-RES F6: element type of an A[i] subscript (same shape as ref_element_types).
  'ref_subscript_types' = T ((RK 'r' 'f') + ", x.type_qname, " + (SK 't' 'tf')) `
    ("ref_subscript_types x " + (REF 'r' 'f' 'x.ref_id') + " " + (SYM 't' 'tf' 'x.type_symbol_id')) $LP
  'ref_receivers' = T ((RK 'r' 'f') + ", " + (RK 'q' 'qf')) `
    ("ref_receivers x " + (REF 'r' 'f' 'x.ref_id') + " " + (REF 'q' 'qf' 'x.receiver_ref_id')) $LP
  'ref_host_bindings' = T ((RK 'r' 'f') + ", lower(hf.path), " + (SK 't' 'tf')) `
    ("ref_host_bindings x " + (REF 'r' 'f' 'x.ref_id') + " JOIN files hf ON hf.id = x.host_file_id " + (SYM 't' 'tf' 'x.symbol_id')) $LP
  'classref_args' = T ((RK 'r' 'f') + ", x.arg_index, x.confidence, " + (SK 'p' 'pf') + ", " + (SK 'c' 'cf')) `
    ("classref_args x " + (REF 'r' 'f' 'x.ref_id') + " " + (SYM 'p' 'pf' 'x.param_symbol_id') + " " + (SYM 'c' 'cf' 'x.class_symbol_id')) $LP
  'data_flows' = T ("lower(f.path), " + (SK 's' 'sf') + ", " + (SK 'o' 'of') + ", x.dst_kind, x.dst_line, x.dst_col, x.dst_index, " +
      "x.dst_name, x.dst_receiver, x.src_kind, x.src_index, x.src_line, x.src_col, x.src_name, x.via_local, x.cond") `
    ("data_flows x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id') + " " + (SYM 'o' 'of' 'x.owner_id')) $LP
  'dispatch_edges' = T ((SK 'b' 'f') + ", x.kind, x.confidence, " + (SK 'i' 'xf')) `
    ("dispatch_edges x JOIN symbols b ON b.id = x.base_symbol_id JOIN files f ON f.id = b.file_id " + (SYM 'i' 'xf' 'x.impl_symbol_id')) $LP
  'init_deps' = T ((SK 'b' 'f') + ", x.target_unit, x.via_name") `
    'init_deps x JOIN symbols b ON b.id = x.unit_symbol_id JOIN files f ON f.id = b.file_id' $LP
  'inc_variants' = T 'lower(f.path), lower(hf.path), x.variant, x.ctx_sha' `
    'inc_variants x JOIN files f ON f.id = x.file_id JOIN files hf ON hf.id = x.host_file_id' $LP
  'dfm_objects' = T ("lower(f.path), x.ordinal, x.name, x.class_name, x.parent_name, x.obj_kind, x.depth, x.start_line, " +
      "x.start_col, x.end_line, x.end_col, " + (SK 't' 'tf')) `
    ("dfm_objects x JOIN files f ON f.id = x.file_id " + (SYM 't' 'tf' 'x.symbol_id')) $LP
  'attributes' = T ("lower(f.path), x.ordinal, x.attr_name, x.arg_text, x.line, x.col, " + (SK 't' 'tf')) `
    ("attributes x JOIN files f ON f.id = x.file_id " + (SYM 't' 'tf' 'x.symbol_id')) $LP
  'comment_facts' = T ("lower(f.path), x.ordinal, x.start_offset, x.end_offset, x.line, x.col, x.end_line, x.kind, x.text, " +
      "x.anchor_kind, " + (SK 't' 'tf')) `
    ("comment_facts x JOIN files f ON f.id = x.file_id " + (SYM 't' 'tf' 'x.anchor_symbol_id')) $LP
  'symbol_search' = T ("lower(f.path), " + (SK 's' 'f') + ", x.tokens, x.summary, x.remarks") `
    'symbol_search x JOIN symbols s ON s.id = x.symbol_id JOIN files f ON f.id = s.file_id' $LP
  'symbol_search_fts_docsize' = T ("lower(f.path), " + (SK 's' 'f') + ", d.sz") `
    'symbol_search_fts_docsize d JOIN symbols s ON s.id = d.id JOIN files f ON f.id = s.file_id' $LP
  # 1.56 lane EXT-S: the tables of the 1.56 extractor bump (DDL: SCHEMA_DDL_V156 in DRagLint.Storage.Schema).
  'symbol_extras' = T ("lower(f.path), " + (SK 's' 'sf') + ", x.noreturn, x.variant_part, x.variant_tag, x.param_mode, x.param_index") `
    ("symbol_extras x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id')) $LP
  'ds_field_accesses' = T ("lower(f.path), " + (SK 's' 'sf') + ", x.ordinal, x.mode, x.line, x.col, x.shape, x.dataset_text, x.field_text, " +
      "x.field_name, x.name_kind, x.name_text, x.accessor, x.root_kind, x.root_name, x.root_index, x.with_ctx, " +
      "x.rhs_start_line, x.rhs_start_col, x.rhs_end_line, x.rhs_end_col, x.stmt_line, x.stmt_col") `
    ("ds_field_accesses x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id')) $LP
  # 2.10: the rows of ds_field_accesses the resolver took out
  'ds_field_rejects' = T ("lower(f.path), " + (SK 's' 'sf') + ", x.ordinal, x.mode, x.line, x.col, x.shape, x.dataset_text, x.field_text, " +
      "x.field_name, x.name_kind, x.name_text, x.accessor, x.root_kind, x.root_name, x.root_index, x.with_ctx, " +
      "x.rhs_start_line, x.rhs_start_col, x.rhs_end_line, x.rhs_end_col, x.stmt_line, x.stmt_col") `
    ("ds_field_rejects x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id')) $LP
  'loop_facts' = T ("lower(f.path), " + (SK 's' 'sf') + ", x.ordinal, x.parent, x.kind, x.start_line, x.start_col, x.end_line, " +
      "x.end_col, x.cond_start_line, x.cond_start_col, x.cond_end_line, x.cond_end_col") `
    ("loop_facts x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id')) $LP
  'call_literal_args' = T ("lower(f.path), " + (SK 's' 'sf') + ", x.ordinal, x.call_line, x.call_col, x.callee_name, x.receiver_text, " +
      "x.arg_index, x.arg_count, x.lit_line, x.lit_col, x.lit_kind, x.value") `
    ("call_literal_args x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id')) $LP
  # 1.63 EXT163-EMIT: the tables of the 1.63 extractor bump (DDL: SCHEMA_DDL_V163 in DRagLint.Storage.Schema).
  'string_exprs' = T ("lower(f.path), " + (SK 's' 'sf') + ", x.ordinal, x.part_index, x.line, x.col, x.shape, x.part_line, " +
      "x.part_col, x.part_kind, x.part_text, x.param_index, x.fmt_arg_index") `
    ("string_exprs x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id')) $LP
  'member_string_writes' = T ("lower(f.path), " + (SK 's' 'sf') + ", x.ordinal, x.line, x.col, x.target_text, x.name_text, " +
      "x.receiver_text, x.value, x.complete, x.expr_ordinal") `
    ("member_string_writes x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id')) $LP
  'indirect_edges' = T ("lower(tf.path), " + (SK 't' 'tf') + ", " + (SK 'c' 'cf') + ", r.kind, r.name_text, r.start_line, r.start_col, " +
      "x.kind, x.via_text, lower(bf.path), x.bind_line, x.bind_col, x.confidence") `
    ("indirect_edges x JOIN symbols t ON t.id = x.target_symbol_id JOIN files tf ON tf.id = t.file_id " +
      (SYM 'c' 'cf' 'x.caller_symbol_id') + " LEFT JOIN refs r ON r.id = x.ref_id LEFT JOIN files bf ON bf.id = x.bind_file_id") 'lower(tf.path)'
  # 1.69 PP-INC (DDL: SCHEMA_DDL_V169_PP_INC): a variant is keyed by (inc_path, sig), never by its id;
  # a host link names the variant it produced by that key.
  'pp_inc_variants' = T 'lower(v.inc_path), v.sig' 'pp_inc_variants v' 'lower(v.inc_path)'
  'pp_inc_regions' = T ("lower(v.inc_path), v.sig, x.region, x.branch, x.parent, x.nesting, x.directive, x.condition, " +
      "x.start_line, x.end_line, x.active") `
    'pp_inc_regions x JOIN pp_inc_variants v ON v.id = x.variant_id' 'lower(v.inc_path)'
  'pp_inc_hosts' = T 'lower(f.path), x.entry, lower(v.inc_path), v.sig' `
    'pp_inc_hosts x JOIN files f ON f.id = x.file_id JOIN pp_inc_variants v ON v.id = x.variant_id' $LP
  # the *_unix stamps differ between two runs by design
  'repo_copy' = T ("'*', x.state, x.repo_path, x.repo_sha256, x.repo_size, x.repo_schema_version, x.copy_format, x.derived_format, x.last_error") 'repo_copy x' $null
  'concept_links' = T ("lower(f.path), x.link_kind, x.confidence, x.table_name, x.field_name, x.line, x.col, x.form_name, " +
      "x.form_class, x.component_name, x.dataset_name, " + (SK 's' 'sf') + ", " + (SK 'e' 'ef') + ", x.via, x.caption") `
    ("concept_links x JOIN files f ON f.id = x.file_id " + (SYM 's' 'sf' 'x.symbol_id') + " " + (SYM 'e' 'ef' 'x.enclosing_symbol_id')) $LP
  'concept_texts_fts_docsize' = T "'*', t.place, t.text_kind, t.table_name, t.field_name, t.text, d.sz" `
    'concept_texts_fts_docsize d JOIN concept_texts t ON t.id = d.id' $null
  # 1.67 COND-EXT (DDL: SCHEMA_DDL_V167): project_copies.copied_at_unix is a wall-clock stamp (differs
  # between two runs by design) and library_db is the path of the library copy the run was given, so
  # only what was copied is compared: the library fingerprint and the copied symbols.
  'project_copies' = T "lower(f.path), x.library_fp, x.symbols" 'project_copies x JOIN files f ON f.id = x.file_id' $LP
}
# 1.56: columns a 1.56 writer ALTERs onto an existing table; compared when the database has them
# (a pair of pre-1.56 databases has neither).
# Each entry: table -> list of @(column name, select expression). 2.5 INDEXDIFFKIND25: every column the explicit selects above
# did not carry (call_edges.edge_kind was missing: 458 edges changed call -> address and the tool said IDENTICAL).
function FileOf([string]$expr) { "(SELECT lower(zf.path) FROM files zf WHERE zf.id = $expr)" }
function SymOf([string]$expr) { "(SELECT lower(zf.path) || '|' || zs.kind || '|' || zs.qualified_name || '|' || zs.start_line || '|' || zs.start_col FROM symbols zs JOIN files zf ON zf.id = zs.file_id WHERE zs.id = $expr)" }
$OptionalCols = @{
  'data_flows' = @(,@('val_class', 'x.val_class'))   # 1.63 X6-1
  'symbol_facts' = @(@('must_writes', 'x.must_writes'), @('index_facts', 'x.index_facts'))
  'refs' = @(@('access_mode', 'r.access_mode'), @('receiver_type_text', 'r.receiver_type_text'), @('external_kind', 'r.external_kind'), @('inc_variant', 'r.inc_variant'))
  'call_edges' = @(,@('edge_kind', 'c.edge_kind'))
  # size: -size-1 marks a read in the write's own second (2.1 STAMPHASH racy stamp); the sign depends on the clock, the size does not
  'files' = @(@('size', 'CASE WHEN f.size < 0 THEN -f.size - 1 ELSE f.size END AS size'), @('framework', 'f.framework'), @('deep', 'f.deep'), @('form_file_id', (FileOf 'f.form_file_id')),
    @('code_page', 'f.code_page'), @('cp_source', 'f.cp_source'), @('cp_lossy', 'f.cp_lossy'), @('cp_hint', 'f.cp_hint'))   # 2.13 source pages
  'symbols' = @(@('is_class_method', 's.is_class_method'), @('inc_variant', 's.inc_variant'), @('impl_file_id', (FileOf 's.impl_file_id')))
  'unit_uses' = @(@('origin_path', 'u.origin_path'), @('include_line', 'u.include_line'))
  'classref_args' = @(@('class_qname', 'x.class_qname'), @('param_qname', 'x.param_qname'))
  'dfm_objects' = @(,@('pas_symbol_id', (SymOf 'x.pas_symbol_id')))
  'symbol_extras' = @(,@('variant_path', 'x.variant_path'))
}
# Columns deliberately NOT compared, per table, with the reason. Anything else a $Tables table has and no select carries is
# a coverage gap and stops the tool with exit 2 (a guard that cannot fail is how call_edges.edge_kind slipped through).
$ExemptCols = @{
  'files' = @('parsed_at')                                  # wall clock
  'compiler_findings' = @('imported_at')                    # wall clock
  'repo_copy' = @('repo_mtime_unix', 'copied_at_unix', 'checked_at_unix', 'derived_at_unix')   # wall clock
  'project_copies' = @('library_db', 'copied_at_unix')      # path of the run's library copy / wall clock
  'alias_slots' = @('ordinal'); 'alias_events' = @('ordinal'); 'alias_summaries' = @('ordinal')   # per-file position, rows keyed by content
}
# Per-file tables with no id column but file_id: every other column, grouped by the file's path.
# 1.67 COND-EXT: file_conditionals (roles per conditional symbol) and file_build (profile digest +
# active fingerprint) are per-file derived facts a conditional-define change must reproduce.
$FileGeneric = @('file_includes', 'dfm_nav_nodes', 'dfm_nav_props', 'dfm_properties', 'pp_regions', 'pp_directives',
                 'project_settings', 'call_arg_counts',   # 1.63 X6-5
                 'file_conditionals', 'file_build',
                 'value_uses',   # 2.8 BORDER28: what each name is read for, rows of one file
                 'file_includes_inactive')   # 1.69 COND-SEL-INACT (PP-INC tables: explicit entries in $Tables)
# Tables that hold no per-file rows on the corpora this is used for; compared generically (every
# column except ids and *_at) so a non-empty one is not skipped.
$Generic = @('fb_columns', 'fb_datasets', 'fb_enum_values', 'fb_field_info', 'fb_relations', 'orm_links',
             'concept_fields', 'concept_texts')   # 1.56 CONCEPT: no per-file rows; ids are excluded
# closure_cache (2026-10-14) is a cache of the compile-closure walk, not index data: a fresh copy
# has none, a run that walked has it.
# classref_args_v169 (1.69 EXT169-STORE2, SCHEMA_DDL_V169_CLASSREF_REBUILD) exists only inside the migration that
# rebuilds classref_args: created, filled, then renamed to classref_args -- never present in an indexed database.
$Skip = @('sqlite_stat1', 'sqlite_sequence', 'closure_cache', 'classref_args_v169')
$FtsShadowSuffixes = @('_data', '_idx', '_config', '_content', '_docsize')

function Get-FtsTables([long]$H) {
  @([DlDbDiff]::Rows($H, "SELECT name FROM sqlite_master WHERE type='table' AND sql LIKE 'CREATE VIRTUAL TABLE%USING fts5%'") | ForEach-Object { $_[0].Substring(1) })
}
function Get-Columns([long]$H, [string]$Table) {
  @([DlDbDiff]::Rows($H, "PRAGMA table_info('$Table')") | ForEach-Object { $_[1].Substring(1) })
}
function Get-QueryFor([long]$H, [string]$Table) { # -> @(sql, group expr)
  if ($Tables.Contains($Table)) {
    $sel, $frm, $gexpr = $Tables[$Table]
    $have = Get-Columns $H $Table
    if ($OptionalCols.ContainsKey($Table)) { foreach ($col in $OptionalCols[$Table]) { if ($have -contains $col[0]) { $sel += ', ' + $col[1] } } }
    return , @("SELECT $sel FROM $frm", $gexpr)
  }
  if ($Generic -contains $Table) {
    $cols = @(Get-Columns $H $Table | Where-Object { $_ -ne 'id' -and -not $_.EndsWith('_at') })
    return , @(("SELECT '*', " + (($cols | ForEach-Object { '"' + $_ + '"' }) -join ',') + " FROM '$Table'"), $null)
  }
  if ($FileGeneric -contains $Table) {
    $cols = @(Get-Columns $H $Table | Where-Object { $_ -ne 'file_id' })
    return , @(("SELECT lower(f.path), " + (($cols | ForEach-Object { 'x."' + $_ + '"' }) -join ',') + " FROM '$Table' x JOIN files f ON f.id = x.file_id"), 'lower(f.path)')
  }
  # exit 2, not 1: 1 means "the databases differ", and a caller must not read a missing comparison
  # as a difference (or, worse, a positive control as satisfied).
  [Console]::Error.WriteLine("index_db_diff: no comparison defined for table '$Table' -- add it to `$Tables, `$Generic or `$FileGeneric")
  exit 2
}
# Columns of an explicit $Tables table that no select carries and no exemption names: "table.column" list.
function Get-UncoveredColumns([long]$H, [string]$Table) {
  if (-not $Tables.Contains($Table)) { return @() }
  $sel, $frm, $gexpr = $Tables[$Table]
  $alias = ($frm -split '\s+')[1]
  $text = $sel + ' ' + $frm
  $opt = @(); if ($OptionalCols.ContainsKey($Table)) { $opt = @($OptionalCols[$Table] | ForEach-Object { $_[0] }) }
  $ex = @(); if ($ExemptCols.ContainsKey($Table)) { $ex = @($ExemptCols[$Table]) }
  $miss = @()
  foreach ($c in (Get-Columns $H $Table)) {
    if ($c -eq 'id' -or $opt -contains $c -or $ex -contains $c) { continue }
    $re = if ($alias -and $alias -ne 'WHERE') { "\b$alias\.$c\b" } else { "\b$c\b" }
    if ($text -notmatch $re) { $miss += "$Table.$c" }
  }
  $miss
}
function Get-FtsQuery([string]$Fts) { # -> @(sql, group expr)
  if ($Fts.StartsWith('concept_texts')) {   # 1.56 CONCEPT: content_rowid = concept_texts.id, no per-file rows
    return , @("SELECT '*', t.place, t.text_kind, t.table_name, t.field_name, v.term, v.col, v.offset FROM temp.v_$Fts v JOIN concept_texts t ON t.id = v.doc", $null)
  }
  if ($Fts.StartsWith('symbol_search')) {   # content_rowid = symbol_id, not a string_literals id
    return , @("SELECT lower(f.path), s.kind, s.qualified_name, s.start_line, s.start_col, v.term, v.col, v.offset FROM temp.v_$Fts v JOIN symbols s ON s.id = v.doc JOIN files f ON f.id = s.file_id", 'lower(f.path)')
  }
  , @("SELECT lower(f.path), l.source, l.kind, l.start_line, l.start_col, v.term, v.col, v.offset FROM temp.v_$Fts v JOIN string_literals l ON l.id = v.doc JOIN files f ON f.id = l.file_id", 'lower(f.path)')
}
function Get-RowSet([long]$H, [string]$Sql, $GroupExpr, [string]$Group) {
  if (-not $GroupExpr) { return , [DlDbDiff]::RowSet($H, $Sql, $null) }
  # a WHERE inside a (sub-select) is not the statement's own: without this the filter was appended with AND, a syntax error
  # on files and a no-op inside the last LEFT JOIN on symbols (every differing file listed the whole table's rows)
  $outer = $Sql; do { $prev = $outer; $outer = $outer -replace '\([^()]*\)', '' } while ($outer -ne $prev)
  $where = if ($outer.Contains(' WHERE ')) { ' AND ' } else { ' WHERE ' }
  , [DlDbDiff]::RowSet($H, $Sql + $where + "$GroupExpr = ?", $Group)
}
function Get-FileShas([long]$H) {
  $d = @{}
  foreach ($r in [DlDbDiff]::Rows($H, 'SELECT lower(path), sha256 FROM files')) { $d[$r[0].Substring(1)] = $r[1] }
  $d
}
function Get-TableNames([long]$H) {
  $fts = Get-FtsTables $H
  $set = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
  foreach ($r in [DlDbDiff]::Rows($H, "SELECT name FROM sqlite_master WHERE type='table'")) {
    $n = $r[0].Substring(1)
    if ($Skip -contains $n -or $fts -contains $n) { continue }
    $shadow = $false
    foreach ($f in $fts) { foreach ($s in $FtsShadowSuffixes) { if ($n -eq $f + $s) { $shadow = $true } } }
    if (-not $shadow) { [void]$set.Add($n) }
  }
  foreach ($f in $fts) { [void]$set.Add($f + '_docsize') }
  , $set
}
function Sort-Ordinal($Items) { $a = [string[]]@(if ($null -ne $Items) { $Items | ForEach-Object { $_ } }); [Array]::Sort($a, [StringComparer]::Ordinal); $a }

$ha = [DlDbDiff]::OpenRo((Resolve-Path -LiteralPath $DbA).Path)
$hb = [DlDbDiff]::OpenRo((Resolve-Path -LiteralPath $DbB).Path)
try {
  foreach ($h in $ha, $hb) {
    foreach ($f in (Get-FtsTables $h)) { [DlDbDiff]::Exec($h, "CREATE VIRTUAL TABLE IF NOT EXISTS temp.v_$f USING fts5vocab(main, '$f', 'instance')") }
  }
  $shaA = Get-FileShas $ha; $shaB = Get-FileShas $hb
  $changed = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
  foreach ($p in $shaA.Keys) { if ($shaB.ContainsKey($p) -and $shaA[$p] -ne $shaB[$p]) { [void]$changed.Add($p) } }
  foreach ($p in (Sort-Ordinal $changed)) { Write-Output "  SOURCE CHANGED between the runs (excluded): $p" }
  $onlyAB = @($shaA.Keys) + @($shaB.Keys) | Where-Object { $shaA.ContainsKey($_) -ne $shaB.ContainsKey($_) } | Select-Object -Unique
  foreach ($p in (Sort-Ordinal $onlyAB)) { Write-Output ("  FILE ONLY IN {0}: {1}" -f $(if ($shaA.ContainsKey($p)) { 'A' } else { 'B' }), $p) }

  $ta = Get-TableNames $ha; $tb = Get-TableNames $hb
  $diffs = 0
  $sym = [Collections.Generic.HashSet[string]]::new($ta, [StringComparer]::Ordinal); $sym.SymmetricExceptWith($tb)
  foreach ($t in (Sort-Ordinal $sym)) { Write-Output ("  TABLE ONLY IN {0}: {1}" -f $(if ($ta.Contains($t)) { 'A' } else { 'B' }), $t); $diffs++ }
  $gaps = @(); foreach ($h in $ha, $hb) { foreach ($t in $Tables.Keys) { $gaps += Get-UncoveredColumns $h $t } }
  $gaps = @($gaps | Select-Object -Unique)
  if ($gaps.Count) { [Console]::Error.WriteLine("index_db_diff: column(s) no comparison covers: $($gaps -join ', ') -- add them to the table's select, `$OptionalCols or (with a reason) `$ExemptCols"); exit 2 }
  $jobs = New-Object System.Collections.Generic.List[object]
  foreach ($t in (Sort-Ordinal @($ta | Where-Object { $tb.Contains($_) }))) { $q = Get-QueryFor $ha $t; $jobs.Add(@($t, $q[0], $q[1])) }
  $ftsA = Get-FtsTables $ha; $ftsB = Get-FtsTables $hb
  foreach ($f in (Sort-Ordinal @($ftsA | Where-Object { $ftsB -contains $_ }))) { $q = Get-FtsQuery $f; $jobs.Add(@("$f (fts5vocab)", $q[0], $q[1])) }
  foreach ($job in $jobs) {
    $label, $sql, $gexpr = $job
    $da = [DlDbDiff]::Digests($ha, $sql); $db = [DlDbDiff]::Digests($hb, $sql)
    $total = [long]0; foreach ($v in $da.Values) { $total += [long]$v[0] }
    $bad = New-Object System.Collections.Generic.List[string]
    $groups = [Collections.Generic.HashSet[string]]::new($da.Keys, [StringComparer]::Ordinal); $groups.UnionWith($db.Keys)
    foreach ($g in $groups) {
      if ($changed.Contains($g.Substring(1))) { continue }
      $x = $null; $y = $null
      $okA = $da.TryGetValue($g, [ref]$x); $okB = $db.TryGetValue($g, [ref]$y)
      if ($okA -ne $okB -or ($okA -and ($x[0] -ne $y[0] -or $x[1] -ne $y[1]))) { $bad.Add($g) }
    }
    $badSorted = Sort-Ordinal $bad
    Write-Output ('  {0,-28} {1,10} rows  {2}' -f $label, $total, $(if ($badSorted.Count -eq 0) { 'same' } else { "DIFF in $($badSorted.Count) file(s)" }))
    if ($badSorted.Count -eq 0) { continue }
    $diffs++
    # per-column change counts: groups (files) in which each select column's own digest differs
    $names = [DlDbDiff]::ColNames($ha, $sql); $cda = [DlDbDiff]::ColDigests($ha, $sql); $cdb = [DlDbDiff]::ColDigests($hb, $sql)
    $colBad = @{}; $ck = [Collections.Generic.HashSet[string]]::new($cda.Keys, [StringComparer]::Ordinal); $ck.UnionWith($cdb.Keys)
    foreach ($k in $ck) {
      $sep = $k.LastIndexOf([char]0x1e); $gk = $k.Substring(0, $sep)
      if ($changed.Contains($gk.Substring(1))) { continue }
      $x = $null; $y = $null; $okA = $cda.TryGetValue($k, [ref]$x); $okB = $cdb.TryGetValue($k, [ref]$y)
      if ($okA -ne $okB -or ($okA -and ($x[0] -ne $y[0] -or $x[1] -ne $y[1]))) { $ci = [int]$k.Substring($sep + 1); $colBad[$ci] = 1 + [int]$colBad[$ci] }
    }
    foreach ($ci in ($colBad.Keys | Sort-Object)) { $nm = $names[$ci]; if ($nm.Length -gt 60) { $nm = $nm.Substring(0, 60) + '...' }; Write-Output ("      column {0} [{1}]: differs in {2} file(s)" -f $ci, $nm, $colBad[$ci]) }
    foreach ($g in ($badSorted | Select-Object -First $Show)) {
      $gname = if ($g -eq 'n') { 'None' } else { $g.Substring(1) }
      $a = Get-RowSet $ha $sql $gexpr $gname; $b = Get-RowSet $hb $sql $gexpr $gname
      $onlyA = [Collections.Generic.HashSet[string]]::new($a, [StringComparer]::Ordinal); $onlyA.ExceptWith($b)
      $onlyB = [Collections.Generic.HashSet[string]]::new($b, [StringComparer]::Ordinal); $onlyB.ExceptWith($a)
      Write-Output ("      {0}: only A {1}, only B {2}" -f $gname, $onlyA.Count, $onlyB.Count)
      foreach ($pair in @(@('A', $onlyA), @('B', $onlyB))) {
        foreach ($r in (Sort-Ordinal $pair[1] | Select-Object -First $Show)) {
          $into = $false; foreach ($c in $changed) { if ($r.Contains("'$c'")) { $into = $true; break } }
          $line = $r; if ($line.Length -gt 220) { $line = $line.Substring(0, 220) }
          Write-Output ("        {0}{1} {2}" -f $pair[0], $(if ($into) { ' [points into a changed file]' } else { '' }), $line)
        }
      }
    }
  }
  if ($diffs -eq 0) { Write-Output ('IDENTICAL' + $(if ($changed.Count) { " (outside $($changed.Count) changed source file(s))" } else { '' })) }
  else { Write-Output "$diffs TABLE(S) DIFFER" }
  exit $(if ($diffs -eq 0) { 0 } else { 1 })
} finally {
  [DlDbDiff]::Close($ha); [DlDbDiff]::Close($hb)
}
