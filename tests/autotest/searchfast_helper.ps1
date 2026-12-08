# searchfast_helper.ps1 -- dot-source. Reads / prepares a scratch drag-lint index for
# run_v154_SEARCHFAST.ps1 (replaces searchfast_helper.py; the engine's own sqlite3.dll through
# SqliteHelper.ps1, no python). Scratch DBs only.
#   Invoke-SearchFastHelper -Verb <verb> -DbFile <db>
#     dump       one line: row count, MATCH counts, trigger count, FTS5 integrity, hash of the search rows
#     plan       the query plan of the statement FTS5 runs to drop a merged segment
#     stat       the recorded row counts of the FTS5 data tables
#     poison     record 2 rows for them, as an ANALYZE of an empty database does
#     counts     rows in symbol_search, in the FTS5 docsize table, and procedures
#     changerow  change one search row (control)
#     unindexed  delete one search row behind the FTS5 index's back (control)
. (Join-Path $PSScriptRoot 'SqliteHelper.ps1')
$script:SfData = "('string_fts_data', 'symbol_search_fts_data')"
function Get-SfScalar([string]$DbFile, [string]$Sql) { @(Get-DlSqliteRows $DbFile $Sql)[0].Values | Select-Object -First 1 }
function Invoke-SearchFastHelper([Parameter(Mandatory)][string]$Verb, [Parameter(Mandatory)][string]$DbFile) {
  switch ($Verb) {
    'dump' {
      $rows = @(Get-DlSqliteRows $DbFile ('SELECT f.path AS a, s.start_line AS b, s.kind AS c, s.name AS d, x.tokens AS e, x.summary AS f, x.remarks AS g ' +
        'FROM symbol_search x JOIN symbols s ON s.id = x.symbol_id JOIN files f ON f.id = s.file_id ORDER BY 1, 2, 3, 4, 5'))
      $sb = New-Object System.Text.StringBuilder
      foreach ($r in $rows) { [void]$sb.Append((($r.Values | ForEach-Object { if ($null -eq $_) { 'NULL' } else { [string]$_ } }) -join [char]31)).Append([char]30) }
      $sha = [BitConverter]::ToString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($sb.ToString()))).Replace('-', '').ToLowerInvariant().Substring(0, 16)
      $hits = foreach ($w in 'lantern', 'handle', 'handlerow2step7', 'pelican') { Get-SfScalar $DbFile "SELECT count(*) FROM symbol_search_fts WHERE symbol_search_fts MATCH '$w'" }
      $trg = Get-SfScalar $DbFile "SELECT count(*) FROM sqlite_master WHERE type = 'trigger' AND name LIKE 'symbol_search%'"
      $fts = if ((Invoke-DlSqlite $DbFile "INSERT INTO symbol_search_fts(symbol_search_fts, rank) VALUES ('integrity-check', 1)") -ge 0) { 'intact' } else { 'BROKEN' }
      return ('rows={0} hits=[{1}] triggers={2} fts={3} sha={4}' -f $rows.Count, ($hits -join ', '), $trg, $fts, $sha)
    }
    'plan' { return [string]@(Get-DlSqliteRows $DbFile 'EXPLAIN QUERY PLAN DELETE FROM symbol_search_fts_data WHERE id>=1 AND id<=2')[0]['detail'] }
    'stat' { return ((Get-DlSqliteRows $DbFile ("SELECT tbl, stat FROM sqlite_stat1 WHERE idx IS NULL AND tbl IN $script:SfData ORDER BY 1") | ForEach-Object { '{0}={1}' -f $_['tbl'], $_['stat'] }) -join ' ') }
    'poison' {
      [void](Invoke-DlSqlite $DbFile "DELETE FROM sqlite_stat1 WHERE idx IS NULL AND tbl IN $script:SfData")
      [void](Invoke-DlSqlite $DbFile "INSERT INTO sqlite_stat1(tbl, idx, stat) VALUES ('string_fts_data', NULL, '2'), ('symbol_search_fts_data', NULL, '2')")
      return ''
    }
    'counts' { return ('{0} {1} {2}' -f (Get-SfScalar $DbFile 'SELECT count(*) FROM symbol_search'), (Get-SfScalar $DbFile 'SELECT count(*) FROM symbol_search_fts_docsize'), (Get-SfScalar $DbFile "SELECT count(*) FROM symbols WHERE kind = 'procedure'")) }
    'changerow' { [void](Invoke-DlSqlite $DbFile "UPDATE symbol_search SET tokens = tokens || ' zebra' WHERE symbol_id = (SELECT max(symbol_id) FROM symbol_search)"); return '' }
    'unindexed' {
      [void](Invoke-DlSqlite $DbFile 'DROP TRIGGER symbol_search_ad')
      [void](Invoke-DlSqlite $DbFile 'DELETE FROM symbol_search WHERE symbol_id = (SELECT max(symbol_id) FROM symbol_search)')
      return ''
    }
    default { throw "unknown verb $Verb" }
  }
}
