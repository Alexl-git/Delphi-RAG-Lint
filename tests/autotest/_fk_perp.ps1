# _fk_perp.ps1 -- the second writer for DLTester DLT.T4cs3.IndexTwoWritersFk (NOT a run_* runner).
# Replaces _fk_perp.py (no python); goes through the engine's sqlite3.dll via SqliteHelper.ps1.
#
# Simulates what TSQLiteSymbolStore.OpenFileTx does to one file on a per-file reindex: inside ONE
# transaction DELETE the file's symbols (FK cascade takes call_edges, SET NULL on refs.symbol_id) and
# re-insert them with NEW ids. A bump row inserted first keeps the re-inserted block from being the
# max rowid, because SQLite re-issues the same ids to a block that held the max (symbols.id has no
# AUTOINCREMENT) and no race would exist.
#
# Modes (scratch DBs only):
#   -MinId                 prints the smallest symbols.id of that file and exits.
#   -HoldMs N              one transaction (BEGIN IMMEDIATE .. sleep N ms .. COMMIT); appends READY
#                          to -OutFile once the lock is held, then COMMITTED.
#   -Loop -PeriodMs N -Seconds S   repeated commits; appends DONE commits=<n> to -OutFile.
# -OutFile is a FILE, not stdout: a redirected child stdout is not readable by the poller until exit.
# Exit 2 when the file suffix is not in `files`.
param(
  [Parameter(Mandatory)][string]$DbFile,
  [Parameter(Mandatory)][string]$Suffix,
  [Parameter(Mandatory)][string]$SqliteDll,
  [switch]$MinId,
  [int]$HoldMs = 0,
  [switch]$Loop,
  [int]$PeriodMs = 10,
  [int]$Seconds = 10,
  [string]$OutFile = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'SqliteHelper.ps1')
Initialize-DlSqlite -Dll $SqliteDll
function Emit([string]$s) { if ($OutFile) { [IO.File]::AppendAllText($OutFile, $s + [Environment]::NewLine) } else { Write-Output $s } }
function Lit($v) {
  if ($null -eq $v) { return 'NULL' }
  if ($v -is [string]) { return "'" + $v.Replace("'", "''") + "'" }
  return [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0}', $v)
}
$esc = $Suffix.Replace("'", "''")
$f = @(Get-DlSqliteRows $DbFile "SELECT id FROM files WHERE path LIKE '%$esc' ESCAPE '|'")
if ($f.Count -eq 0) { Emit "no files row for $Suffix"; exit 2 }
$fid = [long]$f[0]['id']
if ($MinId) { Emit ([string]@(Get-DlSqliteRows $DbFile "SELECT min(id) AS m FROM symbols WHERE file_id = $fid")[0]['m']); exit 0 }
$h = [DlPyConvSqlite]::Open($DbFile)
if ($h -eq 0) { Emit 'open failed'; exit 3 }
function Move-Symbols([long]$bumpFid, [string[]]$cols) {
  $sel = 'SELECT id, parent_id, ' + ($cols -join ', ') + " FROM symbols WHERE file_id = $fid ORDER BY id"
  $rows = [DlPyConvSqlite]::QueryOn($h, $sel)
  [void][DlPyConvSqlite]::ExecOn($h, "INSERT INTO symbols(file_id, kind, name, qualified_name, start_line, start_col, end_line, end_col) VALUES ($bumpFid, 'local_var', 'zz_bump', 'zz_bump', 1, 1, 1, 1)")
  $bumpId = [DlPyConvSqlite]::LastRowId($h)
  [void][DlPyConvSqlite]::ExecOn($h, "DELETE FROM symbols WHERE file_id = $fid")
  $remap = @{}
  $colList = $cols -join ', '
  for ($i = 1; $i -lt $rows.Count; $i++) {
    $r = $rows[$i]
    $np = $null
    if ($null -ne $r[1]) { $np = if ($remap.ContainsKey([long]$r[1])) { $remap[[long]$r[1]] } else { $r[1] } }
    $vals = (@(Lit $np) + @(for ($c = 2; $c -lt $r.Count; $c++) { Lit $r[$c] })) -join ', '
    [void][DlPyConvSqlite]::ExecOn($h, "INSERT INTO symbols(parent_id, $colList) VALUES ($vals)")
    $remap[[long]$r[0]] = [DlPyConvSqlite]::LastRowId($h)
  }
  [void][DlPyConvSqlite]::ExecOn($h, "DELETE FROM symbols WHERE id = $bumpId")
}
try {
  [void][DlPyConvSqlite]::ExecOn($h, 'PRAGMA foreign_keys = ON')
  [void][DlPyConvSqlite]::ExecOn($h, 'PRAGMA busy_timeout = 5000')
  $other = @(Get-DlSqliteRowsOn $h "SELECT id FROM files WHERE id <> $fid LIMIT 1")
  $bump = [long]$other[0]['id']
  $cols = @(Get-DlSqliteRowsOn $h 'PRAGMA table_info(symbols)' | Where-Object { $_['name'] -notin 'id', 'parent_id' } | ForEach-Object { [string]$_['name'] })
  if ($HoldMs -gt 0) {
    if ([DlPyConvSqlite]::ExecOn($h, 'BEGIN IMMEDIATE') -ne 0) { Emit 'begin failed'; exit 3 }
    Move-Symbols $bump $cols
    Emit 'READY'
    Start-Sleep -Milliseconds $HoldMs
    [void][DlPyConvSqlite]::ExecOn($h, 'COMMIT')
    Emit 'COMMITTED'
    exit 0
  }
  $tEnd = [DateTime]::UtcNow.AddSeconds($Seconds)
  $n = 0
  while ([DateTime]::UtcNow -lt $tEnd) {
    if ([DlPyConvSqlite]::ExecOn($h, 'BEGIN IMMEDIATE') -eq 0) {
      Move-Symbols $bump $cols
      if ([DlPyConvSqlite]::ExecOn($h, 'COMMIT') -eq 0) { $n++ } else { [void][DlPyConvSqlite]::ExecOn($h, 'ROLLBACK') }
    }
    Start-Sleep -Milliseconds $PeriodMs
  }
  Emit "DONE commits=$n"
} finally { [DlPyConvSqlite]::Close($h) }
