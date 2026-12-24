<#
  DlSqlite.ps1 -- v162 PYCONV-B. Tiny SQLite access for runners that used to shell out to python's sqlite3.
  Dot-source it, then:
    Import-DlSqlite -Dll <path to the engine's sqlite3.dll>
    [DlSqlite]::Query($db, $sql)   -> object[][]  (read-only open; NULL = $null, integers = [long], reals = [double], text = [string])
    [DlSqlite]::Exec($db, $sql)    -> int rc      (read-write open; 0 = ok; may hold several statements)
    [DlSqlite]::ExecChanges($db, $sql) -> rows changed by the last statement, or -1 on error
    [DlSqlite]::Scalar($db, $sql)  -> first column of the first row, or $null
  The DLL is the one the engine itself loads (same bitness as the pwsh 7 host).
  Lives in tools\perf since 2.6 PS26-10B (was tests\DlSqlite.ps1); its only readers are scenarios.ps1 and scoped-resolve-ab.ps1 here.
#>
if (-not ('DlSqlite' -as [type])) {
  Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class DlSqlite {
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string p);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_open_v2(byte[] f, out IntPtr db, int flags, IntPtr vfs);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_exec(IntPtr db, byte[] sql, IntPtr cb, IntPtr arg, IntPtr err);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_close(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_changes(IntPtr db);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_prepare_v2(IntPtr db, byte[] sql, int n, out IntPtr st, IntPtr tail);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_step(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_finalize(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_count(IntPtr st);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_type(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern long sqlite3_column_int64(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern double sqlite3_column_double(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern IntPtr sqlite3_column_text(IntPtr st, int i);
  [DllImport("sqlite3.dll", CallingConvention = CallingConvention.Cdecl)] static extern int sqlite3_column_bytes(IntPtr st, int i);
  public static string DllPath = null;
  static byte[] Z(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
  static IntPtr Open(string file, int flags) {
    if (DllPath != null && LoadLibraryW(DllPath) == IntPtr.Zero) throw new Exception("cannot load " + DllPath);
    IntPtr db; int rc = sqlite3_open_v2(Z(file), out db, flags, IntPtr.Zero);
    if (rc != 0) { sqlite3_close(db); throw new Exception("sqlite open rc=" + rc + " " + file); }
    return db;
  }
  public static int Exec(string file, string sql) {
    IntPtr db = Open(file, 2);
    try { return sqlite3_exec(db, Z(sql), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero); } finally { sqlite3_close(db); }
  }
  public static int ExecChanges(string file, string sql) {
    IntPtr db = Open(file, 2);
    try { int rc = sqlite3_exec(db, Z(sql), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero); return rc == 0 ? sqlite3_changes(db) : -1; } finally { sqlite3_close(db); }
  }
  public static object[][] Query(string file, string sql) {
    IntPtr db = Open(file, 1);
    try {
      IntPtr st; int rc = sqlite3_prepare_v2(db, Z(sql), -1, out st, IntPtr.Zero);
      if (rc != 0) throw new Exception("sqlite prepare rc=" + rc + " : " + sql);
      var rows = new List<object[]>();
      try {
        while (sqlite3_step(st) == 100) {
          int n = sqlite3_column_count(st); var r = new object[n];
          for (int i = 0; i < n; i++) {
            int t = sqlite3_column_type(st, i);
            if (t == 1) r[i] = sqlite3_column_int64(st, i);
            else if (t == 2) r[i] = sqlite3_column_double(st, i);
            else if (t == 3 || t == 4) {
              IntPtr p = sqlite3_column_text(st, i); int len = sqlite3_column_bytes(st, i);
              byte[] b = new byte[len]; if (len > 0) Marshal.Copy(p, b, 0, len);
              r[i] = Encoding.UTF8.GetString(b);
            } else r[i] = null;
          }
          rows.Add(r);
        }
      } finally { sqlite3_finalize(st); }
      return rows.ToArray();
    } finally { sqlite3_close(db); }
  }
  public static object Scalar(string file, string sql) {
    var r = Query(file, sql); return (r.Length > 0 && r[0].Length > 0) ? r[0][0] : null;
  }
}
'@
}
function Import-DlSqlite {
  param([Parameter(Mandatory)][string]$Dll)
  [DlSqlite]::DllPath = (Resolve-Path -LiteralPath $Dll).Path
}
