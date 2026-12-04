<#
  run_v163_VREC_variant_path.ps1 -- 1.63 FOLD-VREC (F8, G-39 / C14 variant-record-punning): the
  storage-path fact of a record field, symbol_extras.variant_path.

  Contract (CONTRACT in the lane report; DocInsight on TSymbolExtraRow.VariantPath):
    variant_path = where the field's storage sits inside the record that owns its symbol, outermost
    first, '/'-joined. A NUMBER step is a variant branch (the same ordinal variant_part counts, over the
    record scope that holds the branch); a NAME step is the field whose ANONYMOUS record type holds the
    field (`Pair: record .. end`). NULL when no step is a branch (no row unless another fact needs one).
    Two fields of one record overlap in memory iff their paths first differ at two NUMBER steps; a path
    that is a prefix of the other is containment; a differing NAME step means disjoint storage.
    Invariant: variant_part > 0 iff the last step is a number, and then that number = variant_part.
    Old DB: a row written by a pre-1.63 engine has variant_path NULL with variant_part > 0 -- a reader
    then knows nothing beyond variant_part (MAY overlap on distinct values).

  Indexes tests\fixtures\v163-vrec (uVrec.pas) into a scratch DB and checks through `sql --json`:
    P1  the paths of TShape (nested part, outer branch after it), TBox (anonymous records in branches,
        one with its own variant part), TMix (an anonymous variant record in the FIXED part).
    P2  new rows: TBox.Pt.X / TBox.Pt.Y (variant_part 0, inside branch 3 through Pt) carry path 3/Pt.
        (1.68 EXT168-ANONREC: anonymous-record members are qualified under their field -- TBox.Pt.X.)
    P3  the invariant over every row.
    N   negative twin: TPlain.*, TShape.Id, TMix.P have no row; the outer tag Kind and the parameter
        Show.AShape have a row with variant_path NULL.
    O   (-BaseExe <older engine>) old DB: the older engine indexes, this engine re-indexes WITHOUT
        --force-reparse: the column exists (Migrate) and old rows read NULL; with --force-reparse the
        paths are filled.
  Positive control: -Exe <an engine without F8> -- every P check FAILS (no column).

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$BaseExe = '', [switch]$KeepScratch)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'run_v163_VREC_variant_path: needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if ($Exe -eq '') {
  $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe'
  if (-not (Test-Path $Exe)) { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
}
if (-not (Test-Path $Exe)) { Write-Host "run_v163_VREC_variant_path: no engine at $Exe" -ForegroundColor Red; exit 2 }
$fxSrc = Join-Path $repo 'tests\fixtures\v163-vrec'
$work  = Join-Path $env:TEMP ('dl-v163-vrec-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null

$script:fail = 0
$script:pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "  PASS  $Name  $Detail" -ForegroundColor Green }
  else     { $script:fail++; Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red }
}

# One SELECT -> array of PSCustomObject (rows are POSITIONAL arrays, mapped onto columns[].name).
# A failed query (no column on an older engine) returns an EMPTY array.
function Lane-Sql([string]$Engine, [string]$Db, [string]$Query) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Engine sql --query $Query --db $Db --json 2>$null }
  if ($LASTEXITCODE -ne 0 -or -not $raw) { return }
  try { $j = ($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ } } catch { return }
  $cols = @($j.columns | ForEach-Object { if ($_ -is [string]) { $_ } else { $_.name } })
  $out = New-Object System.Collections.Generic.List[object]
  foreach ($row in @($j.rows)) {
    $o = [ordered]@{}
    for ($i = 0; $i -lt $cols.Count; $i++) { $o[$cols[$i]] = $row[$i] }
    $out.Add([pscustomobject]$o)
  }
  return $out.ToArray()
}

$RowsSql = "SELECT s.qualified_name AS qn, s.kind AS kind, x.variant_part AS vpart, x.variant_tag AS vtag, " +
           "x.variant_path AS vpath FROM symbol_extras x JOIN symbols s ON s.id = x.symbol_id ORDER BY s.qualified_name"

function Index-Fx([string]$Engine, [string]$Fx, [string]$Db, [string]$Log, [string[]]$Extra = @()) {
  & { $ErrorActionPreference = 'Continue'; & $Engine index $Fx --db $Db @Extra *> $Log }
  return $LASTEXITCODE
}

