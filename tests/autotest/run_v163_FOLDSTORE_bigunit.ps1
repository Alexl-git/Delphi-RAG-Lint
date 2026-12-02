<#
  run_v163_FOLDSTORE_bigunit.ps1 -- 1.63 FOLD-STORE F3 (X7-3: one big unit's parse + emit was super-linear) and
  F4 (X1 residual: the in-place re-emit of a big unit wrote symbol_facts ~10x slower than a fresh index).
  PERF items, no new fact: the rows must stay identical (the lane's golden diff of every table, base engine vs this
  one, is in its report; T4 / T5 below pin the identities a runner can check on its own).
  The unit is GENERATED (-Classes N classes, ~6 symbols each; N/4 for the small one). Phase times come from the
  engine's own DRAGLINT_PROFILE lines (INDEX PROFILE), all on ONE engine folder.
  Checks:
    T1  parse(N) / parse(N/4)   <= MaxScale (10; linear = 4)   RED before F3: 18.6 (SetRoutineImplRange /
        FindRoutineSymbolIndex / PendingRoutineDeclExists copied every symbol per routine body)
    T2  INFO only (printed, not gated): facts(N) / facts(N/4). Before F3 7-11 (TRoutinePass.LoadFields copied
        every file symbol per routine), after 3.6-6.2 on a loaded machine -- the linear analysis share makes the
        two ranges touch, so a gate here would flake; the golden diff and T4 pin the rows instead.
    T3  in-place / fresh 'facts-put' (the PutSymbolFacts share of the facts phase), position-moving edit,
        N classes  <= MaxInPlace (3.0). RED before F4: ~9x (INSERT OR REPLACE into symbol_facts after the
        in-place re-emit deleted the file's symbol_search rows). A missing facts-put line FAILS (instrument control).
    T4  identity: in-place DB = fresh DB of the edited text for symbols, symbol_facts, data_flows (all columns)
    T5  negative twin / positive control of the F4 fallback: an inherited field write (facts-inherited
        re-puts an EXISTING symbol_facts row -> the OR IGNORE insert writes nothing -> the 1.62 REPLACE runs):
        TB.SetIt's writes_fields names fx, in place and fresh alike.
#>
[CmdletBinding()]
param([string]$Exe = '', [int]$Classes = 1600, [double]$MaxScale = 10.0, [double]$MaxInPlace = 3.0, [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'foldstore'

function New-BigUnit([int]$N) {
  $sb = [Text.StringBuilder]::new()
  [void]$sb.Append("unit uBig;`r`n`r`ninterface`r`n`r`ntype`r`n")
  for ($k = 0; $k -lt $N; $k++) {
    [void]$sb.Append("  TC$k = class(TObject)`r`n  private`r`n    F${k}: Integer;`r`n  public`r`n    procedure M$k(const A: Integer);`r`n    function G${k}: Integer;`r`n    property P${k}: Integer read F$k;`r`n  end;`r`n`r`n")
  }
  [void]$sb.Append("implementation`r`n`r`n")
  for ($k = 0; $k -lt $N; $k++) {
    [void]$sb.Append("procedure TC$k.M$k(const A: Integer);`r`nbegin`r`n  F$k := A + G$k;`r`nend;`r`n`r`nfunction TC$k.G${k}: Integer;`r`nbegin`r`n  Result := F$k + Ord('x');`r`nend;`r`n`r`n")
  }
  [void]$sb.Append("end.`r`n")
  return $sb.ToString()
}

# One `index` run with DRAGLINT_PROFILE=1; returns a hashtable phase -> seconds (INDEX PROFILE lines).
function Index-Profiled([string]$Dir, [string]$Db, [string]$Log) {
  $env:DRAGLINT_PROFILE = '1'
  try { & { $ErrorActionPreference = 'Continue'; & $Exe index $Dir --db $Db --quiet *> $Log } }
  finally { $env:DRAGLINT_PROFILE = $null }
  $p = @{}
  foreach ($m in (Get-Content $Log | Select-String -Pattern '^\s+(parse|open-tx|symbols|refs|facts|facts-put|TOTAL)\s+([\d.]+) s')) {
    $p[$m.Matches[0].Groups[1].Value] = [double]$m.Matches[0].Groups[2].Value
  }
  return $p
}

function Dump([string]$Db, [string]$Table, [string]$Order) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query "SELECT * FROM $Table ORDER BY $Order" --db $Db --json --limit 0 --timeout-ms 120000 2>$null }
  try { $j = ($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ } } catch { return '<query failed>' }
  return (@($j.rows) | ForEach-Object { ($_ | ForEach-Object { "$_" }) -join "`t" }) -join "`n"
}

function New-Dir([string]$Name, [string]$Text) {
  $d = Join-Path $work $Name
  New-Item -ItemType Directory -Force $d | Out-Null
  [IO.File]::WriteAllText((Join-Path $d 'u.pas'), $Text, [Text.Encoding]::ASCII)
  return $d
}

$small = [Math]::Max(50, [int]($Classes / 4))
$text  = New-BigUnit $Classes
$moved = "`r`n" + $text

# T1 / T2: scaling of the parse and facts phases, fresh index, N/4 vs N classes
$dS = New-Dir 'small' (New-BigUnit $small)
$pS = Index-Profiled $dS (Join-Path $work 'small.sqlite') (Join-Path $work 'small.log')
$dF = New-Dir 'fresh' $moved
$pF = Index-Profiled $dF (Join-Path $work 'fresh.sqlite') (Join-Path $work 'fresh.log')
Write-Host ("  classes {0} / {1}: parse {2:N2}s / {3:N2}s, facts {4:N2}s / {5:N2}s" -f $small, $Classes, $pS['parse'], $pF['parse'], $pS['facts'], $pF['facts'])
$okS = ($pS.Count -gt 0) -and ($pF.Count -gt 0)
$rP = if ($okS -and $pS['parse'] -gt 0) { $pF['parse'] / $pS['parse'] } else { [double]::NaN }
$rF = if ($okS -and $pS['facts'] -gt 0) { $pF['facts'] / $pS['facts'] } else { [double]::NaN }
V163-Check ("T1 parse scaling x{0} classes -> x{1:N1} time <= {2}" -f ($Classes / $small), $rP, $MaxScale) ($rP -le $MaxScale) ''
Write-Host ("  INFO  T2 facts scaling x{0} classes -> x{1:N1} time (not gated)" -f ($Classes / $small), $rF)

# T3 / T4: the same edited text, in place (index the original, then the position-moving edit)
$dA = New-Dir 'inplace' $text
$null = Index-Profiled $dA (Join-Path $work 'inplace.sqlite') (Join-Path $work 'a0.log')
[IO.File]::WriteAllText((Join-Path $dA 'u.pas'), $moved, [Text.Encoding]::ASCII)
$pA = Index-Profiled $dA (Join-Path $work 'inplace.sqlite') (Join-Path $work 'a1.log')
$rw = @(Get-Content (Join-Path $work 'a1.log') | Select-String -Pattern 'in-place emit: (\d+) symbol row\(s\) rewritten') | Select-Object -First 1
Write-Host ("  in place: facts {0:N2}s (fresh {1:N2}s), facts-put {5:N2}s (fresh {6:N2}s), emit total {2:N2}s (fresh {3:N2}s); {4}" -f $pA['facts'], $pF['facts'], $pA['TOTAL'], $pF['TOTAL'], $(if ($rw) { $rw.Line.Trim() } else { 'no in-place line' }), $pA['facts-put'], $pF['facts-put'])
$hasPut = $pA.ContainsKey('facts-put') -and $pF.ContainsKey('facts-put')
$rI = if ($hasPut -and $pF['facts-put'] -gt 0) { $pA['facts-put'] / $pF['facts-put'] } else { [double]::NaN }
V163-Check ("T3 in-place / fresh facts-put {0:N2} <= {1} (instrument: {2}, in-place path taken: {3})" -f $rI, $MaxInPlace, $hasPut, [bool]$rw) ($hasPut -and ($rI -le $MaxInPlace) -and [bool]$rw) ''
foreach ($t in @(@('symbols', 'id'), @('symbol_facts', 'symbol_id'), @('data_flows', 'symbol_id, dst_line, dst_col, dst_index, src_line, src_col, src_index'))) {
  $a = Dump (Join-Path $work 'inplace.sqlite') $t[0] $t[1]; $b = Dump (Join-Path $work 'fresh.sqlite') $t[0] $t[1]
  V163-Check "T4 $($t[0]) in-place = fresh (all columns)" (($a -eq $b) -and ($a.Length -gt 0)) ("lenA={0} lenB={1}" -f $a.Length, $b.Length)
}

# T5: inherited field write -> facts-inherited re-puts an existing symbol_facts row (the REPLACE fallback)
$inh = "unit uInh;`r`n`r`ninterface`r`n`r`ntype`r`n  TA = class(TObject)`r`n  protected`r`n    FX: Integer;`r`n  end;`r`n" +
       "  TB = class(TA)`r`n  public`r`n    procedure SetIt(const A: Integer);`r`n  end;`r`n`r`nimplementation`r`n`r`n" +
       "procedure TB.SetIt(const A: Integer);`r`nbegin`r`n  FX := A;`r`nend;`r`n`r`nend.`r`n"
$dI = New-Dir 'inh' $inh
$null = Index-Profiled $dI (Join-Path $work 'inh.sqlite') (Join-Path $work 'inh0.log')
[IO.File]::WriteAllText((Join-Path $dI 'u.pas'), "`r`n" + $inh, [Text.Encoding]::ASCII)
$null = Index-Profiled $dI (Join-Path $work 'inh.sqlite') (Join-Path $work 'inh1.log')
$q = "SELECT f.writes_fields AS w FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE s.name = 'SetIt'"
$w = @(V163-Sql $Exe (Join-Path $work 'inh.sqlite') $q)
$wTxt = if ($w.Count -gt 0) { "$($w[0].w)" } else { '<no row>' }
V163-Check "T5 inherited write survives the in-place re-emit (SetIt writes_fields names fx)" ($wTxt -match '(?i)\bfx\b') "writes_fields=$wTxt"

V163-Finish 'run_v163_FOLDSTORE_bigunit' $work -Keep:$KeepScratch
