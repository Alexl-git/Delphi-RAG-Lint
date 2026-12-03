#Requires -Version 7.3
<#
  run_v160_FRWRITE.ps1 -- `repo write-grid` (1.60 lane FR-WRITE): columns for the data, calculated and lookup fields
  and the unbound (graphic / text) entries of a repository table into a TcxGridDBTableView or a TDBGrid.
  (tests\fieldrepo\GridWriteTests.dpr; unit DRagLint.FieldRepo.GridWrite on tests\fixtures\fieldrepo\gridwrite.)

  A MISSING Delphi toolchain, test exe or engine is a FAIL here, never a skip. Exit 0 only when every part passes.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -Exe        drag-lint.exe for part 2 (default: src\cli\Win64\Debug\drag-lint.exe of this checkout)
    (no -OldExe since 1.64 TESTINFRA5c: the P1 controls compare against PINNED GOLDEN output of the 1.61 engine,
     tests\fixtures\fieldrepo\gridwrite\golden\p1-1.61-*.{txt,json}. Why not a live frozen engine: 1.61/1.62 refuse a
     schema-8 repository, which every 1.63+ test exe makes; a live control needed a schema-7 maker AND a frozen exe on the box.
     The golden needs neither and cannot drift. Regenerate ONLY if the 1.61 contract is meant to change: GridWriteTests.exe
     --make-repo7 r7.dlrepo, then the frozen 1.61 'repo write-grid --repo r7.dlrepo --dfm <fixture dfm> --to <view> [--json]',
     the dfm path replaced by <DFM>, the '(loaded defaults ...)' line dropped.)
    -SkipBuild  run the test exe already on disk (tests\fieldrepo\GridWriteTests.exe)
    -SkipForm   leave out part 3 (a machine without DevExpress)

  PART 1  the unit tests: plans, refusals, renderings, the repository rows and the applied BYTES of every case.
  PART 2  the CLI on a copy of the fixture and a schema-6 repository: dry run (text, JSON), usage errors, --apply.
  PART 3  the written form COMPILES (dcc64) and LOADS, before and after: a dry run proves the plan, never the bytes.
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Exe = '',
      [switch]$SkipBuild,
      [switch]$SkipForm)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
