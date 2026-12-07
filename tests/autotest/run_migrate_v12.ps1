# drag-lint schema-migration regression test (v0.83.1).
#
# A pre-v13 index (refs table WITHOUT enclosing_symbol_id) must migrate
# transparently on the next drag-lint run. Regression: the core SCHEMA_DDL
# loop contained 'CREATE INDEX idx_refs_enclosing ON refs(enclosing_symbol_id)'
# which ran BEFORE the v13 ALTER TABLE retrofit, so every command that calls
# Migrate on an old DB died with "no such column: enclosing_symbol_id"
# (seen in the wild via the IDE forms-csv menu on a v12 per-project DB).
#
# Usage: pwsh -File tests/autotest/run_migrate_v12.ps1 [-Exe <path>]
[CmdletBinding()]
param(
    [string] $Exe = '',
    [string] $FixtureDir = '',
    [string] $WorkDir = "$env:TEMP\drag-lint-migrate-v12-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
if (-not $FixtureDir) { $FixtureDir = "$PSScriptRoot\..\fixtures\formsmap" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
    $status = if ($Ok) {'PASS'} else {'FAIL'}
    $color  = if ($Ok) {'Green'} else {'Red'}
    Write-Host ("  [{0}] {1} {2}" -f $status, $Name, $Detail) -ForegroundColor $color
    if (-not $Ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir }
New-Item -ItemType Directory $WorkDir | Out-Null
$db = "$WorkDir\v12.sqlite"

# --- build a minimal v12-shaped DB: refs WITHOUT enclosing_symbol_id ---
. (Join-Path $PSScriptRoot '..\DlSqlite.ps1'); Import-DlSqlite -Dll (Join-Path (Split-Path -Parent $Exe) 'sqlite3.dll')
$v12Sql = @'
CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
INSERT INTO schema_meta(key, value) VALUES ('schema_version', '12');
CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE,
  mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL,
  parsed_at INTEGER NOT NULL, language TEXT NOT NULL);
CREATE TABLE symbols (id INTEGER PRIMARY KEY,
  file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
  parent_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE,
  kind TEXT NOT NULL, name TEXT NOT NULL, qualified_name TEXT NOT NULL,
  signature TEXT, modifiers TEXT, section TEXT, heritage TEXT,
  is_virtual INTEGER, start_line INTEGER NOT NULL, start_col INTEGER NOT NULL,
  end_line INTEGER NOT NULL, end_col INTEGER NOT NULL,
  impl_start_line INTEGER, impl_end_line INTEGER);
CREATE TABLE refs (id INTEGER PRIMARY KEY,
  symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL,
  file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
  kind TEXT NOT NULL, name_text TEXT NOT NULL,
  start_line INTEGER NOT NULL, start_col INTEGER NOT NULL,
  end_line INTEGER NOT NULL, end_col INTEGER NOT NULL);
'@
function New-V12Db([string]$Path) {
  [IO.File]::WriteAllBytes($Path, [byte[]]@())   # a zero-byte file is a valid empty SQLite DB (DlSqlite opens read-write, no CREATE)
  return [DlSqlite]::Exec($Path, $v12Sql)
}
$mkRc = New-V12Db $db
Check 'v12 fixture DB created' (($mkRc -eq 0) -and (Test-Path $db))

# --- 1. index into the old DB must migrate + succeed (self-heal path) ---
$idxOut = & { $ErrorActionPreference = 'Continue'; & $Exe index $FixtureDir --db $db 2>&1 | ForEach-Object { "$_" } }
Check 'index onto v12 db exits 0' ($LASTEXITCODE -eq 0) (($idxOut | Select-Object -Last 1))

# --- 2. column must now exist, schema stamped v13+ ---
$cols = @([DlSqlite]::Query($db, 'PRAGMA table_info(refs)') | ForEach-Object { $_[1] })
$ver  = [DlSqlite]::Scalar($db, "SELECT value FROM schema_meta WHERE key='schema_version'")
$idx  = [DlSqlite]::Scalar($db, "SELECT name FROM sqlite_master WHERE name='idx_refs_enclosing'")
$state = @([string]($cols -contains 'enclosing_symbol_id'), [string]([int]$ver -ge 13), [string]($null -ne $idx))
Check 'refs.enclosing_symbol_id added'  ($state[0] -eq 'True')
Check 'schema_version stamped >= 13'    ($state[1] -eq 'True')
Check 'idx_refs_enclosing created'      ($state[2] -eq 'True')

# --- 3. forms-csv against the migrated DB must succeed (user scenario) ---
$out = "$WorkDir\forms.csv"
& { $ErrorActionPreference = 'Continue'; & $Exe forms-csv --project "$FixtureDir\Demo.dproj" --db $db --out $out 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'forms-csv exits 0' ($LASTEXITCODE -eq 0)
Check 'csv exists' (Test-Path $out)

# --- 4. forms-csv alone on a FRESH v12 db (no prior index) ---
# Until 150 a READER opened a v12 index through Migrate. 150 SC (spec
# docs\superpowers\specs\2026-11-09-schema-read-compat.md, option C) made readers open only
# SCHEMA_READ_MIN (23)..SCHEMA_VERSION and refuse anything older with a NAMED reason; only
# writers (step 2 above) still migrate. forms-csv is a reader, so the contract is now: exit
# non-zero with the "re-index it" reason -- and never the original "no such column" death.
# FAILS on the 1.49.0-alpha base (it migrates and exits 0).
$db2 = "$WorkDir\v12b.sqlite"
[void](New-V12Db $db2)
$fc2 = (& { $ErrorActionPreference = 'Continue'; & $Exe forms-csv --project "$FixtureDir\Demo.dproj" --db $db2 --out "$WorkDir\forms2.csv" 2>&1 | ForEach-Object { "$_" } } | Out-String)
$fc2Exit = $LASTEXITCODE
Check 'forms-csv directly on v12 db is refused (exit <> 0)' ($fc2Exit -ne 0) "exit=$fc2Exit"
Check 'forms-csv directly on v12 db names the reason (older than this engine reads; re-index it)' ($fc2 -match 'v12 is older than this engine reads' -and $fc2 -match 're-index it') $fc2.Trim()
Check 'forms-csv directly on v12 db never dies on the old column (no such column)' ($fc2 -notmatch 'no such column') $fc2.Trim()

Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @("$env:TEMP\drag-lint-migrate-v12-$PID")) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
