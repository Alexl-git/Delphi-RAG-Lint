<#
  run_cond_oracle.ps1 -- 1.67 COND-ORACLE (SPEC-COND-INDEX section 3, "Resolve pass"): the library oracle never
  answers from a library file the PROJECT holds as a copy (a project_copies row with the same path). A call whose
  receiver reaches the copied unit only THROUGH library declarations (a library class whose parent is the copied
  class, a library global / routine typed by it) binds to the PROJECT's symbol of the copy -- one call edge, no
  refs.external_target -- and a member only the project's build declares (`{$IFDEF PROJ_X} XOnly`) binds too,
  where the library's build said no-member. Without the row everything is as before (control).

  Fixture: tests\fixtures\cond_index\lib (LibUnit, the copied unit; on ProjO's search path, so the project DB holds
  it) + tests\fixtures\cond_oracle (ProjO = PROJ_X;PROJ_Q, ProjMain.pas with markers O1..O9, lib2\ = library-only
  units LibDerived / LibMaker). The private "library" DB indexes cond_index\lib + cond_oracle\lib2.

  I* = the instrument.  P* = positive controls.  X* = the contract (RED before COND-ORACLE).
  The project_copies row is written by hand (COND-SEL writes it in production) through the engine's sqlite3.dll.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_cond_oracle_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Continue'
$script:nPass = 0; $script:nFail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:nPass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:nFail++; Write-Host "[FAIL] $Name" -ForegroundColor Red; if ($Detail) { Write-Host "      $Detail" -ForegroundColor DarkGray } }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\cond_index') (Join-Path $WorkDir 'cond_index') -Recurse
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\cond_oracle') (Join-Path $WorkDir 'cond_oracle') -Recurse
Push-Location $WorkDir   # only the explicit --db / --library-db count
# The project_copies row is written by HAND (I5 / X9 control it); settings.conditionalCopies defaults to auto since
# 1.67, which would select the same copy on its own and make the no-row controls (P2-P4, X9) unreachable: pin it off.
[IO.File]::WriteAllText((Join-Path $WorkDir '.drag-lint.json'), '{ "settings": { "conditionalCopies": "off" } }', [Text.Encoding]::ASCII)

# ---- a hand writer for project_copies: sqlite3.dll beside the engine (drag-lint sql is read-only) ----
if (-not ('CondOracleSqlite' -as [type])) {
  Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class CondOracleSqlite {
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int OpenV2(byte[] f, out IntPtr db, int flags, IntPtr vfs);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int ExecFn(IntPtr db, byte[] sql, IntPtr cb, IntPtr arg, out IntPtr err);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int CloseFn(IntPtr db);
  static byte[] Z(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
  public static int Exec(string dll, string file, string sql) {
    IntPtr lib = NativeLibrary.Load(dll);
    var open  = Marshal.GetDelegateForFunctionPointer<OpenV2>(NativeLibrary.GetExport(lib, "sqlite3_open_v2"));
    var exec  = Marshal.GetDelegateForFunctionPointer<ExecFn>(NativeLibrary.GetExport(lib, "sqlite3_exec"));
    var close = Marshal.GetDelegateForFunctionPointer<CloseFn>(NativeLibrary.GetExport(lib, "sqlite3_close"));
    IntPtr db; IntPtr err;
    int rc = open(Z(file), out db, 2 /* SQLITE_OPEN_READWRITE */, IntPtr.Zero);
    if (rc != 0) return rc;
    try { return exec(db, Z(sql), IntPtr.Zero, IntPtr.Zero, out err); }
    finally { close(db); }
  }
}
"@
}
$SqliteDll = Join-Path (Split-Path $Exe) 'sqlite3.dll'
$CopiesDdl = 'CREATE TABLE IF NOT EXISTS project_copies (file_id INTEGER PRIMARY KEY REFERENCES files(id) ON DELETE CASCADE, ' +
             'library_db TEXT NOT NULL, library_fp TEXT NOT NULL, symbols TEXT NOT NULL, copied_at_unix INTEGER NOT NULL)'
function SetCopyRow([string]$Db, [string]$LibDb, [string]$Leaf) {
  $sql = $CopiesDdl + '; DELETE FROM project_copies; INSERT INTO project_copies (file_id, library_db, library_fp, symbols, copied_at_unix) ' +
         "SELECT id, '$($LibDb.Replace("'", "''"))', '', 'proj_x', 0 FROM files WHERE lower(path) LIKE '%\" + $Leaf.ToLower() + "'"
  [CondOracleSqlite]::Exec($SqliteDll, $Db, $sql)
}
function ClearCopyRows([string]$Db) { [CondOracleSqlite]::Exec($SqliteDll, $Db, $CopiesDdl + '; DELETE FROM project_copies') }

function Run([string[]]$A) {
  $out = (& { $ErrorActionPreference = 'Continue'; & $Exe @A 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
# sql --json rows are POSITIONAL arrays: map them onto columns[].name. Rows are UNROLLED (wrap calls in @()).
function Sql([string]$Db, [string]$Q) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $Db --json --limit 0 2>$null }) -join "`n"
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return }
  if ($null -eq $j) { return }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  $out.ToArray()
}

