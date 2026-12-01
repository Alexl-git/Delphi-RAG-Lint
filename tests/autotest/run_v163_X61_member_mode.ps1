<#
  run_v163_X61_member_mode.ps1 -- 1.63 EXT163-FACTS row X6-1 (CONTRACTS-163 C1, option A): new nullable column
  refs.access_mode on every 'member-access' ref, written by the PARSER, so a LIBRARY member (no member symbol,
  e.g. TFDQuery.Filtered with FireDAC not indexed) has a mode. Values: read | write | readwrite | var | addr | ?
  RED on 1.61: the column does not exist; member_accesses.mode is NULL for Q.* (library) rows.
  Expected (uMode.pas): 28 `if Q.Filtered` read; 30 `Q.Filtered := True` write; 33 `Inc(Q.Tag)` readwrite;
  34 `TakeVar(Q.Filtered)` var.
  Pin: 32 `with Q do Filtered := False` is a ref of kind 'write' today (the with-target needs no new mode).
  Positive control: project member P.Filtered (35 read, 37 write) -- access_mode equals member_accesses.mode.
  Negative: a non-member ref (the 'read' of Q itself) has access_mode NULL.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x61'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x61-member-mode') $work 'x61'
  $pin = V163-Sql $Exe $i.Db "SELECT kind AS k FROM refs WHERE start_line = 32 AND name_text = 'Filtered'"
  V163-Check 'pin 32 with-target is a write ref' ((@($pin) | ForEach-Object { $_.k }) -contains 'write') ''
  $r = V163-Sql $Exe $i.Db ("SELECT r.start_line AS ln, r.receiver_text AS rc, r.access_mode AS am, m.mode AS mm FROM refs r LEFT JOIN member_accesses m ON m.ref_id = r.id " +
                            "WHERE r.kind = 'member-access' AND r.start_line BETWEEN 28 AND 39")
  V163-Check 'X6-1 refs.access_mode answers' $script:V163SqlOk 'query failed = column missing (1.61)'
  function At([int]$Ln) { $x = @($r | Where-Object { [int]$_.ln -eq $Ln }); if ($x.Count -eq 1) { return $x[0] } return $null }
  $want = @{ 28 = 'read'; 30 = 'write'; 33 = 'readwrite'; 34 = 'var' }
  foreach ($ln in ($want.Keys | Sort-Object)) { $x = At $ln; V163-Check "X6-1 library member line $ln = $($want[$ln])" (($null -ne $x) -and ("$($x.am)" -eq $want[$ln])) "got=$(if ($x) { $x.am } else { 'no row' })" }
  foreach ($ln in 35, 37) { $x = At $ln; V163-Check "positive control project member line $ln access_mode = member_accesses.mode" (($null -ne $x) -and ("$($x.mm)" -ne '') -and ("$($x.am)" -eq "$($x.mm)")) "got=$(if ($x) { "$($x.am)/$($x.mm)" } else { 'no row' })" }
  $n = V163-Sql $Exe $i.Db "SELECT COUNT(*) AS n FROM refs WHERE kind <> 'member-access' AND access_mode IS NOT NULL"
  V163-Check 'negative: non-member refs carry NULL' (($null -ne $n) -and ([int]$n[0].n -eq 0)) "n=$(if ($n) { $n[0].n } else { 'query failed' })"
}
finally { }
V163-Finish 'run_v163_X61_member_mode' $work -Keep:$KeepScratch
