# _fk_perp_hold.ps1 -- PowerShell stand-in for `_fk_perp.py <db> <suffix> --hold-ms N` (hold mode only).
# Holds ONE write transaction (BEGIN IMMEDIATE) on a scratch DB for HoldMs, appends READY to OutFile (a file, not stdout: a redirected child stdout is not readable by the poller until exit) once the
# lock is held, then COMMITTED. The transaction inserts and deletes one scratch symbols row, so the
# DB is unchanged afterwards. Exit 2 when the file suffix is not in `files`. Scratch DBs only.
param(
  [Parameter(Mandatory)][string]$DbFile,
  [Parameter(Mandatory)][string]$Suffix,
  [Parameter(Mandatory)][int]$HoldMs,
  [Parameter(Mandatory)][string]$SqliteDll,
  [Parameter(Mandatory)][string]$OutFile
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'SqliteHelper.ps1')
Initialize-DlSqlite -Dll $SqliteDll
$esc = $Suffix.Replace("'", "''")
$f = @(Get-DlSqliteRows $DbFile "SELECT id FROM files WHERE path LIKE '%$esc' ESCAPE '|'")
if ($f.Count -eq 0) { [IO.File]::AppendAllText($OutFile, "no files row for $Suffix");  exit 2 }
$fid = $f[0]['id']
$h = [DlPyConvSqlite]::Open($DbFile)
if ($h -eq 0) { [IO.File]::AppendAllText($OutFile, 'open failed');  exit 3 }
try {
  [void][DlPyConvSqlite]::ExecOn($h, 'PRAGMA busy_timeout = 5000')
  if ([DlPyConvSqlite]::ExecOn($h, 'BEGIN IMMEDIATE') -ne 0) { [IO.File]::AppendAllText($OutFile, 'begin failed');  exit 3 }
  $rc = [DlPyConvSqlite]::ExecOn($h, "INSERT INTO symbols(file_id, kind, name, qualified_name, start_line, start_col, end_line, end_col) VALUES ($fid, 'local_var', 'zz_bump', 'zz_bump', 1, 1, 1, 1); DELETE FROM symbols WHERE name = 'zz_bump' AND file_id = $fid")
  if ($rc -ne 0) { [IO.File]::AppendAllText($OutFile, "write failed rc=$rc");  exit 3 }
  [IO.File]::AppendAllText($OutFile, 'READY' + [Environment]::NewLine)
  Start-Sleep -Milliseconds $HoldMs
  [void][DlPyConvSqlite]::ExecOn($h, 'COMMIT')
  [IO.File]::AppendAllText($OutFile, 'COMMITTED' + [Environment]::NewLine)
} finally { [DlPyConvSqlite]::Close($h) }
