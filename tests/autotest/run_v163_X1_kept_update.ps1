<#
  run_v163_X1_kept_update.ps1 -- 1.63 EXT163-EMIT row X1 (CONTRACTS-163 C1, PERF, no new fact): re-indexing ONE
  big unit after a POSITION-MOVING edit (a blank line at the top: every kept symbol / ref gets a new line) must
  cost at most MaxRatio x the fresh index of the same text, and give byte-identical rows.
  The unit is GENERATED here (-Classes N classes, ~6 symbols each).  Timings are the EMIT phase of `index` on ONE
  engine folder (never compare numbers across engine folders).
  Checks:
    T1  ratio  in-place(position-moving) / fresh(edited text)          <= MaxRatio (2.0)    RED on 1.61 (4-7x)
    T1b extra emit seconds per REWRITTEN symbol (move - fresh) / rows   <= MaxMsPerRow (0.5 ms)  RED on 1.61
        (measured ~4 ms/row; the whole-phase ratio T1 is diluted by parse time on a generated unit: 1.72 at
        3000 classes on 1.61, so T1 alone does not go RED on this fixture -- T1b is the RED check)
    T2  row identity: in-place DB = fresh DB of the edited text for symbols, refs, call_edges, symbol_extras,
        call_literal_args (all columns incl. ids, ordered by the primary key)
  Positive control: a TRAILING comment edit (no position moves) stays cheap: ratio <= MaxRatio on 1.61 too, so
  T1's failure is the position-moving path, not process start-up.
#>
[CmdletBinding()]
param([string]$Exe = '', [int]$Classes = 800, [double]$MaxRatio = 2.0, [double]$MaxMsPerRow = 0.5, [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x1'

function New-BigUnit([int]$N) {
  $sb = [Text.StringBuilder]::new()
  [void]$sb.Append("unit uBig;`r`n`r`ninterface`r`n`r`ntype`r`n")
  for ($k = 0; $k -lt $N; $k++) {
    [void]$sb.Append("  TC$k = class(TObject)`r`n  private`r`n    F${k}: Integer;`r`n  public`r`n    procedure M$k(const A: Integer);`r`n    function G${k}: Integer;`r`n    property P${k}: Integer read F$k;`r`n  end;`r`n`r`n")
  }
  [void]$sb.Append("implementation`r`n`r`n")
  for ($k = 0; $k -lt $N; $k++) {
    $j = if ($k -gt 0) { $k - 1 } else { 0 }
    [void]$sb.Append("procedure TC$k.M$k(const A: Integer);`r`nbegin`r`n  F$k := A + G$k;`r`nend;`r`n`r`nfunction TC$k.G${k}: Integer;`r`nbegin`r`n  Result := F$k + Ord('x');`r`nend;`r`n`r`n")
  }
  [void]$sb.Append("end.`r`n")
  return $sb.ToString()
}

# Returns the EMIT phase in seconds: from the process start to the first "stage: <x> -- started HH:mm:ss" line
# (parse + per-file emit; the whole-DB resolve stages that follow are the same work fresh or in place).
# 1 s resolution -- keep the generated unit big enough (>= 800 classes) that the phase is tens of seconds.
function Time-Index([string]$Dir, [string]$Db, [string]$Log) {
  $t0 = Get-Date
  & { $ErrorActionPreference = 'Continue'; & $Exe index $Dir --db $Db *> $Log }
  $m = @(Get-Content $Log | Select-String -Pattern '^stage: \S+ -- started (\d\d:\d\d:\d\d)') | Select-Object -First 1
  if (-not $m) { return [double]::NaN }
  $st = [datetime]::ParseExact($t0.ToString('yyyy-MM-dd') + ' ' + $m.Matches[0].Groups[1].Value, 'yyyy-MM-dd HH:mm:ss', $null)
  if ($st -lt $t0.AddSeconds(-1)) { $st = $st.AddDays(1) }
  return [Math]::Max(1.0, ($st - $t0).TotalSeconds)
}

function Dump([string]$Db, [string]$Table, [string]$Order) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query "SELECT * FROM $Table ORDER BY $Order" --db $Db --json --limit 0 --timeout-ms 120000 2>$null }
  try { $j = ($raw -join "`n") | ConvertFrom-Json -NoEnumerate } catch { return '<query failed>' }
  # file paths differ between the two work dirs: compare rows only (files.path is not in these tables)
  return (@($j.rows) | ForEach-Object { ($_ | ForEach-Object { "$_" }) -join "`t" }) -join "`n"
}