$Fx      = Join-Path $WorkDir 'cond_oracle'
$Main    = Join-Path $Fx 'ProjMain.pas'
$Dproj   = Join-Path $Fx 'ProjO.dproj'
$LibDb   = Join-Path $WorkDir 'lib.sqlite'
$ProjDb  = Join-Path $WorkDir 'projO.sqlite'
$CopyPath = (Join-Path $WorkDir 'cond_index\lib\LibUnit.pas').ToLower()

# marker -> 1-based line of ProjMain.pas
$Lines = @{}
$src = [IO.File]::ReadAllLines($Main)
for ($i = 0; $i -lt $src.Length; $i++) { if ($src[$i] -match '// (O\d+)\b') { $Lines[$Matches[1]] = $i + 1 } }

# One marker's answer: 'edge:<qname>@copy|proj|other (n=<edges on the line>)', 'ext:<name> (n=..)' or 'none (n=..)'.
function Snap([string]$Db) {
  $rows = @(Sql $Db ("SELECT r.start_line AS ln, r.kind AS kind, r.external_target AS ext, s.qualified_name AS tq, f2.path AS tpath, " +
                     "ce.ref_id AS eid FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges ce ON ce.ref_id = r.id " +
                     "LEFT JOIN symbols s ON s.id = ce.target_symbol_id LEFT JOIN files f2 ON f2.id = s.file_id " +
                     "WHERE lower(f.path) LIKE '%\projmain.pas' AND r.kind IN ('call', 'member-access')"))
  $snap = [ordered]@{}
  foreach ($m in ($Lines.Keys | Sort-Object { [int]$_.Substring(1) })) {
    $ln = $Lines[$m]
    $on = @($rows | Where-Object { [int]$_.ln -eq $ln })
    $call = @($on | Where-Object { $_.kind -eq 'call' })
    $n = @($on | Where-Object { $null -ne $_.eid }).Count
    $state = 'none'
    if ($call.Count -eq 1) {
      $c = $call[0]
      if ($null -ne $c.eid) {
        $where = if (([string]$c.tpath).ToLower() -eq $CopyPath) { 'copy' } elseif (([string]$c.tpath).ToLower().EndsWith('\projmain.pas')) { 'proj' } else { 'other' }
        $state = "edge:$($c.tq)@$where"
      } elseif ($c.ext) { $state = "ext:$($c.ext)" }
    } else { $state = "calls=$($call.Count)" }
    $snap[$m] = "$state (n=$n)"
  }
  $snap
}
function SnapText($S) { ($S.Keys | ForEach-Object { "$_=$($S[$_])" }) -join '; ' }