try {
  $fx = Join-Path $work 'fx'
  Copy-Item -Recurse $fxSrc $fx
  $db = Join-Path $work 'vrec.sqlite'
  Check 'index exit 0' ((Index-Fx $Exe $fx $db (Join-Path $work 'index.log')) -eq 0)

  $x = @(Lane-Sql $Exe $db $RowsSql)
  function Extra([string]$Qn) { return @($x | Where-Object { $_.qn -eq $Qn }) }
  function One([string]$Qn) { $r = Extra $Qn; if ($r.Count -eq 1) { return $r[0] } return $null }

  Write-Host 'P1 / P2 paths'
  $want = [ordered]@{
    'uVrec.TShape.Width' = '1';      'uVrec.TShape.Height' = '1';   'uVrec.TShape.Radius' = '2'
    'uVrec.TShape.Sub'   = '2';      'uVrec.TShape.Inner'  = '2/3'; 'uVrec.TShape.Outer'  = '2/4'
    'uVrec.TShape.Side'  = '5'
    # 1.68 EXT168-ANONREC: a member of an anonymous record hangs under the FIELD that declares the
    # record (uVrec.TBox.Pair.Lo, parent uVrec.TBox.Pair), no longer beside it (uVrec.TBox.Lo). The
    # paths are unchanged: still relative to the named record TBox / TMix.
    'uVrec.TBox.Raw'     = '1';      'uVrec.TBox.Pair'     = '2';   'uVrec.TBox.Pair.Lo'  = '2/Pair/1'
    'uVrec.TBox.Pair.Hi' = '2/Pair/2'; 'uVrec.TBox.Pt'     = '3';   'uVrec.TBox.Pt.X'     = '3/Pt'
    'uVrec.TBox.Pt.Y'    = '3/Pt'
    'uVrec.TMix.P.PLo'   = 'P/1';    'uVrec.TMix.P.PHi'    = 'P/2'; 'uVrec.TMix.A'        = '1'
    'uVrec.TMix.B'       = '2'
  }
  foreach ($qn in $want.Keys) {
    $r = One $qn
    $got = if ($null -ne $r) { "'$($r.vpath)'" } else { "rows=$((Extra $qn).Count)" }
    Check "path $qn = $($want[$qn])" (($null -ne $r) -and ("$($r.vpath)" -ceq $want[$qn])) "got=$got"
  }
  foreach ($qn in 'uVrec.TBox.Pt.X', 'uVrec.TBox.Pt.Y') {
    $r = One $qn
    Check "P2 $qn variant_part 0 (no branch of its own record scope)" (($null -ne $r) -and ([int]$r.vpart -eq 0))
  }

  Write-Host 'P3 invariant'
  $withPath = @($x | Where-Object { $null -ne $_.vpath })
  $bad = @($withPath | Where-Object {
    $last = ("$($_.vpath)" -split '/')[-1]
    $num  = $last -match '^\d+$'
    -not ((([int]$_.vpart -gt 0) -eq $num) -and ((-not $num) -or ([int]$last -eq [int]$_.vpart)))
  })
  Check 'P3 rows with a path exist' ($withPath.Count -eq $want.Count) "n=$($withPath.Count)"
  Check 'P3 variant_part > 0 iff last step numeric, and equal' ($withPath.Count -gt 0 -and $bad.Count -eq 0) ("bad=" + (($bad | ForEach-Object { $_.qn }) -join ','))
  $noPath = @($x | Where-Object { ($null -eq $_.vpath) -and ([int]$_.vpart -gt 0) })
  Check 'P3 no row with variant_part > 0 lacks a path' ($withPath.Count -gt 0 -and $noPath.Count -eq 0) ("n=$($noPath.Count)")

  Write-Host 'N negative twin'
  foreach ($qn in 'uVrec.TPlain.Width', 'uVrec.TPlain.Radius', 'uVrec.TShape.Id', 'uVrec.TMix.P') {
    Check "N no row $qn" ((Extra $qn).Count -eq 0)
  }
  $all = @(Lane-Sql $Exe $db 'SELECT COUNT(*) AS n FROM symbol_extras')
  foreach ($qn in 'uVrec.TShape.Kind', 'uVrec.Show.AShape') {
    $r = One $qn
    Check "N $qn row with variant_path NULL" (($all.Count -eq 1) -and ($null -ne $r) -and ($null -eq $r.vpath)) ("rows=" + (Extra $qn).Count)
  }

  if ($BaseExe -ne '') {
    Write-Host 'O old DB'
    $odb = Join-Path $work 'old.sqlite'
    Check 'O older engine indexes' ((Index-Fx $BaseExe $fx $odb (Join-Path $work 'old1.log')) -eq 0)
    # sql refuses PRAGMA: the column list is read from the table's CREATE text (an ALTER rewrites it)
    $pre = @(Lane-Sql $BaseExe $odb "SELECT COUNT(*) AS n FROM sqlite_master WHERE name = 'symbol_extras' AND sql LIKE '%variant_path%'")
    Check 'O older DB has no variant_path column' (($pre.Count -eq 1) -and ([int]$pre[0].n -eq 0))
    Check 'O this engine re-indexes it' ((Index-Fx $Exe $fx $odb (Join-Path $work 'old2.log')) -eq 0)
    $o = @(Lane-Sql $Exe $odb $RowsSql)
    $nul = @($o | Where-Object { ([int]$_.vpart -gt 0) -and ($null -eq $_.vpath) })
    $pth = @($o | Where-Object { $null -ne $_.vpath })
    Write-Host "  info  after the incremental run: variant rows without a path=$($nul.Count), with a path=$($pth.Count)"
    Check 'O column added and readable (old rows NULL or re-emitted)' (($o.Count -gt 0) -and (($nul.Count + $pth.Count) -gt 0))
    Check 'O --force-reparse fills every path' ((Index-Fx $Exe $fx $odb (Join-Path $work 'old3.log') @('--force-reparse')) -eq 0)
    $o2 = @(Lane-Sql $Exe $odb $RowsSql)
    $p2 = @($o2 | Where-Object { $null -ne $_.vpath })
    Check 'O paths after the re-parse = fresh index' ($p2.Count -eq $want.Count) "n=$($p2.Count)"
  }
}
finally {
  if (-not $KeepScratch) { try { [IO.Directory]::Delete($work, $true) } catch { } }
}

Write-Host ("run_v163_VREC_variant_path: {0} pass, {1} fail" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 }
exit 0