try {
  $text = New-BigUnit $Classes
  $moved = "`r`n" + $text
  $tail  = $text + "// trailing comment`r`n"
  $dA = Join-Path $work 'inplace'; $dF = Join-Path $work 'fresh'; $dT = Join-Path $work 'tail'
  foreach ($d in $dA, $dF, $dT) { New-Item -ItemType Directory -Force $d | Out-Null; [IO.File]::WriteAllText((Join-Path $d 'uBig.pas'), $text, [Text.Encoding]::ASCII) }
  $dbA = Join-Path $work 'inplace.sqlite'; $dbF = Join-Path $work 'fresh.sqlite'; $dbT = Join-Path $work 'tail.sqlite'
  $t0 = Time-Index $dA $dbA (Join-Path $work 'a0.log')
  $tT0 = Time-Index $dT $dbT (Join-Path $work 't0.log')
  # position-moving edit, in place
  [IO.File]::WriteAllText((Join-Path $dA 'uBig.pas'), $moved, [Text.Encoding]::ASCII)
  $tMove = Time-Index $dA $dbA (Join-Path $work 'a1.log')
  # fresh index of the SAME edited text
  [IO.File]::WriteAllText((Join-Path $dF 'uBig.pas'), $moved, [Text.Encoding]::ASCII)
  $tFresh = Time-Index $dF $dbF (Join-Path $work 'f1.log')
  # positive control: trailing comment, in place
  [IO.File]::WriteAllText((Join-Path $dT 'uBig.pas'), $tail, [Text.Encoding]::ASCII)
  $tTail = Time-Index $dT $dbT (Join-Path $work 't1.log')
  $syms = (Get-Content (Join-Path $work 'f1.log') | Where-Object { $_ -match '^Done\. Files:' }) | Select-Object -Last 1
  Write-Host ("  classes={0} emit phase: first={1:N0}s fresh={2:N0}s move={3:N0}s tail={4:N0}s  [{5}]" -f $Classes, $t0, $tFresh, $tMove, $tTail, $syms)
  $rMove = $tMove / $tFresh; $rTail = $tTail / $tFresh
  V163-Check ("positive control: trailing-comment in-place ratio {0:N2} <= {1}" -f $rTail, $MaxRatio) ($rTail -le $MaxRatio) ''
  V163-Check ("T1 position-moving in-place ratio {0:N2} <= {1}" -f $rMove, $MaxRatio) ($rMove -le $MaxRatio) ''
  $rw = @(Get-Content (Join-Path $work 'a1.log') | Select-String -Pattern 'in-place emit: (\d+) symbol row\(s\) rewritten') | Select-Object -First 1
  $nRw = if ($rw) { [int]$rw.Matches[0].Groups[1].Value } else { 0 }
  $msRow = if ($nRw -gt 0) { [Math]::Max(0.0, ($tMove - $tFresh) * 1000.0 / $nRw) } else { [double]::NaN }
  V163-Check ("T1b extra emit cost per rewritten symbol {0:N2} ms <= {1} ms ({2} rows)" -f $msRow, $MaxMsPerRow, $nRw) (($nRw -gt 0) -and ($msRow -le $MaxMsPerRow)) ''
  foreach ($t in @(@('symbols', 'id'), @('refs', 'id'), @('call_edges', 'ref_id, target_symbol_id'), @('symbol_extras', 'symbol_id'), @('call_literal_args', 'file_id, ordinal'))) {
    $a = Dump $dbA $t[0] $t[1]; $b = Dump $dbF $t[0] $t[1]
    V163-Check "T2 $($t[0]) in-place = fresh (all columns)" ($a -eq $b) ("lenA={0} lenB={1}" -f $a.Length, $b.Length)
  }
}
finally { }
V163-Finish 'run_v163_X1_kept_update' $work -Keep:$KeepScratch
