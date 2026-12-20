# concept_search_drop_tables.ps1 -- drop the concept-search tables + triggers from a drag-lint index DB.
# Used by DLTester DLT.T2c1.ConceptSearch to simulate an index built before the feature existed (replaces
# concept_search_drop_tables.py; goes through the engine's sqlite3.dll, no python).
# Usage: pwsh -File concept_search_drop_tables.ps1 -DbFile <db> -SqliteDll <sqlite3.dll>
# Prints DROPPED triggers=<n> left=<names> on success; exit 1 if anything concept-search remains,
# exit 2 if there was nothing to drop (a drop of nothing would make the degrade check vacuous).
param(
  [Parameter(Mandatory)][string]$DbFile,
  [Parameter(Mandatory)][string]$SqliteDll
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'SqliteHelper.ps1')
Initialize-DlSqlite -Dll $SqliteDll
$had = [int]@(Get-DlSqliteRows $DbFile "SELECT count(*) AS n FROM sqlite_master WHERE name='symbol_search_fts'")[0]['n']
if (-not $had) { Write-Output 'NOTHING-TO-DROP: symbol_search_fts absent before the drop'; exit 2 }
$names = @(Get-DlSqliteRows $DbFile "SELECT name FROM sqlite_master WHERE type='trigger' AND name LIKE 'symbol_search%'" | ForEach-Object { $_['name'] })
foreach ($n in $names) { [void](Invoke-DlSqlite $DbFile ('DROP TRIGGER IF EXISTS "' + $n + '"')) }
[void](Invoke-DlSqlite $DbFile 'DROP TABLE IF EXISTS symbol_search_fts')
[void](Invoke-DlSqlite $DbFile 'DROP TABLE IF EXISTS symbol_search')
$left = @(Get-DlSqliteRows $DbFile "SELECT name FROM sqlite_master WHERE name LIKE 'symbol_search%'" | ForEach-Object { $_['name'] })
Write-Output ('DROPPED triggers={0} left={1}' -f $names.Count, ($left -join ','))
if ($left.Count -gt 0) { exit 1 } else { exit 0 }
