<#
  run_v165_W2_orphan_owner_perf.ps1 -- 1.65 EXT165-W2 (EXT165-STORE request, FOLD-STORE finding 6): ClassBodyOrphanOwner
  (Parser.Delphi13) looked up the owner of every classBodyOrphan node by scanning ALL symbols collected so far, so a
  unit with many orphan bodies whose preceding type is NOT a class (`T1 = Integer; protected F1: Byte; end;`) parsed
  in quadratic time. Row-identical change: the owner is now found through a per-walk index.
  Perf check: the SLOW shape (orphan after an alias: no owner, the old full scan) against the FAST shape (orphan after
  a forward class: the old scan stopped at once), same block count, generated at run time. RED on 1.63: slow/fast
  about 2.1 at 40000 blocks. GREEN: below $MaxRatio.
  Row checks (GR11, both builds): a conditional class header's orphan members are parented to their class, an
  orphan after an alias keeps its field at unit level.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch, [int]$Blocks = 40000, [double]$MaxRatio = 1.5)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'w2orph'

function New-OrphanUnit([string]$Dir, [string]$Shape) {
  New-Item -ItemType Directory -Force $Dir | Out-Null
  $sb = [Text.StringBuilder]::new()
  [void]$sb.Append("unit uBig;`r`ninterface`r`ntype`r`n")
  for ($k = 0; $k -lt $Blocks; $k++) { [void]$sb.Append("T$k=$Shape;protected F$k`:Byte;end;`r`n") }
  [void]$sb.Append("implementation`r`nend.`r`n")
  [IO.File]::WriteAllText((Join-Path $Dir 'uBig.pas'), $sb.ToString(), [Text.Encoding]::ASCII)
}

function Get-IndexSeconds([string]$Dir, [string]$Db) {
  $log = "$Db.log"
  $sw = [Diagnostics.Stopwatch]::StartNew()
  & { $ErrorActionPreference = 'Continue'; & $Exe index $Dir --db $Db *> $log }
  $sw.Stop()
  $done = @(Get-Content $log | Where-Object { $_ -match '^Done\. Files:' }) | Select-Object -Last 1
  if ("$done" -match ', ([0-9.]+)s,') { return [double]$Matches[1] }
  return $sw.Elapsed.TotalSeconds
}

try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v165\w2-orphan-owner') $work 'rows'
  $s = V163-Sql $Exe $i.Db "SELECT s.kind AS k, s.qualified_name AS q, s.end_line AS el, p.qualified_name AS pq FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id"
  function Sym([string]$Q) { $x = @($s | Where-Object { $_.q -eq $Q }); if ($x.Count -eq 1) { return $x[0] } return $null }
  $fc = Sym 'uOrph.TC.FC'
  V163-Check 'GR11 orphan member parented to its class' (($null -ne $fc) -and ($fc.pq -eq 'uOrph.TC')) "got=$(if ($fc) { $fc.pq } else { 'no row' })"
  $tc = Sym 'uOrph.TC'
  V163-Check 'GR11 class range ends with the orphan body' (($null -ne $tc) -and ([int]$tc.el -eq 19)) "got=$(if ($tc) { $tc.el } else { 'no row' })"
  $fa = Sym 'uOrph.FA'
  V163-Check 'orphan after an alias keeps its field at unit level' (($null -ne $fa) -and ($fa.pq -eq 'uOrph')) "got=$(if ($fa) { $fa.pq } else { 'no row' })"

  New-OrphanUnit (Join-Path $work 'slow') 'Integer'
  New-OrphanUnit (Join-Path $work 'fast') 'class'
  # v167 L2D T-08#8: best of 3 fresh-DB runs per shape -- a load spike inflates one run, never all three; the quadratic regression (ratio ~2.1) is systematic and survives the min.
  $tSlow = (1..3 | ForEach-Object { Get-IndexSeconds (Join-Path $work 'slow') (Join-Path $work "slow$_.sqlite") } | Measure-Object -Minimum).Minimum
  $tFast = (1..3 | ForEach-Object { Get-IndexSeconds (Join-Path $work 'fast') (Join-Path $work "fast$_.sqlite") } | Measure-Object -Minimum).Minimum
  $ratio = if ($tFast -gt 0) { $tSlow / $tFast } else { 99 }
  V163-Check "orphan owner lookup not quadratic (slow/fast < $MaxRatio)" ($ratio -lt $MaxRatio) ("slow={0:N2}s fast={1:N2}s ratio={2:N2}" -f $tSlow, $tFast, $ratio)
}
finally { }
V163-Finish 'run_v165_W2_orphan_owner_perf' $work -Keep:$KeepScratch