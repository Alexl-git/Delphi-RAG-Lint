<#
  run_v163_X67a_connection.ps1 -- 1.63 EXT163-FACTS, LOOKUP-SPEC 7.2 row X6-7 (CONTRACTS-163 REPORT-0 F1: X6-7a =
  "the value assigned to Connection in code"). T0 verdict: NO new table -- X6-1 (refs.access_mode) marks the
  library member write, and the refs the parser already writes on the same statement name the value:
    19  Q.Connection := dmMain.FDConn;   member-access Connection access_mode 'write'; to its right a
                                         member-access FDConn with receiver_text 'dmMain' -> value 'dmMain.FDConn'
    20  Q.Connection := GetConn;         write; to its right a ref GetConn ('read': parenless call or variable, the reader resolves it)
    21  if Q.Connection = nil then       read (control: a comparison is not an assignment)
  RED on 1.61: refs.access_mode does not exist (the write of a LIBRARY member is not told from a read).
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x67a'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x67a-connection') $work 'x67a'
  $t = V163-Sql $Exe $i.Db ("SELECT r.start_line AS ln, r.start_col AS col, r.access_mode AS am FROM refs r JOIN files f ON f.id = r.file_id " +
                            "WHERE f.path LIKE '%uConn.pas' AND r.kind = 'member-access' AND r.name_text = 'Connection' ORDER BY r.start_line")
  V163-Check 'X6-7a refs.access_mode answers' $script:V163SqlOk 'query failed = column missing (1.61)'
  $modes = (@($t) | ForEach-Object { "$($_.ln)=$($_.am)" }) -join ','
  V163-Check 'X6-7a Connection: 19 write, 20 write, 21 read' ($modes -eq '19=write,20=write,21=read') "got=$modes"
  $c19 = (@($t) | Where-Object { [int]$_.ln -eq 19 } | Select-Object -First 1)
  $v = V163-Sql $Exe $i.Db ("SELECT r.receiver_text AS rc, r.name_text AS nm FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE '%uConn.pas' " +
                            "AND r.start_line = 19 AND r.kind = 'member-access' AND r.start_col > $(if ($c19) { [int]$c19.col } else { 0 }) ORDER BY r.start_col DESC LIMIT 1")
  $val = if ($v) { "$($v[0].rc).$($v[0].nm)" } else { 'no row' }
  V163-Check 'X6-7a line 19 value = dmMain.FDConn (refs right of the write)' ($val -eq 'dmMain.FDConn') "got=$val"
  $call = V163-Sql $Exe $i.Db "SELECT COUNT(*) AS n FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE '%uConn.pas' AND r.start_line = 20 AND r.kind IN ('call', 'read') AND r.name_text = 'GetConn'"
  V163-Check 'X6-7a line 20 value is the ref GetConn (a parenless call or a variable: the reader resolves it)' (($null -ne $call) -and ([int]$call[0].n -eq 1)) ''
}
finally { }
V163-Finish 'run_v163_X67a_connection' $work -Keep:$KeepScratch
