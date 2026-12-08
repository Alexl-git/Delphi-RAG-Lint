# fixture_rows.ps1 -- hand-populated data_flows rows for the taint fixture (lane T2, 2026-10-27).
# Replaces fixture_rows.py (no python; the engine's sqlite3.dll through tests\autotest\SqliteHelper.ps1).
#
# The rows T1's extractor is specified to emit for tests\lint-project\taint\*.pas
# (plan docs\superpowers\plans\2026-10-27-taint-interprocedural-plan.md section 2),
# keyed by REAL ids and REAL ref positions of an index of this folder. Used by
# tests\autotest\run_taint_rules.ps1 -Mode fixture until T1 is merged; a real T1
# index of the same folder must give a SUPERSET of these rows (-Mode real).
#
# usage: pwsh -NoProfile -File fixture_rows.ps1 -DbFile <db.sqlite> -FixtureDir <dir> [-Which taint|minirtl|uselib] -SqliteDll <sqlite3.dll>
# (minirtl / uselib are tests\lint-project\taint-lib\lib and \proj, for run_taint_library.ps1)
# Prints the number of rows inserted; a missing anchor / routine / file throws (exit 1). Scratch DBs only.
# Positions: every site is named by an ANCHOR (a substring unique to one line of the unit) plus the
# ref's name_text on that line; the column is the ref's own start_col, so the rows join refs exactly
# as the contract requires.
param(
  [Parameter(Mandatory)][string]$DbFile,
  [Parameter(Mandatory)][string]$FixtureDir,
  [ValidateSet('taint', 'minirtl', 'uselib')][string]$Which = 'taint',
  [Parameter(Mandatory)][string]$SqliteDll
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\autotest\SqliteHelper.ps1')
Initialize-DlSqlite -Dll $SqliteDll

# unit | routine qname | dst_kind | dst anchor | dst_name | dst_index | dst_receiver |
# src_kind | src_index | src anchor | src_name | via_local | cond
$ROWS = @'
uInput|uInput.ReadArg|result|Result := Trim|Result|-1||ref|-1|Result := Trim|Trim|0|0
uInput|uInput.ReadArg|arg|Result := Trim|Trim|0||ref|-1|Result := Trim|ParamStr|0|0
uInput|uInput.TfrmInput.btnRunClick|arg|RunQuery(S)|RunQuery|0||ref|-1|S := Edit1.Text|Text|1|0
uDal|uDal.DoExec|arg|GConn.ExecSQL(ASql)|ExecSQL|0|GConn|param|0||ASql|0|0
uDal|uDal.RunQuery|arg|DoExec('select|DoExec|0||param|0||AName|0|0
uDal|uDal.RunArg|arg|D.Exec(|Exec|0|D|ref|-1|D.Exec(|ReadArg|0|0
uDal2|uDal2.TDal2.Exec|write|Q.SQL.Text := ASql|Text|-1|Q.SQL|param|0||ASql|0|0
uSafe|uSafe.Helper|arg|GConn.ExecSQL(A)|ExecSQL|0|GConn|param|0||A|0|0
uSafe|uSafe.SafeQuoted|arg|QuotedStr(ParamStr|ExecSQL|0|GConn|ref|-1|QuotedStr(ParamStr|QuotedStr|0|0
uSafe|uSafe.SafeQuoted|arg|QuotedStr(ParamStr|QuotedStr|0||ref|-1|QuotedStr(ParamStr|ParamStr|0|0
uSafe|uSafe.SafeParam|write|ParamByName('N').AsString|AsString|-1|Q.ParamByName('N')|ref|-1|ParamByName('N').AsString|ParamStr|0|0
uSafe|uSafe.SafeInt|arg|StrToInt(ParamStr|ExecSQL|0|GConn|ref|-1|StrToInt(ParamStr|Format|0|0
uSafe|uSafe.SafeInt|arg|StrToInt(ParamStr|Format|1||ref|-1|StrToInt(ParamStr|StrToInt|0|0
uSafe|uSafe.SafeInt|arg|StrToInt(ParamStr|StrToInt|0||ref|-1|StrToInt(ParamStr|ParamStr|0|0
uSafe|uSafe.SafeNonSource|arg|Helper(GetConfigName)|Helper|0||ref|-1|Helper(GetConfigName)|GetConfigName|0|0
uCycle|uCycle.CycA|result|Result := S|Result|-1||param|0||S|0|1
uCycle|uCycle.CycA|result|Result := CycB|Result|-1||ref|-1|Result := CycB|CycB|0|1
uCycle|uCycle.CycA|arg|Result := CycB|CycB|0||param|0||S|0|0
uCycle|uCycle.CycB|result|Result := CycA|Result|-1||ref|-1|Result := CycA|CycA|0|0
uCycle|uCycle.CycB|arg|Result := CycA|CycA|0||param|0||S|0|0
uCycle|uCycle.RunCycle|arg|GConn.ExecSQL(CycA|ExecSQL|0|GConn|ref|-1|GConn.ExecSQL(CycA|CycA|0|0
uCycle|uCycle.RunCycle|arg|GConn.ExecSQL(CycA|CycA|0||ref|-1|GConn.ExecSQL(CycA|ParamStr|0|0
uWeak|uWeak.TfrmWeak.Go|arg|edtName.Text|ExecSQL|0|GConn|ref|-1|edtName.Text|Text|0|0
uField|uField.TCfg.Load|field|FSql := ParamStr(2)|FSql|-1||ref|-1|FSql := ParamStr(2)|ParamStr|0|0
uField|uField.TCfg.Run|arg|GConn.ExecSQL(FSql)|ExecSQL|0|GConn|field|-1||FSql|0|0
uField|uField.TCfg2.Run2|arg|'select ' + FSql|ExecSQL|0|GConn|field|-1||FSql|0|0
uFieldUp|uFieldUp.TBase.Exec|arg|GConn.ExecSQL(FCmd)|ExecSQL|0|GConn|field|-1||FCmd|0|0
uFieldUp|uFieldUp.TChild.Load|write|FCmd := ParamStr(4)|FCmd|-1||ref|-1|FCmd := ParamStr(4)|ParamStr|0|0
uGlobal|uGlobal.InitPath|global|GPath := GetEnv|GPath|-1||ref|-1|GPath := GetEnv|GetEnvironmentVariable|0|0
uGlobal|uGlobal.DelPath|arg|DeleteFile(GPath)|DeleteFile|0||global|-1||GPath|0|0
uGlobal|uGlobal.DelPath|arg|Create(ExtractFileName|Create|0|TFileStream|ref|-1|Create(ExtractFileName|ExtractFileName|0|0
uGlobal|uGlobal.DelPath|arg|Create(ExtractFileName|ExtractFileName|0||ref|-1|Create(ExtractFileName|GetEnvironmentVariable|0|0
uGlobal|uGlobal.DelPath|arg|TFileStream.Create(GetEnv|Create|0|TFileStream|ref|-1|TFileStream.Create(GetEnv|GetEnvironmentVariable|0|0
uGlobal|uGlobal.DelPath|arg|TFileStream.Create(ParamStr|Create|0|TFileStream|ref|-1|TFileStream.Create(ParamStr|ParamStr|0|0
uGlobal|uGlobal.DelPath|arg|Create(ExpandFileName|Create|0|TFileStream|ref|-1|Create(ExpandFileName|ExpandFileName|0|0
uGlobal|uGlobal.DelPath|arg|Create(ExpandFileName|ExpandFileName|0||ref|-1|Create(ExpandFileName|ParamStr|0|0
uOut|uOut.GetName|outparam|S := ParamStr(1)|S|0||ref|-1|S := ParamStr(1)|ParamStr|0|0
uOut|uOut.UseOut|arg|WinExec(|WinExec|0||argout|0|GetName(N)|GetName|1|0
uList|uList.UseList|arg|L.Add(ParamStr(1))|Add|0|L|ref|-1|L.Add(ParamStr(1))|ParamStr|0|0
uList|uList.UseList|arg|ExecSQL(L.Text)|ExecSQL|0|GConn|ref|-1|L.Add(ParamStr(1))|ParamStr|1|0
uList|uList.UseList|arg|Q.SQL.Add(ParamStr(2))|Add|0|Q.SQL|ref|-1|Q.SQL.Add(ParamStr(2))|ParamStr|0|0
uShellEx|uShellEx.Launch|arg|ShellExecuteEx(@Info)|ShellExecuteEx|0||ref|-1|PChar(ParamStr(1))|ParamStr|1|0
uLambda|uLambda.RunLambda|arg|GConn.ExecSQL(S)|ExecSQL|0|GConn|ref|-1|S := ParamStr(1)|ParamStr|1|0
uCmd|uCmd.RunCmd|arg|CreateProcess(nil|CreateProcess|1||param|0||ACmd|0|0
uCmd|uCmd.RunCmdFromArg|arg|RunCmd(ParamStr(1))|RunCmd|0||ref|-1|RunCmd(ParamStr(1))|ParamStr|0|0
uSelf|uSelf.SpawnSelf|arg|CreateProcess(nil|CreateProcess|1||param|0||ACmd|0|0
uSelf|uSelf.RunSelf|arg|SpawnSelf(ParamStr(0)|SpawnSelf|0||ref|-1|SpawnSelf(ParamStr(0)|ParamStr|0|0
uSelf|uSelf.RunArgOne|arg|SpawnSelf(ParamStr( 1|SpawnSelf|0||ref|-1|SpawnSelf(ParamStr( 1|ParamStr|0|0
uSelf|uSelf.CacheKnown|arg|('LocalAppData')|DeleteFile|0||ref|-1|('LocalAppData')|GetEnvironmentVariable|0|0
uSelf|uSelf.CacheCustom|arg|('MY_CACHE')|DeleteFile|0||ref|-1|('MY_CACHE')|GetEnvironmentVariable|0|0
'@

# tests\lint-project\taint-lib\lib -- the mini library (indexed into a temp LIBRARY db)
$MINIRTL_ROWS = @'
uMiniRtl|uMiniRtl.MyTrim|result|Result := S;|Result|-1||param|0||S|0|0
uMiniRtl|uMiniRtl.MyQuote|result|Result := ''''|Result|-1||param|0||S|0|0
uMiniRtl|uMiniRtl.GetLine|outparam|S := ParamStr(1)|S|0||ref|-1|S := ParamStr(1)|ParamStr|0|0
'@

# tests\lint-project\taint-lib\proj -- the project that calls it
$USELIB_ROWS = @'
uUseLib|uUseLib.ViaTrim|arg|MyTrim(ParamStr(1))|ExecSQL|0|GDb|ref|-1|MyTrim(ParamStr(1))|MyTrim|0|0
uUseLib|uUseLib.ViaTrim|arg|MyTrim(ParamStr(1))|MyTrim|0||ref|-1|MyTrim(ParamStr(1))|ParamStr|0|0
uUseLib|uUseLib.ViaQuote|arg|MyQuote(ParamStr(1))|ExecSQL|0|GDb|ref|-1|MyQuote(ParamStr(1))|MyQuote|0|0
uUseLib|uUseLib.ViaQuote|arg|MyQuote(ParamStr(1))|MyQuote|0||ref|-1|MyQuote(ParamStr(1))|ParamStr|0|0
uUseLib|uUseLib.ViaLine|arg|GDb.ExecSQL(S)|ExecSQL|0|GDb|argout|0|GetLine(S)|GetLine|1|0
'@

function Q([string]$s) { "'" + $s.Replace("'", "''") + "'" }
function N($v) { if ($null -eq $v) { 'NULL' } else { [string]$v } }
function Get-AnchorLine([string[]]$Lines, [string]$Anchor, [string]$Unit) {
  $hits = @(for ($i = 0; $i -lt $Lines.Count; $i++) { if ($Lines[$i].Contains($Anchor)) { $i + 1 } })
  if ($hits.Count -ne 1) { throw "anchor '$Anchor' in $Unit matches $($hits.Count) lines" }
  $hits[0]
}
function Get-RefCol([long]$FileId, [int]$Line, [string]$Name, $Fallback) {
  $r = @(Get-DlSqliteRows $DbFile ("SELECT MIN(start_col) AS c FROM refs WHERE file_id = $FileId AND start_line = $Line AND name_text = " + (Q $Name) + ' COLLATE NOCASE'))
  if ($r.Count -eq 0 -or $null -eq $r[0]['c']) {
    if ($null -eq $Fallback) { throw "no ref '$Name' at $Line" }
    return $Fallback
  }
  $r[0]['c']
}

$rowsText = switch ($Which) { 'taint' { $ROWS } 'minirtl' { $MINIRTL_ROWS } 'uselib' { $USELIB_ROWS } }
$sql = New-Object System.Collections.Generic.List[string]
$sql.Add('BEGIN')
$n = 0
foreach ($raw in ($rowsText.Trim() -split "`n")) {
  $raw = $raw.TrimEnd("`r")
  $f = $raw.Split('|')
  if ($f.Count -ne 13) { throw "bad row: $raw" }
  $unit, $routine, $dk, $danchor, $dname, $didx, $drcv, $sk, $sidx, $sanchor, $sname, $via, $cond = $f
  $path = Join-Path $FixtureDir "$unit.pas"
  $lines = [IO.File]::ReadAllLines($path)
  $frow = @(Get-DlSqliteRows $DbFile ('SELECT id FROM files WHERE path = ' + (Q $path) + ' COLLATE NOCASE'))
  if ($frow.Count -eq 0) { throw "file not indexed: $path" }
  $fid = $frow[0]['id']
  $srow = @(Get-DlSqliteRows $DbFile ('SELECT id, parent_id FROM symbols WHERE qualified_name = ' + (Q $routine) + ' AND impl_start_line > 0'))
  if ($srow.Count -eq 0) { throw "routine not indexed: $routine" }
  $sid = $srow[0]['id']; $parent = $srow[0]['parent_id']
  $owner = if ($routine.Substring($unit.Length + 1).Contains('.')) { $parent } else { 0 }
  $dline = Get-AnchorLine $lines $danchor $unit
  # an 'arg' site is a call ref; a write after a call (`Q.ParamByName('N').AsString`)
  # and result/field/global/outparam sites may have no ref of that name
  $dcol = Get-RefCol $fid $dline $dname $(if ($dk -eq 'arg') { $null } else { 3 })
  $sline = 0; $scol = 0
  if ($sk -in 'ref', 'argout') {
    $sline = Get-AnchorLine $lines $sanchor $unit
    $scol = Get-RefCol $fid $sline $sname $null
  }
  if ($dk -eq 'result') { $dname = '' }
  $sql.Add("INSERT INTO data_flows(file_id, symbol_id, owner_id, dst_kind, dst_line, dst_col, dst_index, dst_name, dst_receiver, src_kind, src_index, src_line, src_col, src_name, via_local, cond) VALUES ($fid, $sid, $(N $owner), $(Q $dk), $dline, $dcol, $([int]$didx), $(Q $dname), $(Q $drcv), $(Q $sk), $([int]$sidx), $sline, $scol, $(Q $sname), $([int]$via), $([int]$cond))")
  $n++
}
$sql.Add('COMMIT')
if ((Invoke-DlSqlite $DbFile (($sql -join ";`n") + ';')) -lt 0) { throw 'insert failed' }
Write-Output $n