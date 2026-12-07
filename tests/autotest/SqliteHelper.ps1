# SqliteHelper.ps1 -- dot-source. Reads / writes a SQLite file through the engine's own
# sqlite3.dll (P/Invoke), so a runner needs no python. Scratch DB copies only.
#   Initialize-DlSqlite -Dll <...\sqlite3.dll>
#   Invoke-DlSqlite  $db $sql            -> rows changed (-1 open failed, -2 sql failed)
#   Get-DlSqliteRows $db $sql            -> array of ordered hashtables (column name -> value;
#                                           NULL = $null, integer = [long], real = [double], text = [string])
if (-not ('DlPyConvSqlite' -as [type])) {
  Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class DlPyConvSqlite {
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string p);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_open(byte[] f, out IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_exec(IntPtr db, byte[] sql, IntPtr cb, IntPtr arg, IntPtr err);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_changes(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_close(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern long sqlite3_last_insert_rowid(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_prepare_v2(IntPtr db, byte[] sql, int n, out IntPtr st, IntPtr tail);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_step(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_finalize(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_count(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_column_name(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_type(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern long sqlite3_column_int64(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern double sqlite3_column_double(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_column_text(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_bytes(IntPtr st, int i);
  static byte[] Z(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
  static string S(IntPtr p, int n) { byte[] b = new byte[n]; if (n > 0) Marshal.Copy(p, b, 0, n); return Encoding.UTF8.GetString(b); }
  public static void Load(string dll) { LoadLibraryW(dll); }
  public static int Exec(string file, string sql) {
    IntPtr db; if (sqlite3_open(Z(file), out db) != 0) return -1;
    try { if (sqlite3_exec(db, Z(sql), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero) != 0) return -2; return sqlite3_changes(db); }
    finally { sqlite3_close(db); }
  }
  // Persistent connection (a holder process keeps a write transaction open across sleeps).
  public static long Open(string file) { IntPtr db; if (sqlite3_open(Z(file), out db) != 0) return 0; return db.ToInt64(); }
  public static int ExecOn(long h, string sql) { return sqlite3_exec(new IntPtr(h), Z(sql), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero); }
  public static void Close(long h) { sqlite3_close(new IntPtr(h)); }
  public static long LastRowId(long h) { return sqlite3_last_insert_rowid(new IntPtr(h)); }
  // Row 0 = column names (as strings); then one object[] per row. Throws on failure.
  public static List<object[]> Query(string file, string sql) {
    IntPtr db; if (sqlite3_open(Z(file), out db) != 0) throw new Exception("sqlite open failed: " + file);
    try { return QueryDb(db, sql); } finally { sqlite3_close(db); }
  }
  // Same, on a persistent connection from Open().
  public static List<object[]> QueryOn(long h, string sql) { return QueryDb(new IntPtr(h), sql); }
  static List<object[]> QueryDb(IntPtr db, string sql) {
    IntPtr st; if (sqlite3_prepare_v2(db, Z(sql), -1, out st, IntPtr.Zero) != 0) throw new Exception("sqlite prepare failed: " + sql);
    try {
      var res = new List<object[]>(); int n = sqlite3_column_count(st);
      var names = new object[n]; for (int i = 0; i < n; i++) names[i] = Marshal.PtrToStringAnsi(sqlite3_column_name(st, i));
      res.Add(names);
      int rc;
      while ((rc = sqlite3_step(st)) == 100) {
        var row = new object[n];
        for (int i = 0; i < n; i++) {
          switch (sqlite3_column_type(st, i)) {
            case 1: row[i] = sqlite3_column_int64(st, i); break;
            case 2: row[i] = sqlite3_column_double(st, i); break;
            case 5: row[i] = null; break;
            default: row[i] = S(sqlite3_column_text(st, i), sqlite3_column_bytes(st, i)); break;
          }
        }
        res.Add(row);
      }
      if (rc != 101) throw new Exception("sqlite step failed rc=" + rc);
      return res;
    } finally { sqlite3_finalize(st); }
  }
}
'@
}
function Initialize-DlSqlite([Parameter(Mandatory)][string]$Dll) { [DlPyConvSqlite]::Load($Dll) }
function Invoke-DlSqlite([string]$Db, [string]$Sql) { return [DlPyConvSqlite]::Exec($Db, $Sql) }
function ConvertTo-DlSqliteRows($all) {
  $names = $all[0]
  for ($r = 1; $r -lt $all.Count; $r++) {
    $h = [ordered]@{}
    for ($i = 0; $i -lt $names.Count; $i++) { $h[[string]$names[$i]] = $all[$r][$i] }
    $h
  }
}
function Get-DlSqliteRows([string]$Db, [string]$Sql) { ConvertTo-DlSqliteRows ([DlPyConvSqlite]::Query($Db, $Sql)) }
function Get-DlSqliteRowsOn([long]$H, [string]$Sql) { ConvertTo-DlSqliteRows ([DlPyConvSqlite]::QueryOn($H, $Sql)) }
