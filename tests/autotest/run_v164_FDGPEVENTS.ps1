<#
.SYNOPSIS
  run_v164_FDGPEVENTS.ps1 -- `repo gen-events` into an FDGridProvider TFDGPGridTableView (1.64 lane FR-TAILS item 1).
.DESCRIPTION
  PART 1  the unit tests (tests\fieldrepo\EventGenTests.dpr, cases FG* on tests\fixtures\fieldrepo\eventgen-fdgp; the
          whole runner must be green, run_v161_FR2EVENTS.ps1 runs it too).
  PART 2  the CLI on a copy of the fixture: dry run (the table from DescribeKey, the provider class, 5 changes / 2
          blocked), --apply, a second run adds nothing.
  PART 3  the written form COMPILES (dcc64 + DevExpress + FDGridProvider) and LOADS, before and after, and the
          generated handlers RUN on a memtable attached to the view: OnGetDisplayText reads QTY through FieldValue,
          OnGetDataText reads NOTE through the view data's record of ARecordIndex (Null -> '-').
  A MISSING Delphi toolchain, test exe, engine or FDGridProvider source tree is a FAIL here, never a skip.
  FDGridProvider (and ORM3 COMMON\Flat, which it uses) are compiled from source READ ONLY: every dcu goes to the
  copy's dcu folder.
.PARAMETER Exe
  drag-lint.exe for part 2 (default: src\cli\Win64\Debug\drag-lint.exe of this checkout).