# ---- the instrument: a private library over the two library folders, the project with --library-db ----
$r1 = Run @('index', (Join-Path $WorkDir 'cond_index\lib'), '--db', $LibDb)
$r2 = Run @('index', (Join-Path $Fx 'lib2'), '--db', $LibDb)
Check 'I1 private library (cond_index\lib + cond_oracle\lib2) built' (($r1.Code -eq 0) -and ($r2.Code -eq 0) -and (Test-Path $LibDb)) ($r1.Out + "`n" + $r2.Out)
$rp = Run @('index', '--project', $Dproj, '--db', $ProjDb, '--library-db', $LibDb)
Check 'I2 ProjO (PROJ_X;PROJ_Q) indexed against the private library' (($rp.Code -eq 0) -and (Test-Path $ProjDb)) $rp.Out
$pf = @(Sql $ProjDb "SELECT lower(path) AS p FROM files" | ForEach-Object { $_.p })
$lf = @(Sql $LibDb  "SELECT lower(path) AS p FROM files" | ForEach-Object { $_.p })
Check 'I3 LibUnit.pas is in BOTH DBs under one path; LibDerived / LibMaker only in the library' `
  (($pf -contains $CopyPath) -and ($lf -contains $CopyPath) -and (@($pf | Where-Object { $_ -match '\\lib2\\' }).Count -eq 0) -and
   (@($lf | Where-Object { $_ -match '\\lib2\\lib(derived|maker)\.pas$' }).Count -eq 2)) ("proj: $($pf -join ', ')`n      lib: $($lf -join ', ')")
Check 'I4 the eleven markers O1..O11 are found in ProjMain.pas' ($Lines.Count -eq 11) (($Lines.Keys | Sort-Object) -join ',')

# ---- control: no project_copies row ----
$C1 = Snap $ProjDb
$rr = Run @('index', '--project', $Dproj, '--db', $ProjDb, '--library-db', $LibDb, '--resolve-only')
$C2 = Snap $ProjDb
Check 'P1 --resolve-only without a row reproduces the first resolve (the row is the only variable)' (((SnapText $C1) -eq (SnapText $C2)) -and ($rr.Code -eq 0)) "first:  $(SnapText $C1)`n      second: $(SnapText $C2)"
Check 'P2 control: the oracle path is live -- D.Foo answers the LIBRARY name, D.Bar (LibDerived, not shadowed) too' `
  (($C1['O1'] -eq 'ext:LibUnit.TLibThing.Foo (n=0)') -and ($C1['O8'] -eq 'ext:LibDerived.TLibDerived.Bar (n=0)')) (SnapText $C1)
Check 'P3 control: D.XOnly declines (the library build of LibUnit has no XOnly); T.Foo (typed in the project) is local' `
  (($C1['O2'] -eq 'none (n=0)') -and ($C1['O9'] -eq 'edge:LibUnit.TLibThing.Foo@copy (n=1)')) (SnapText $C1)
Check 'P4 control: a bare Foo in TMine.Run answers the library name, a bare XOnly declines' `
  (($C1['O11'] -eq 'ext:LibUnit.TLibThing.Foo (n=0)') -and ($C1['O10'] -eq 'none (n=0)')) (SnapText $C1)

# ---- the contract: a project_copies row for LibUnit.pas ----
$rc = SetCopyRow $ProjDb $LibDb 'LibUnit.pas'
$n  = @(Sql $ProjDb "SELECT file_id FROM project_copies").Count
Check 'I5 project_copies row for LibUnit.pas written by hand' (($rc -eq 0) -and ($n -eq 1)) "rc=$rc rows=$n"
$rx = Run @('index', '--project', $Dproj, '--db', $ProjDb, '--library-db', $LibDb, '--resolve-only')
$X = Snap $ProjDb
Check 'I6 --resolve-only with the row ran' ($rx.Code -eq 0) $rx.Out
Check 'X1 D.Foo (library class, copied parent) binds to the PROJECT copy symbol: one call edge, no external name' `
  ($X['O1'] -eq 'edge:LibUnit.TLibThing.Foo@copy (n=1)') "got '$($X['O1'])'"