Write-Host '== v160 FR-WRITE: repo write-grid ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_gridwrite_tests_local.bat'
$work = Join-Path $env:TEMP "drag-lint-v160-frwrite-$PID"
$bin = Join-Path $work 'GridWriteTests.exe'
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:bad = 0
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:bad++ }
}
try {
  # ---- part 1: unit tests ----
  if ($SkipBuild) { $bin = Join-Path $Repo 'tests\fieldrepo\GridWriteTests.exe' }
  else {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "V160 FRWRITE: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $work + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "V160 FRWRITE: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "V160 FRWRITE: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $fix = Join-Path $Repo 'tests\fixtures\fieldrepo\gridwrite'
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin $fix *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  if (@(Select-String -LiteralPath $log -Pattern '^SKIP').Count -gt 0) { Write-Host 'V160 FRWRITE: FAIL -- a SKIP line: a skipped check is a vanished regression pin' -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'V160 FRWRITE: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'V160 FRWRITE: FAIL (unit tests)' -ForegroundColor Red; exit 1 }

  # ---- part 2: the CLI ----
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V160 FRWRITE: FAIL -- engine not found: $Exe" -ForegroundColor Red; exit 1 }
  function NewForm($name) {
    $d = Join-Path $work $name
    [IO.Directory]::CreateDirectory($d) | Out-Null
    foreach ($f in 'uGridWrite.dfm', 'uGridWrite.pas', 'GridWriteLoad.dpr') { [IO.File]::Copy((Join-Path $fix $f), (Join-Path $d $f), $true) }
    $d
  }
  $repoFile = Join-Path $work 'orders.dlrepo'
  $mk = (& { $ErrorActionPreference = 'Continue'; & $bin --make-repo $repoFile 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  Check 'C0 the schema-6 repository of the fixture rows is made' (Test-Path -LiteralPath $repoFile) $mk
  function Run([string[]]$a) {
    $o = (& { $ErrorActionPreference = 'Continue'; & $Exe repo write-grid --repo $repoFile @a 2>&1 | ForEach-Object { "$_" } }) -join "`n"
    [pscustomobject]@{ Out = $o; Code = $LASTEXITCODE }
  }
  $cli = NewForm 'cli'
  $dfm = Join-Path $cli 'uGridWrite.dfm'
  $pas = Join-Path $cli 'uGridWrite.pas'
  $h0 = (Get-FileHash $dfm).Hash + (Get-FileHash $pas).Hash
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders')
  Check 'C1 dry run: exit 0, the plan line, 7 inserts (the stored PRICE column first), the dry-run line, no file changed' (($r.Code -eq 0) -and ($r.Out -match '(?m)^# plan [0-9a-f]{16}\r?$') -and ($r.Out -match 'write-grid ORDERS -> tvOrders \(TcxGridDBTableView\) in uGridWrite\.dfm: 7 changes, 0 blocked') -and ($r.Out -match '\[1\] insert uGridWrite\.dfm tvOrdersPRICE:  -> TcxGridDBColumn PRICE') -and ($r.Out -match 'dry run: nothing written') -and (((Get-FileHash $dfm).Hash + (Get-FileHash $pas).Hash) -eq $h0)) $r.Out
  $plan = ([regex]::Match($r.Out, '# plan ([0-9a-f]{16})')).Groups[1].Value
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'C2 --json: one object; verb, mode dry-run, the same plan, 8 columns (1 existing + 7 new), the change set, not written' (($r.Code -eq 0) -and ($null -ne $j) -and ($j.verb -eq 'write-grid') -and ($j.mode -eq 'dry-run') -and ($j.plan -eq $plan) -and ($j.form -eq 'frmWrite') -and ($j.class -eq 'TcxGridDBTableView') -and ($j.table -eq 'ORDERS') -and (@($j.columns).Count -eq 8) -and ($j.columns[0].column -eq 'tvOrdersQTY') -and (-not $j.columns[0].new) -and ($j.columns[1].column -eq 'tvOrdersPRICE') -and $j.columns[1].new -and ($j.columns[1].propertiesClass -eq 'TcxSpinEditProperties') -and ($j.changeSet.direction -eq 'repo-to-dfm') -and ($j.changeSet.count -eq 7) -and ($j.written -eq $false) -and ($j.applied -eq 0) -and (@($j.backups).Count -eq 0)) $r.Out
  $r = Run @('--dfm', $dfm)
  Check 'C3 no --to: exit 2, nothing written' (($r.Code -eq 2) -and ($r.Out -match 'give the grid view')) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'tvNone')
  Check 'C4 a view the form does not have: exit 1' (($r.Code -eq 1) -and ($r.Out -match 'no grid view tvNone')) $r.Out
  $sel = Join-Path $work 'noplan.txt'
  [IO.File]::WriteAllText($sel, "1`r`n")
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--select', $sel)
  Check 'C5 a --select file without the plan line: exit 2, no file changed' (($r.Code -eq 2) -and ($r.Out -match 'has no line') -and (((Get-FileHash $dfm).Hash + (Get-FileHash $pas).Hash) -eq $h0)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--apply', '--dry-run')
  Check 'C6 --dry-run wins over --apply' (($r.Code -eq 0) -and ($r.Out -match 'dry run: nothing written') -and (((Get-FileHash $dfm).Hash + (Get-FileHash $pas).Hash) -eq $h0)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--apply')
  Check 'C7 --apply: 7 applied, the DFM and the unit written, a backup of each beside it' (($r.Code -eq 0) -and ($r.Out -match 'applied 7, written 2') -and (@(Get-ChildItem -LiteralPath $cli -Filter '*.before-write-dfm-*').Count -eq 2)) $r.Out
  $sel = Join-Path $work 'grid1.txt'
  $r = Run @('--dfm', $dfm, '--to', 'DBGrid1')
  $p1 = ([regex]::Match($r.Out, '# plan ([0-9a-f]{16})')).Groups[1].Value
  [IO.File]::WriteAllText($sel, "# plan $p1`r`nall`r`n")
  $r = Run @('--dfm', $dfm, '--to', 'DBGrid1', '--select', $sel, '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'C8 TDBGrid1 by --select all: mode select, 5 applied (the 2 unbound entries blocked), written' (($r.Code -eq 0) -and ($null -ne $j) -and ($j.mode -eq 'select') -and ($j.applied -eq 5) -and ($j.written -eq $true) -and ($j.changeSet.blocked -eq 2) -and (@($j.backups).Count -eq 1)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'DBGrid2', '--apply')
  Check 'C9 TDBGrid2 (no persistent columns): 6 applied, the remark says it showed every field before' (($r.Code -eq 0) -and ($r.Out -match 'applied 6, written 1') -and ($r.Out -match 'DBGrid2 had no persistent columns')) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders')
  Check 'C10 a second write has nothing to do' (($r.Code -eq 0) -and ($r.Out -match '0 changes, 0 blocked') -and ($r.Out -match 'tvOrders has a column for every field and entry of ORDERS already')) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--table', 'ORDER_TOTALS')
  Check 'C10b (1.65 FR165) --table ORDER_TOTALS: the internal-calc and the aggregate field are offered (2 changes, none blocked), the aggregate with its note (RED on 1.64: 0 changes)' (($r.Code -eq 0) -and ($r.Out -match '2 changes, 0 blocked') -and ($r.Out -match 'tvOrdersINTERNAL:  -> TcxGridDBColumn INTERNAL \(internal calculated\)') -and ($r.Out -match 'tvOrdersSUMQTY:  -> TcxGridDBColumn SUMQTY \(aggregate\)') -and ($r.Out -match 'every row shows the same value')) $r.Out

  # ---- part 2b (1.61 FR2-VIEWS-W): banded and layout views ----
  $viewsFix = Join-Path $Repo 'tests\fixtures\fieldrepo\gridviews'
  function NewViews($name) {
    $d = Join-Path $work $name
    [IO.Directory]::CreateDirectory($d) | Out-Null
    foreach ($f in 'uGridPlace.dfm', 'uGridPlace.pas', 'GridViewsLoad.dpr') { [IO.File]::Copy((Join-Path $viewsFix $f), (Join-Path $d $f), $true) }
    $d
  }
  $vw = NewViews 'views'
  $vdfm = Join-Path $vw 'uGridPlace.dfm'
  $vh0 = (Get-FileHash $vdfm).Hash
  $r = Run @('--dfm', $vdfm, '--to', 'bvOrders', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  $bq = if ($j) { @($j.columns | Where-Object { $_.column -eq 'bvOrdersQTY' })[0] } else { $null }
  Check 'C11 a banded view by --json: class, QTY new in Band2 col 1 with its Layout line, Band1 + Band2 added (Band2 in Band1), nothing written' (($r.Code -eq 0) -and ($null -ne $j) -and ($j.class -eq 'TcxGridDBBandedTableView') -and ($null -ne $bq) -and $bq.new -and ($bq.container -eq 'Band2') -and ($bq.colIndex -eq 1) -and ($bq.layout -eq 'Position.LineCount = 2') -and (@($j.containers).Count -eq 2) -and ($j.containers[0].name -eq 'Band1') -and ($j.containers[1].parent -eq 'Band1') -and ($j.written -eq $false) -and ((Get-FileHash $vdfm).Hash -eq $vh0)) $r.Out
  $r = Run @('--dfm', $vdfm, '--to', 'lvOrders', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  $lq = if ($j) { @($j.columns | Where-Object { $_.column -eq 'lvOrdersQTY' })[0] } else { $null }
  $li = if ($j) { @($j.columns | Where-Object { $_.column -eq 'lvOrdersSTATUS_ICON' })[0] } else { $null }
  Check 'C12 a layout view by --json: class, QTY new in lvOrdersGroup2, the group added; the unbound entry with a draw body gets its OnCustomDrawCell, nothing blocked (1.62 REV-GAP E1: the 1.61 WHY_LAYOUT_DRAW block was false and is gone)' (($r.Code -eq 0) -and ($null -ne $j) -and ($j.class -eq 'TcxGridDBLayoutView') -and ($null -ne $lq) -and ($lq.container -eq 'lvOrdersGroup2') -and (@($j.containers).Count -eq 1) -and ($j.containers[0].name -eq 'lvOrdersGroup2') -and ($j.changeSet.blocked -eq 0) -and ($null -ne $li) -and ($li.events[0].event -eq 'OnCustomDrawCell')) $r.Out
  $repo6 = Join-Path $work 'orders6.dlrepo'
  & { $ErrorActionPreference = 'Continue'; & $bin --make-repo6 $repo6 *> $null }
  $o6 = (& { $ErrorActionPreference = 'Continue'; & $Exe repo write-grid --repo $repo6 --dfm $vdfm --to bvOrders --table ORDERS 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  Check 'C13 negative control: a schema-6 repository is refused for a banded view (exit 1, run repo migrate --apply), no file changed' (($LASTEXITCODE -eq 1) -and ($o6 -match 'repo migrate --apply') -and ((Get-FileHash $vdfm).Hash -eq $vh0)) $o6
  $o6t = (& { $ErrorActionPreference = 'Continue'; & $Exe repo write-grid --repo $repo6 --dfm $dfm --to DBGrid2 --table ORDERS 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  Check 'C14 control: the same schema-6 repository still serves a TDBGrid (exit 0)' (($LASTEXITCODE -eq 0) -and ($o6t -match 'write-grid ORDERS -> DBGrid2')) $o6t
  $r = Run @('--dfm', $vdfm, '--to', 'bvOrders', '--apply')
  Check 'C15 --apply on the banded view writes the DFM and the unit' (($r.Code -eq 0) -and ($r.Out -match 'applied \d+, written 2')) $r.Out
  $r = Run @('--dfm', $vdfm, '--to', 'lvOrders', '--apply')
  Check 'C16 --apply on the layout view writes the DFM and the unit' (($r.Code -eq 0) -and ($r.Out -match 'applied \d+, written 2')) $r.Out
  $r = Run @('--dfm', $vdfm, '--to', 'bvOrders')
  Check 'C17 a second write on the banded view has nothing to do' (($r.Code -eq 0) -and ($r.Out -match '0 changes, 0 blocked')) $r.Out

  # ---- part 2c (1.62 GRIDPROP): --columns, the property rows of existing columns; P1 against the previous engine ----
  $gold = Join-Path $fix 'golden'
  foreach ($gf in 'p1-1.61-tvOrders.txt','p1-1.61-tvOrders.json','p1-1.61-DBGrid1.txt','p1-1.61-DBGrid1.json') {
    if (-not (Test-Path -LiteralPath (Join-Path $gold $gf))) { Write-Host "V160 FRWRITE: FAIL -- pinned golden missing: $gf" -ForegroundColor Red; exit 1 } }
  $pc = NewForm 'props'
  $pdfm = Join-Path $pc 'uGridWrite.dfm'
  function RunWith($exe, [string[]]$a) {
    $o = (& { $ErrorActionPreference = 'Continue'; & $exe repo write-grid --repo $repoFile @a 2>&1 | ForEach-Object { "$_" } }) -join "`n"
    [pscustomobject]@{ Out = $o; Code = $LASTEXITCODE }
  }
  function Strip($json) { $o = $json | ConvertFrom-Json -AsHashtable | ForEach-Object { $_ }; foreach ($k in 'selection', 'propertyChanges', 'dfmText') { $o.Remove($k) }; $o | ConvertTo-Json -Depth 30 -Compress }
  function Norm([string]$s) {
    $s = $s.Replace("`r`n", "`n").Replace($pdfm, '<DFM>').Replace($pdfm.Replace('\', '\\'), '<DFM>')
    # the plan hash is a hash OVER the dfm path (measured: the same dfm in two folders gives two hashes), so it cannot be pinned
    $s = $s -replace '(?m)^# plan [0-9a-f]+', '# plan <HASH>' -replace '"plan":"[0-9a-f]+"', '"plan":"<HASH>"'
    (($s -split "`n") | Where-Object { $_ -notmatch '^\(loaded defaults' }) -join "`n"
  }
  foreach ($v in 'tvOrders', 'DBGrid1') {
    $gt = Norm (Get-Content -LiteralPath (Join-Path $gold "p1-1.61-$v.txt") -Raw)
    $gj = Norm (Get-Content -LiteralPath (Join-Path $gold "p1-1.61-$v.json") -Raw)
    $new = RunWith $Exe @('--dfm', $pdfm, '--to', $v)
    $nj = RunWith $Exe @('--dfm', $pdfm, '--to', $v, '--json')
    $nt = (Norm $new.Out).TrimEnd("`n"); $gt = $gt.TrimEnd("`n"); $njn = (Norm $nj.Out).TrimEnd("`n"); $gj = $gj.TrimEnd("`n")
    $nk = $null; try { $nk = $nj.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
    Check "P1 $v without --columns: the text is the 1.61 engine's (pinned golden) byte for byte; the JSON too, apart from the three new keys (empty)" (($new.Code -eq 0) -and ($nt -eq $gt) -and ($null -ne $nk) -and (@($nk.selection).Count -eq 0) -and (@($nk.propertyChanges).Count -eq 0) -and (@($nk.dfmText).Count -eq 0) -and ((Strip $njn) -eq (Strip $gj))) "golden:`n$gt`nnew:`n$nt"
    # positive control: the comparison is CAPABLE of failing -- a golden with one byte changed must differ from the same output
    Check "P1c $v positive control: a golden changed by one character is NOT equal to the engine output (text and JSON)" (($nt -ne ($gt + 'x')) -and ($nt -ne $gt.Replace('write-grid', 'write-gri')) -and ((Strip $njn) -ne (Strip ($gj.Replace('"verb"', '"verbX"'))))) 'the comparison cannot fail'
  }
  $r = Run @('--dfm', $pdfm, '--to', 'tvOrders', '--columns', 'tvNope')
  Check 'P12 --columns naming a column the view lacks: exit 2, the message lists its columns' (($r.Code -eq 2) -and ($r.Out -match 'has no column tvNope; its columns: tvOrdersQTY')) $r.Out
  $r = Run @('--dfm', $pdfm, '--to', 'tvOrders', '--columns', 'tvOrdersQTY', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  $pr = if ($j) { @($j.propertyChanges) } else { @() }
  Check 'P2 --columns tvOrdersQTY --json: the selection, one Caption row Quantity -> Qty from DL_FIELDS_INFO.DISPLAY_LABEL (id 8, unchecked), dfmText of the column' (($r.Code -eq 0) -and ($null -ne $j) -and (@($j.selection) -join ',') -eq 'tvOrdersQTY' -and ($pr.Count -eq 1) -and ($pr[0].id -eq 8) -and ($pr[0].property -eq 'Caption') -and ($pr[0].current -eq 'Quantity') -and ($pr[0].repository -eq 'Qty') -and ($pr[0].source -eq 'DL_FIELDS_INFO.DISPLAY_LABEL') -and (-not $j.changeSet.changes[7].checked) -and (@($j.dfmText | Where-Object { $_.object -eq 'tvOrdersQTY' }).Count -eq 1)) $r.Out
  $pplan = if ($j) { $j.plan } else { '' }
  $h0 = (Get-FileHash $pdfm).Hash
  $r = Run @('--dfm', $pdfm, '--to', 'tvOrders', '--columns', 'tvOrdersQTY', '--apply', '--dry-run')
  Check 'P9a --dry-run still wins' (($r.Code -eq 0) -and ((Get-FileHash $pdfm).Hash -eq $h0)) $r.Out
  $sel = Join-Path $work 'props.txt'
  [IO.File]::WriteAllText($sel, "# plan $pplan`r`n8`r`n")
  $r = Run @('--dfm', $pdfm, '--to', 'tvOrders', '--columns', 'tvOrdersQTY', '--select', $sel)
  Check 'P2b --select the property row alone: applied 1, only the DFM written (the unit has nothing to change), Caption now Qty' (($r.Code -eq 0) -and ($r.Out -match 'applied 1, written 1') -and ((Get-Content -LiteralPath $pdfm -Raw) -match "Caption = 'Qty'") -and ((Get-Content -LiteralPath $pdfm -Raw) -notmatch "Quantity")) $r.Out
  $p9 = NewForm 'props9'
  $r = Run @('--dfm', (Join-Path $p9 'uGridWrite.dfm'), '--to', 'tvOrders', '--columns', 'tvOrdersQTY', '--apply')
  Check 'P9 --apply with --columns writes the 7 inserts only: the Caption stays Quantity' (($r.Code -eq 0) -and ($r.Out -match 'applied 7, written 2') -and ((Get-Content -LiteralPath (Join-Path $p9 'uGridWrite.dfm') -Raw) -match "Caption = 'Quantity'")) $r.Out
  $pl = NewForm 'propload'
  $pldfm = Join-Path $pl 'uGridWrite.dfm'
  foreach ($pair in @(@('tvOrders', 'tvOrdersQTY'), @('DBGrid1', 'ID'))) {
    $d = Run @('--dfm', $pldfm, '--to', $pair[0], '--columns', $pair[1])
    $pp = ([regex]::Match($d.Out, '# plan ([0-9a-f]{16})')).Groups[1].Value
    $f = Join-Path $work "all-$($pair[0]).txt"
    [IO.File]::WriteAllText($f, "# plan $pp`r`nall`r`n")
    $r = Run @('--dfm', $pldfm, '--to', $pair[0], '--columns', $pair[1], '--select', $f)
    Check "P11a --select all on $($pair[0]) --columns $($pair[1]): the inserts and the property row written" (($r.Code -eq 0) -and ($r.Out -match 'applied \d+, written')) $r.Out
  }

  if ($SkipForm) {
    if ($script:bad -gt 0) { Write-Host "V160 FRWRITE: FAIL -- $($script:bad) check(s)" -ForegroundColor Red; exit 1 }
    Write-Host 'V160 FRWRITE: PASS (unit tests and CLI only: -SkipForm)' -ForegroundColor Green; exit 0
  }
  # ---- part 3: the written form compiles and LOADS (dcc64 + DevExpress) ----
  $formBat = Join-Path $Repo 'build\_build_fieldrepo_gridwrite_form_local.bat'
  function BuildForm($dir) {
    $l = Join-Path $dir 'b.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $formBat + '" "' + $dir + '" > "' + $l + '" 2>&1"') -Wait -NoNewWindow
    $t = Get-Content -LiteralPath $l -Raw
    if ($t -notmatch 'BUILD_EXITCODE=0') { return 'BUILD FAILED ' + (($t -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 3) -join ' / ') }
    (& { $ErrorActionPreference = 'Continue'; & (Join-Path $dir 'GridWriteLoad.exe') 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  }
  $before = BuildForm (NewForm 'load0')
  Check 'F1 control: the fixture form loads; 1 cxGrid column, DBGrid1 one column, DBGrid2 none' (($before -match 'LOADED$') -and ($before -match '(?m)^tvOrders\|TcxGridDBTableView\|items=1\r?$') -and ($before -match '(?m)^DBGrid1\|TDBGrid\|columns=1\|state=customized\r?$') -and ($before -match '(?m)^DBGrid2\|TDBGrid\|columns=\d+\|state=default\r?$')) $before
  $after = BuildForm $cli
  Check 'F2 the form the CLI wrote compiles and loads: 8 cxGrid columns, 6 in each TDBGrid' (($after -match 'LOADED$') -and ($after -match '(?m)^tvOrders\|TcxGridDBTableView\|items=8\r?$') -and ($after -match '(?m)^DBGrid1\|TDBGrid\|columns=6\|state=customized\r?$') -and ($after -match '(?m)^DBGrid2\|TDBGrid\|columns=6\|state=customized\r?$')) $after
  $qty = ($before -split "`n" | Where-Object { $_ -match '^  tvOrdersQTY\|' }) -join ''
  Check 'F3 the existing column is as before (field, caption, width, editor)' (($qty -ne '') -and ($after -match [regex]::Escape($qty.TrimEnd("`r")))) "$qty"
  Check 'F4 the new columns: repository order, field, caption, width, the stored editor, published' (($after -match '(?ms)^  tvOrdersQTY\|.*^  tvOrdersPRICE\|TcxGridDBColumn\|PRICE\|caption=Price\|width=72\|editor=TcxSpinEditProperties\|text=>x\|draw=\|published=TRUE\r?$.*^  tvOrdersID\|TcxGridDBColumn\|ID\|caption=Id\|width=40\|') -and ($after -match '(?m)^  tvOrdersTOTAL\|TcxGridDBColumn\|TOTAL\|caption=Total\|') -and ($after -match '(?m)^  tvOrdersSTATUS_NAME\|TcxGridDBColumn\|STATUS_NAME\|caption=Status\|')) $after
  Check 'F5 the unbound entries: no field, the generated handlers are assigned and the text one RUNS' (($after -match '(?m)^  tvOrdersSTATUS_ICON\|TcxGridDBColumn\|\|caption=State\|width=24\|editor=\|text=>x\|draw=tvOrdersSTATUS_ICONCustomDrawCell\|published=TRUE\r?$') -and ($after -match '(?m)^  tvOrdersLABEL_TEXT\|TcxGridDBColumn\|\|caption=Label\|width=80\|editor=\|text=tvOrdersLABEL_TEXTGetDisplayText><x>\|draw=\|published=TRUE\r?$')) $after
  Check 'F6 TDBGrid columns: the ID item kept, the new ones after it with caption and width' (($after -match '(?ms)^DBGrid1\|.*?^  0\|ID\|caption=ID\|width=40\r?$\s+^  1\|QTY\|caption=Qty\|') -and ($after -match '(?ms)^DBGrid2\|.*?^  0\|ID\|caption=Id\|width=40\r?$')) $after
  # 1.61 FR2-VIEWS-W: the banded and layout form, before and after the CLI wrote it
  $viewsBat = Join-Path $Repo 'build\_build_fieldrepo_gridviews_form_local.bat'
  function BuildViews($dir) {
    $l = Join-Path $dir 'b.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $viewsBat + '" "' + $dir + '" > "' + $l + '" 2>&1"') -Wait -NoNewWindow
    $t = Get-Content -LiteralPath $l -Raw
    if ($t -notmatch 'BUILD_EXITCODE=0') { return 'BUILD FAILED ' + (($t -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 3) -join ' / ') }
    (& { $ErrorActionPreference = 'Continue'; & (Join-Path $dir 'GridViewsLoad.exe') 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  }
  $vb = BuildViews (NewViews 'vload0')
  Check 'F7 control: the banded / layout fixture form loads; 1 band, 1 banded column in band 0, 1 layout item in lvOrdersGroup1' (($vb -match 'LOADED$') -and ($vb -match '(?m)^bvOrders\|TcxGridDBBandedTableView\|bands=1\|items=1\r?$') -and ($vb -match '(?m)^  bvOrdersID\|TcxGridDBBandedColumn\|ID\|band=0\|') -and ($vb -match '(?m)^lvOrders\|TcxGridDBLayoutView\|items=1\r?$') -and ($vb -match '(?m)^  lvOrdersID\|TcxGridDBLayoutViewItem\|ID\|layoutitem=lvOrdersLayoutItem1\|group=lvOrdersGroup1\|')) $vb
  $va = BuildViews $vw
  Check 'F8 the banded / layout form the CLI wrote compiles and loads: 3 bands (Band2 in Band1), QTY in band 2 with LineCount 2 (DevExpress compacts the lone ColIndex 1 to 0 on load; the DFM bytes are asserted in GridWriteTests B7), published' (($va -match 'LOADED$') -and ($va -match '(?m)^bvOrders\|TcxGridDBBandedTableView\|bands=3\|') -and ($va -match '(?m)^  band1\|caption=Amounts\|') -and ($va -match '(?m)^  band2\|caption=Detail\|width=80\|parent=1\r?$') -and ($va -match '(?m)^  bvOrdersQTY\|TcxGridDBBandedColumn\|QTY\|band=2\|col=\d\|row=0\|lines=2\|published=TRUE\r?$') -and ($va -match '(?m)^  bvOrdersID\|TcxGridDBBandedColumn\|ID\|band=0\|col=0\|row=0\|')) $va
  Check 'F9 the layout view: QTY has its layout item in the new group lvOrdersGroup2, published; the old item keeps its group' (($va -match '(?m)^  lvOrdersQTY\|TcxGridDBLayoutViewItem\|QTY\|layoutitem=lvOrdersLayoutItem2\|group=lvOrdersGroup2\|published=TRUE\r?$') -and ($va -match '(?m)^  lvOrdersID\|TcxGridDBLayoutViewItem\|ID\|layoutitem=lvOrdersLayoutItem1\|group=lvOrdersGroup1\|')) $va
  # 1.62 GRIDPROP: a band-less column is placed; the previous engine's band-less write is the DevExpress control
  Check 'F10 (1.62) the column the repository places in no band (NOTE) is placed in band 0 after the last column, has a band and is shown' (($va -match '(?m)^  bvOrdersNOTE\|TcxGridDBBandedColumn\|NOTE\|band=0\|col=[1-9]\d*\|row=0\|') -and ($va -match '(?m)^  shown\|bvOrdersNOTE\|hasband=TRUE\|visible=TRUE\|visibleindex=\d+\r?$')) $va
  $v61 = NewViews 'vload61'
  $o61 = (& { $ErrorActionPreference = 'Continue'; & $Exe repo write-grid --repo $repoFile --dfm (Join-Path $v61 'uGridPlace.dfm') --to bvOrders --apply 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  $d61 = Join-Path $v61 'uGridPlace.dfm'
  $t61 = [IO.File]::ReadAllText($d61)
  $t61 = [regex]::Replace($t61, "(?s)(object bvOrdersNOTE: TcxGridDBBandedColumn\r\n(?:(?!\s+end\r\n).)*?)\s+Position\.BandIndex = 0\r\n\s+Position\.ColIndex = \d+\r\n", "`$1`r`n")
  [IO.File]::WriteAllText($d61, $t61, [Text.Encoding]::ASCII)
  $vb61 = BuildViews $v61
  Check 'F10b control (the DevExpress fact): the same column with its Position lines taken out (as 1.61 wrote it) loads with no band and is not shown' (($t61 -match 'object bvOrdersNOTE') -and ($vb61 -match 'LOADED$') -and ($vb61 -match '(?m)^  shown\|bvOrdersNOTE\|hasband=FALSE\|visible=TRUE\|visibleindex=-1\r?$')) "$o61`n$vb61"
  $pa = BuildForm $pl
  Check 'P11 the form with the property changes compiles and loads: tvOrdersQTY caption Qty (was Quantity), DBGrid1 item 0 title Id' (($pa -match 'LOADED$') -and ($pa -match '(?m)^  tvOrdersQTY\|TcxGridDBColumn\|QTY\|caption=Qty\|') -and ($pa -match '(?ms)^DBGrid1\|.*?^  0\|ID\|caption=Id\|width=40\r?$')) $pa
  if ($script:bad -gt 0) { Write-Host "V160 FRWRITE: FAIL -- $($script:bad) check(s)" -ForegroundColor Red; exit 1 }
  Write-Host 'V160 FRWRITE: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