#>
param([string]$Repo, [string]$Exe, [switch]$SkipBuild, [switch]$SkipForm)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
Write-Host '== v164 FDGPEVENTS: repo gen-events into a TFDGPGridTableView ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_eventgen_tests_local.bat'
$formBat = Join-Path $Repo 'build\_build_fieldrepo_eventgen_fdgp_form_local.bat'
$fdgp = if ($env:FDGP_ROOT) { $env:FDGP_ROOT } else { 'C:\Projects\FDGridProvider' }
$work = Join-Path $env:TEMP "drag-lint-v164-fdgpevents-$PID"
$bin = Join-Path $work 'EventGenTests.exe'
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:bad = 0
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:bad++ }
}
try {
  if (-not (Test-Path -LiteralPath (Join-Path $fdgp 'Source\FDGP.GridView.pas'))) {
    Write-Host "V164 FDGPEVENTS: FAIL -- FDGridProvider sources not found: $fdgp (set FDGP_ROOT)" -ForegroundColor Red; exit 1 }
  # ---- part 1: unit tests ----
  if ($SkipBuild) { $bin = Join-Path $Repo 'tests\fieldrepo\EventGenTests.exe' }
  else {
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $work + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "V164 FDGPEVENTS: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red; exit 1 }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "V164 FDGPEVENTS: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin (Join-Path $Repo 'tests\fixtures\fieldrepo\eventgen') *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  $fg = @(Select-String -LiteralPath $log -Pattern '^PASS FG\d+').Count
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  Check 'U1 the unit tests: no FAIL / SKIP, a SUMMARY line with fail=0, the 13 FG cases passed' (($code -eq 0) -and $sum -and ($sum.Line -match 'fail=0\b') -and ($fg -eq 13) -and (@(Select-String -LiteralPath $log -Pattern '^SKIP').Count -eq 0)) "$($sum.Line) FG=$fg"

  # ---- part 2: the CLI ----
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V164 FDGPEVENTS: FAIL -- engine not found: $Exe" -ForegroundColor Red; exit 1 }
  $fix = Join-Path $Repo 'tests\fixtures\fieldrepo\eventgen-fdgp'
  function NewForm($name) {
    $d = Join-Path $work $name
    [IO.Directory]::CreateDirectory($d) | Out-Null
    foreach ($f in 'uEventGenFdgp.dfm', 'uEventGenFdgp.pas', 'EventGenFdgpLoad.dpr') { [IO.File]::Copy((Join-Path $fix $f), (Join-Path $d $f), $true) }
    $d
  }
  $repoFile = Join-Path $work 'orders-fdgp.dlrepo'
  $mk = (& { $ErrorActionPreference = 'Continue'; & $bin --make-repo-fdgp $repoFile 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  Check 'C0 the repository of the FDGP rows is made' (Test-Path -LiteralPath $repoFile) $mk
  function Run([string[]]$a) {
    $o = (& { $ErrorActionPreference = 'Continue'; & $Exe repo gen-events --repo $repoFile @a 2>&1 | ForEach-Object { "$_" } }) -join "`n"
    [pscustomobject]@{ Out = $o; Code = $LASTEXITCODE }
  }
  $cli = NewForm 'cli'
  $dfm = Join-Path $cli 'uEventGenFdgp.dfm'
  $pas = Join-Path $cli 'uEventGenFdgp.pas'
  function Hashes { (Get-FileHash $dfm).Hash + (Get-FileHash $pas).Hash }
  $h0 = Hashes
  $r = Run @('--dfm', $dfm, '--to', 'fvOrders')
  Check 'C1 dry run, no --table: the table from DescribeKey, the provider class, 5 changes / 2 blocked, the QTY handler, the PRICE remark, nothing written' (($r.Code -eq 0) -and ($r.Out -match 'gen-events ORDERS -> fvOrders \(TFDGPGridTableView, layout DBTable\) in uEventGenFdgp\.dfm: 5 changes, 2 blocked') -and ($r.Out -match 'fvOrdersQTYGetDisplayText') -and ($r.Out -match 'fvOrdersPRICE\.OnGetDisplayText is assigned to fvOrdersPRICEGetDisplayText already: not replaced') -and ($r.Out -match 'dry run: nothing written') -and ((Hashes) -eq $h0)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'fvOrders', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'C2 --json: class TFDGPGridTableView, layout DBTable, table ORDERS, 3 handlers' (($r.Code -eq 0) -and ($null -ne $j) -and ($j.class -eq 'TFDGPGridTableView') -and ($j.layout -eq 'DBTable') -and ($j.table -eq 'ORDERS') -and (@($j.handlers).Count -eq 3)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'fvOrders', '--apply')
  Check 'C3 --apply: 3 applied, the DFM and the unit written, a backup of each' (($r.Code -eq 0) -and ($r.Out -match 'applied 3, written 2') -and (@(Get-ChildItem -LiteralPath $cli -Filter '*.before-write-dfm-*').Count -eq 2)) $r.Out
  $h1 = Hashes
  $r = Run @('--dfm', $dfm, '--to', 'fvOrders', '--apply')
  Check 'C4 a second run adds nothing: 2 changes, both blocked, no file changed' (($r.Code -eq 0) -and ($r.Out -match '2 changes, 2 blocked') -and ($r.Out -match 'applied 0, written 0') -and ((Hashes) -eq $h1)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'cxGrid1')
  Check 'C5 a TcxGrid is still refused: exit 1' (($r.Code -eq 1) -and ($r.Out -match 'is a TcxGrid, not a TcxGridDBTableView')) $r.Out

  if ($SkipForm) {
    if ($script:bad -gt 0) { Write-Host "V164 FDGPEVENTS: FAIL -- $($script:bad) check(s)" -ForegroundColor Red; exit 1 }
    Write-Host 'V164 FDGPEVENTS: PASS (unit tests and CLI only: -SkipForm)' -ForegroundColor Green; exit 0
  }
  # ---- part 3: the written form compiles, LOADS and its handlers run ----
  function BuildForm($dir) {
    $l = Join-Path $dir 'b.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $formBat + '" "' + $dir + '" > "' + $l + '" 2>&1"') -Wait -NoNewWindow
    $t = Get-Content -LiteralPath $l -Raw
    if ($t -notmatch 'BUILD_EXITCODE=0') { return 'BUILD FAILED ' + (($t -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 3) -join ' / ') }
    (& { $ErrorActionPreference = 'Continue'; & (Join-Path $dir 'EventGenFdgpLoad.exe') 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  }
  $before = BuildForm (NewForm 'load0')
  Check 'F1 control: the fixture form loads with 2 records; QTY has no handler, PRICE its hand-written one' (($before -match 'LOADED$') -and ($before -match 'records=2') -and ($before -match '(?m)^  fvOrdersQTY\|text=>x>x\|data=>abc>abc\|draw=\r?$') -and ($before -match '(?m)^  fvOrdersPRICE\|text=fvOrdersPRICEGetDisplayText>hand>hand\|')) $before
  $after = BuildForm $cli
  Check 'F2 the form the CLI wrote compiles and loads' ($after -match 'LOADED$') $after
  Check 'F3 QTY: the generated OnGetDisplayText RUNS on the provider row (12 -> <12>, 3 -> <3>), OnCustomDrawCell assigned' ($after -match '(?m)^  fvOrdersQTY\|text=fvOrdersQTYGetDisplayText><12>><3>\|data=>abc>abc\|draw=fvOrdersQTYCustomDrawCell\r?$') $after
  Check 'F4 NOTE: the generated OnGetDataText RUNS through the record index (n -> N, Null -> -)' ($after -match '(?m)^  fvOrdersNOTE\|text=>x>x\|data=fvOrdersNOTEGetDataText>N>-\|draw=\r?$') $after
  Check 'F5 PRICE keeps its hand-written handler; ID (two bodies, blocked) has none' (($after -match '(?m)^  fvOrdersPRICE\|text=fvOrdersPRICEGetDisplayText>hand>hand\|') -and ($after -match '(?m)^  fvOrdersID\|text=>x>x\|data=>abc>abc\|draw=\r?$')) $after
  if ($script:bad -gt 0) { Write-Host "V164 FDGPEVENTS: FAIL -- $($script:bad) check(s)" -ForegroundColor Red; exit 1 }
  Write-Host 'V164 FDGPEVENTS: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
