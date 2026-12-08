<#
  run_v167_TYU1B.ps1 -- 1.67 TYU1B (follow-up of EXT-CATCH TYU-1): which declarations of the PROJECT index keep the
  library type-use stream from offering a `type_use` its LIBRARY target.

  TYU-1 declined every name ANY symbol of the project index spells. Loader: TObject (896 uses) kept no target because the
  COND-SEL copy of System.JSON declares the SCOPED enum value TJSONMappers.TObj.TObject -- a value reachable only as
  TObj.TObject, which hides no bare TObject (UnitScopeWriteTarget's E14 rule). TYU1B: a scoped enum value never counts,
  and a declaration in a project COPY of a library unit counts only for a site in that unit -- a copy is library code,
  which the library oracle already judges by visibility through the copy overlay (COND-ORACLE). And the oracle no longer
  offers a type declared in the IMPLEMENTATION section of a used unit (visible to no other unit; X4 / X9 found it).

  Fixture tests\fixtures\v167\tyu1b: lib\LibCopy.pas and lib\LibCopy2.pas (on ProjT's search path, so the project index
  holds them; the runner writes their project_copies rows by hand, as cond_oracle does), lib2\LibCore.pas and
  lib2\LibHidden.pas (library only) make the private library DB; ProjT (TyuScoped = scoped enum value TPlain, TyuLoose =
  unscoped value TLoose, TyuOwn = project class TShadowed, TyuUse / TyuUse2 = the sites, markers // U1..U8, // V1..V3)
  is indexed with --project --library-db.
  settings.conditionalCopies is pinned off (local .drag-lint.json in the work folder): the copy rows are the runner's.

  I* = the instrument.  P* = positive controls (green before and after).  X* = the contract (RED before TYU1B).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v167_tyu1b_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v167\tyu1b') (Join-Path $WorkDir 'tyu1b') -Recurse
Push-Location $WorkDir   # only the explicit --db / --library-db count
[IO.File]::WriteAllText((Join-Path $WorkDir '.drag-lint.json'), '{ "settings": { "conditionalCopies": "off" } }', [Text.Encoding]::ASCII)

# ---- a hand writer for project_copies: sqlite3.dll beside the engine (drag-lint sql is read-only) ----
if (-not ('Tyu1bSqlite' -as [type])) {
  Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class Tyu1bSqlite {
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

$Fx     = Join-Path $WorkDir 'tyu1b'
$Dproj  = Join-Path $Fx 'ProjT.dproj'
$LibDb  = Join-Path $WorkDir 'lib.sqlite'
$ProjDb = Join-Path $WorkDir 'projT.sqlite'

# marker -> 1-based line; LibCopy's two sites by their text
$Lines = @{}
foreach ($u in 'TyuUse.pas', 'TyuUse2.pas') {
  $src = [IO.File]::ReadAllLines((Join-Path $Fx $u))
  for ($i = 0; $i -lt $src.Length; $i++) { if ($src[$i] -match '// ([UV]\d+)\b') { $Lines[$Matches[1]] = $i + 1 } }
}
$src = [IO.File]::ReadAllLines((Join-Path $Fx 'lib\LibCopy.pas'))
for ($i = 0; $i -lt $src.Length; $i++) {
  if ($src[$i] -match '^\s*InCopy:') { $Lines['InCopy'] = $i + 1 }
  if ($src[$i] -match '^\s*InImpl:') { $Lines['InImpl'] = $i + 1 }
}
Check 'I0 fixture markers U1..U8, V1..V3, InCopy, InImpl found' ($Lines.Count -eq 13) "found: $(($Lines.Keys | Sort-Object) -join ',')"

$r1 = Run @('index', (Join-Path $Fx 'lib'), '--db', $LibDb)
$r2 = Run @('index', (Join-Path $Fx 'lib2'), '--db', $LibDb)
Check 'I1 private library (lib\LibCopy + lib2\LibCore) built' (($r1.Code -eq 0) -and ($r2.Code -eq 0) -and (Test-Path $LibDb)) ($r1.Out + "`n" + $r2.Out)
$rp = Run @('index', '--project', $Dproj, '--db', $ProjDb, '--library-db', $LibDb)
Check 'I2 ProjT indexed against the private library' (($rp.Code -eq 0) -and (Test-Path $ProjDb)) $rp.Out
$held = @(Sql $ProjDb "SELECT path FROM files WHERE lower(path) LIKE '%\libcopy.pas' OR lower(path) LIKE '%\libcore.pas'")
Check 'I3 the project index holds LibCopy.pas (search path) and not LibCore.pas (library only)' `
  (($held.Count -eq 1) -and ([string]$held[0].path).ToLower().EndsWith('\libcopy.pas')) "held: $(($held | ForEach-Object { $_.path }) -join ',')"

function Uses {
  @(Sql $ProjDb ("SELECT f.path AS path, r.name_text AS name, r.start_line AS line, COALESCE(r.external_target, '') AS xt, " +
                 "COALESCE(r.external_kind, '') AS xk, COALESCE(s.qualified_name, '') AS sym " +
                 "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = 'type_use'"))
}
function UseAt($All, [string]$Unit, [string]$Name, [string]$Marker) {
  $m = @($All | Where-Object { ([IO.Path]::GetFileNameWithoutExtension([string]$_.path)) -eq $Unit -and $_.name -eq $Name -and [int]$_.line -eq $Lines[$Marker] })
  if ($m.Count -eq 1) { return $m[0] } return $null
}
function Show($R) { if ($null -eq $R) { return '<no such ref>' } "external_target='$($R.xt)' external_kind='$($R.xk)' symbol='$($R.sym)'" }
function Want($All, [string]$N, [string]$Unit, [string]$Name, [string]$Marker, [string]$Target) {
  $r = UseAt $All $Unit $Name $Marker
  $ok = ($null -ne $r) -and $r.xt -eq $Target -and $r.sym -eq '' -and $(if ($Target) { $r.xk -eq 'type' } else { $r.xk -eq '' })
  Check $N $ok ((Show $r) + " expected external_target '$Target', no symbol")
}
function Bound($All, [string]$N, [string]$Unit, [string]$Name, [string]$Marker, [string]$Sym) {
  $r = UseAt $All $Unit $Name $Marker
  Check $N (($null -ne $r) -and $r.sym -eq $Sym -and $r.xt -eq '') ((Show $r) + " expected symbol '$Sym', no external_target")
}
function Controls($All, [string]$Tag) {
  Bound $All "P1$Tag a visible project class wins by symbol_id (U5 TShadowed)" 'TyuUse' 'TShadowed' 'U5' 'TyuOwn.TShadowed'
  Want  $All "P2$Tag a project class the site cannot see still declines the library one (V1 TShadowed)" 'TyuUse2' 'TShadowed' 'V1' ''
  Want  $All "P3$Tag an UNSCOPED project enum value still declines (U4 TLoose)" 'TyuUse' 'TLoose' 'U4' ''
}

# ---- phase 1: LibCopy is a plain project unit (no project_copies row) ----
$u1 = Uses
Check 'I4 type_use refs read back (>= 11)' ($u1.Count -ge 11) "got $($u1.Count)"
Controls $u1 ''
Want $u1 'P4 a PROJECT unit''s implementation-section record still declines (U3 TComparer, LibCopy not a copy)' 'TyuUse' 'TComparer' 'U3' ''
Want $u1 'P5 a PROJECT unit''s class the site cannot see still declines (V2 TCopyThing, LibCopy not a copy)' 'TyuUse2' 'TCopyThing' 'V2' ''
Bound $u1 'P11 two project units declaring TDup: the one used last wins by symbol_id (U8)' 'TyuUse' 'TDup' 'U8' 'LibCopy2.TDup'
Want $u1 'X1 a SCOPED project enum value hides no bare name -> LibCore.TPlain (U2)' 'TyuUse' 'TPlain' 'U2' 'LibCore.TPlain'
Want $u1 'X2 a scoped value of a used unit hides no bare name -> LibCore.TBase (U1)' 'TyuUse' 'TBase' 'U1' 'LibCore.TBase'
Want $u1 'X3 nor in the unit that declares the value -> LibCore.TBase (LibCopy InCopy)' 'LibCopy' 'TBase' 'InCopy' 'LibCore.TBase'
Want $u1 'X9 a library type in the IMPLEMENTATION of a used unit is not visible: LibHidden used last, still LibCore.TStore (V3)' 'TyuUse2' 'TStore' 'V3' 'LibCore.TStore'

# ---- phase 2: LibCopy is a project COPY (row written by hand), resolve again ----
$rc = [Tyu1bSqlite]::Exec($SqliteDll, $ProjDb, $CopiesDdl + '; DELETE FROM project_copies; INSERT INTO project_copies ' +
  "(file_id, library_db, library_fp, symbols, copied_at_unix) SELECT id, '$($LibDb.Replace("'", "''"))', '', 'tyu1b', 0 " +
  "FROM files WHERE lower(path) LIKE '%\libcopy.pas' OR lower(path) LIKE '%\libcopy2.pas'")
$n = @(Sql $ProjDb "SELECT file_id FROM project_copies").Count
Check 'I5 project_copies rows for LibCopy.pas and LibCopy2.pas written by hand' (($rc -eq 0) -and ($n -eq 2)) "rc=$rc rows=$n"
$rx = Run @('index', '--project', $Dproj, '--db', $ProjDb, '--library-db', $LibDb, '--resolve-only')
Check 'I6 resolve pass with the copy row' ($rx.Code -eq 0) $rx.Out
$u2 = Uses
Controls $u2 ' (copy)'
Bound $u2 'P6 the copy''s visible class stays the project type stream''s (U6 TCopyThing -> LibCopy.TCopyThing)' 'TyuUse' 'TCopyThing' 'U6' 'LibCopy.TCopyThing'
Bound $u2 'P7 a site in the copy binds the copy''s own implementation record (InImpl TComparer)' 'LibCopy' 'TComparer' 'InImpl' 'LibCopy.TComparer'
$g = UseAt $u2 'TyuUse' 'TCopyGen' 'U7'
Check 'P8 a generic class of the copy never gets a library target (U7 TCopyGen<Integer>): bound by symbol or declined' `
  (($null -ne $g) -and $g.xt -eq '') (Show $g)
Bound $u2 'P12 two COPIES declaring TDup stay the project type stream''s: the one used last by symbol_id, no target (U8)' 'TyuUse' 'TDup' 'U8' 'LibCopy2.TDup'
Want $u2 'X4 a copy''s implementation-section record is not a project declaration -> LibCore.TComparer (U3)' 'TyuUse' 'TComparer' 'U3' 'LibCore.TComparer'
Want $u2 'X5 a copy''s class the site cannot see is not a project declaration -> LibCore.TCopyThing (V2)' 'TyuUse2' 'TCopyThing' 'V2' 'LibCore.TCopyThing'
Want $u2 'X6 the copy''s scoped value still hides nothing -> LibCore.TBase (U1)' 'TyuUse' 'TBase' 'U1' 'LibCore.TBase'
Want $u2 'X7 a site inside the copy (System.JSON''s shape in Loader) -> LibCore.TBase (InCopy)' 'LibCopy' 'TBase' 'InCopy' 'LibCore.TBase'
Want $u2 'X8 the scoped project value with the copy row -> LibCore.TPlain (U2)' 'TyuUse' 'TPlain' 'U2' 'LibCore.TPlain'

# ---- phase 3: the row removed again -- the stream clears its own targets ----
$rc = [Tyu1bSqlite]::Exec($SqliteDll, $ProjDb, $CopiesDdl + '; DELETE FROM project_copies')
$rz = Run @('index', '--project', $Dproj, '--db', $ProjDb, '--library-db', $LibDb, '--resolve-only')
$u3 = Uses
Check 'I7 resolve pass without the copy row' (($rc -eq 0) -and ($rz.Code -eq 0)) $rz.Out
Want $u3 'P9 without the row U3 TComparer declines again (the stream cleared its own target)' 'TyuUse' 'TComparer' 'U3' ''
Want $u3 'P10 without the row V2 TCopyThing declines again' 'TyuUse2' 'TCopyThing' 'V2' ''

Pop-Location
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v167 TYU1B: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