Check 'X2 D.XOnly -- declared only by the project build of LibUnit -- binds to the copy (was no-member)' `
  ($X['O2'] -eq 'edge:LibUnit.TLibThing.XOnly@copy (n=1)') "got '$($X['O2'])'"
Check 'X3 GThing.Foo (library global typed by the copied class) binds to the copy' `
  ($X['O5'] -eq 'edge:LibUnit.TLibThing.Foo@copy (n=1)') "got '$($X['O5'])'"
Check 'X3b MakeThing.Foo / MakeThing.XOnly (a library ROUTINE typed by the copied class) bind to the copy (COPYBIND-167: was none -- the copy type stopped the oracle)' `
  (($X['O3'] -eq 'edge:LibUnit.TLibThing.Foo@copy (n=1)') -and ($X['O4'] -eq 'edge:LibUnit.TLibThing.XOnly@copy (n=1)')) "O3 '$($X['O3'])'  O4 '$($X['O4'])'"
Check 'X4 M.Foo / M.XOnly (project class, library parent, copied grand-parent) bind to the copy' `
  (($X['O6'] -eq 'edge:LibUnit.TLibThing.Foo@copy (n=1)') -and ($X['O7'] -eq 'edge:LibUnit.TLibThing.XOnly@copy (n=1)')) "O6 '$($X['O6'])'  O7 '$($X['O7'])'"
Check 'X5 D.Bar (member of the NON-copied library class) still answers the library name' `
  ($X['O8'] -eq 'ext:LibDerived.TLibDerived.Bar (n=0)') "got '$($X['O8'])'"
Check 'X6 T.Foo (typed in the project) unchanged: one local edge' ($X['O9'] -eq 'edge:LibUnit.TLibThing.Foo@copy (n=1)') "got '$($X['O9'])'"
Check 'X10 bare XOnly / Foo inside TMine.Run (inherited from the copy through the library parent) bind to the copy' `
  (($X['O10'] -eq 'edge:LibUnit.TLibThing.XOnly@copy (n=1)') -and ($X['O11'] -eq 'edge:LibUnit.TLibThing.Foo@copy (n=1)')) "O10 '$($X['O10'])'  O11 '$($X['O11'])'"
$shadowExt = @(Sql $ProjDb "SELECT r.id FROM refs r WHERE r.external_target LIKE 'LibUnit.%'")
Check 'X7 no ref of the project DB names the shadowed library file (external_target LibUnit.*)' ($shadowExt.Count -eq 0) "$($shadowExt.Count) ref(s)"
$fooEdges = @(Sql $ProjDb ("SELECT ce.ref_id FROM call_edges ce JOIN symbols s ON s.id = ce.target_symbol_id " +
                           "WHERE s.qualified_name = 'LibUnit.TLibThing.Foo' AND s.kind = 'method'"))
Check 'X8 LibUnit.TLibThing.Foo (the copy) has 6 call edges: O1, O3, O5, O6, O11 through the library + O9 local' ($fooEdges.Count -eq 6) "$($fooEdges.Count) edge(s); $(SnapText $X)"

# ---- positive control of the filter: remove the row, resolve again -> exactly the control ----
$rd = ClearCopyRows $ProjDb
$rz = Run @('index', '--project', $Dproj, '--db', $ProjDb, '--library-db', $LibDb, '--resolve-only')
$Z = Snap $ProjDb
Check 'X9 row removed -> the control again, marker for marker (the row is the switch, not luck)' `
  (($rd -eq 0) -and ($rz.Code -eq 0) -and ((SnapText $Z) -eq (SnapText $C1))) "control: $(SnapText $C1)`n      now:     $(SnapText $Z)"

} finally {
  Pop-Location -ErrorAction SilentlyContinue
  Write-Host ''
  Write-Host ("run_cond_oracle: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
  if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
if ($script:nFail -gt 0) { exit 1 } else { exit 0 }
