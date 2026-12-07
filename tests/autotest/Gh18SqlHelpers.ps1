# Gh18SqlHelpers.ps1 -- dot-source (after SqliteHelper.ps1 + Initialize-DlSqlite). The scratch-DB probes of
# run_v1521_INCR18.ps1 and run_v153_GH18_SYMID.ps1 that used inline python; the engine's sqlite3.dll, no python.
# Scratch DB copies only. Interim PowerShell step: the end goal is a Delphi (DLTester) twin of those runners.
. (Join-Path $PSScriptRoot 'SqliteHelper.ps1')
function Get-GhScalar([string]$Db, [string]$Sql) { @(Get-DlSqliteRows $Db $Sql)[0].Values | Select-Object -First 1 }
function Get-GhRowText([string]$Db, [string]$Sql) { # one text line per row; NULL = 'NULL'
  foreach ($r in @(Get-DlSqliteRows $Db $Sql)) { (($r.Values | ForEach-Object { if ($null -eq $_) { 'NULL' } else { [string]$_ } }) -join [char]31) }
}

# INCR18 timing gate: force the named files stale (sha256 'forced', size NULL) and leave the DB in WAL mode.
# Returns the number of files forced.
function Set-GhFilesStale([string]$Db, [string[]]$Names) {
  [void](Invoke-DlSqlite $Db 'PRAGMA journal_mode=WAL')
  $hit = 0
  $hasSize = @(Get-DlSqliteRows $Db 'PRAGMA table_info(files)' | Where-Object { $_['name'] -eq 'size' }).Count -gt 0
  foreach ($n in $Names) {
    $like = "'%\" + $n.ToLowerInvariant().Replace("'", "''") + "'"
    $c = Invoke-DlSqlite $Db "UPDATE files SET sha256='forced' WHERE lower(path) LIKE $like"
    if ($c -gt 0) { $hit += $c }
    if ($hasSize) { [void](Invoke-DlSqlite $Db "UPDATE files SET size = NULL WHERE lower(path) LIKE $like") }
  }
  [void](Invoke-DlSqlite $Db "INSERT OR REPLACE INTO schema_meta(key, value) VALUES ('perf_warmup', '1')")
  [void](Invoke-DlSqlite $Db "DELETE FROM schema_meta WHERE key = 'perf_warmup'")
  [void](Invoke-DlSqlite $Db 'PRAGMA wal_checkpoint(TRUNCATE)')
  $hit
}

# GH18 id stability of one file between two DBs, by identity key (kind, lower qname, signature, occurrence).
function Get-GhKeyedIds([string]$Db, [string]$Suffix) {
  $esc = $Suffix.ToLowerInvariant().Replace("'", "''")
  $rows = @(Get-DlSqliteRows $Db ("select s.id as id, s.kind as kind, lower(s.qualified_name) as q, coalesce(s.signature,'') as sg from symbols s join files f on f.id = s.file_id where lower(f.path) like '%$esc' order by s.id"))
  $occ = @{}; $out = @{}
  foreach ($r in $rows) {
    $sg = if ($r['kind'] -eq 'property') { '' } else { $r['sg'] }
    $t = "$($r['kind'])`t$($r['q'])`t$sg"
    $n = 0; if ($occ.ContainsKey($t)) { $n = $occ[$t] }
    $occ[$t] = $n + 1
    $out["$t`t$n"] = [long]$r['id']
  }
  , $out
}
function Get-GhIdKeepText([string]$DbA, [string]$DbB, [string]$Suffix) {
  $ka = Get-GhKeyedIds $DbA $Suffix; $kb = Get-GhKeyedIds $DbB $Suffix
  $same = 0; $both = 0
  foreach ($k in $ka.Keys) { if ($kb.ContainsKey($k)) { $both++; if ($kb[$k] -eq $ka[$k]) { $same++ } } }
  "kept=$same both=$both base=$($ka.Count) after=$($kb.Count)"
}

# GH18 R5: arm / disarm a trigger that aborts the insert of a ref named Boom; show = a digest of the
# rows the rolled-back transaction must have left untouched.
function Set-GhBoomTrigger([string]$Db, [bool]$Armed) {
  if ($Armed) { [void](Invoke-DlSqlite $Db "create trigger symid_boom before insert on refs when new.name_text = 'Boom' begin select raise(abort, 'symid r5 boom'); end") }
  else { [void](Invoke-DlSqlite $Db 'drop trigger symid_boom') }
}
function Get-GhR5Show([string]$Db) {
  $out = @()
  $out += Get-GhRowText $Db "select s.* from symbols s join files f on f.id = s.file_id where lower(f.path) like '%uchain.pas' order by s.id"
  $out += Get-GhRowText $Db "select r.* from refs r join files f on f.id = r.file_id where lower(f.path) like '%uchainuse.pas' order by r.id"
  $out += Get-GhRowText $Db "select e.* from call_edges e join refs r on r.id = e.ref_id join files f on f.id = r.file_id where lower(f.path) like '%uchainuse.pas' order by e.ref_id"
  $md5 = [BitConverter]::ToString([Security.Cryptography.MD5]::HashData([Text.Encoding]::UTF8.GetBytes(($out -join "`n")))).Replace('-', '').ToLowerInvariant()
  $fk = @(Get-DlSqliteRows $Db 'pragma foreign_key_check').Count
  "rows=$(@($out).Count) md5=$md5 fk=$fk"
}

# GH18 R3: the highest symbol id ("<id> <qname>"), and what that id names / how many stale rows point at it.
function Get-GhTopSymbol([string]$Db) { $r = @(Get-DlSqliteRows $Db 'select id, qualified_name from symbols order by id desc limit 1')[0]; "$($r['id']) $($r['qualified_name'])" }
function Get-GhIdState([string]$Db, [long]$Id) {
  $q = @(Get-DlSqliteRows $Db "select qualified_name from symbols where id = $Id")
  $n = 0
  $n += [long](Get-GhScalar $Db "select count(*) from refs x join refs r on r.id = x.id join files f on f.id = r.file_id where x.symbol_id = $Id and lower(f.path) like '%uzcall.pas'")
  $n += [long](Get-GhScalar $Db "select count(*) from call_edges x join refs r on r.id = x.ref_id join files f on f.id = r.file_id where x.target_symbol_id = $Id and lower(f.path) like '%uzcall.pas'")
  if (@(Get-DlSqliteRows $Db "select 1 from sqlite_master where name = 'orm_links'").Count -gt 0) {
    $n += [long](Get-GhScalar $Db "select count(*) from orm_links where delphi_symbol_id = $Id or sql_symbol_id = $Id")
  }
  $n += [long](Get-GhScalar $Db "select count(*) from type_ancestors where ancestor_symbol_id = $Id")
  $name = if ($q.Count -gt 0) { $q[0]['qualified_name'] } else { '-' }
  "now=$name stale=$n"
}
