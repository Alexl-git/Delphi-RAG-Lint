#Requires -Version 7.3
<#
  run_v161_FR2EVENTS.ps1 -- `repo gen-events` (1.61 lane FR2-EVENTS): the stored code of grid column events
  (OnGetDisplayText, OnCustomDrawCell, OnGetDataText, OnGetProperties, OnGetCellHint) into new handlers of a form.
  (tests\fieldrepo\EventGenTests.dpr; unit DRagLint.FieldRepo.EventGen on tests\fixtures\fieldrepo\eventgen.)

  A MISSING Delphi toolchain, test exe or engine is a FAIL here, never a skip. Exit 0 only when every part passes.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -Exe        drag-lint.exe for part 2 (default: src\cli\Win64\Debug\drag-lint.exe of this checkout)
    -SkipBuild  run the test exe already on disk (tests\fieldrepo\EventGenTests.exe)
    -SkipForm   leave out part 3 (a machine without DevExpress)

  PART 1  the unit tests: plans, refusals, renderings, the repository rows and the applied BYTES.
  PART 2  the CLI on a copy of the fixture and a schema-7 repository: dry run (text, JSON), usage errors, --apply,
          --select, a second run that adds nothing.
  PART 3  the written form COMPILES (dcc64) and LOADS, and the generated handlers RUN: a dry run proves the plan,
          never the bytes.
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Exe = '',
      [switch]$SkipBuild,
      [switch]$SkipForm)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
Write-Host '== v161 FR2-EVENTS: repo gen-events ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_eventgen_tests_local.bat'
$work = Join-Path $env:TEMP "drag-lint-v161-fr2events-$PID"
$bin = Join-Path $work 'EventGenTests.exe'
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:bad = 0
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:bad++ }
}
try {
  # ---- part 1: unit tests ----
  if ($SkipBuild) { $bin = Join-Path $Repo 'tests\fieldrepo\EventGenTests.exe' }
  else {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "V161 FR2EVENTS: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $work + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "V161 FR2EVENTS: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red
      exit 1
    }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "V161 FR2EVENTS: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $fix = Join-Path $Repo 'tests\fixtures\fieldrepo\eventgen'
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin $fix *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  if (@(Select-String -LiteralPath $log -Pattern '^SKIP').Count -gt 0) { Write-Host 'V161 FR2EVENTS: FAIL -- a SKIP line: a skipped check is a vanished regression pin' -ForegroundColor Red; exit 1 }
  if (-not $sum) { Write-Host 'V161 FR2EVENTS: FAIL -- no SUMMARY line (the runner crashed)' -ForegroundColor Red; exit 1 }
  Write-Host "  $($sum.Line)"
  if (($code -ne 0) -or ($sum.Line -notmatch 'fail=0\b')) { Write-Host 'V161 FR2EVENTS: FAIL (unit tests)' -ForegroundColor Red; exit 1 }

  # ---- part 2: the CLI ----
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V161 FR2EVENTS: FAIL -- engine not found: $Exe" -ForegroundColor Red; exit 1 }
  function NewForm($name) {
    $d = Join-Path $work $name
    [IO.Directory]::CreateDirectory($d) | Out-Null
    foreach ($f in 'uEventGen.dfm', 'uEventGen.pas', 'EventGenLoad.dpr') { [IO.File]::Copy((Join-Path $fix $f), (Join-Path $d $f), $true) }
    $d
  }
  $repoFile = Join-Path $work 'orders.dlrepo'
  $mk = (& { $ErrorActionPreference = 'Continue'; & $bin --make-repo $repoFile 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  Check 'C0 the schema-7 repository of the fixture rows is made' (Test-Path -LiteralPath $repoFile) $mk
  function Run([string[]]$a) {
    $o = (& { $ErrorActionPreference = 'Continue'; & $Exe repo gen-events --repo $repoFile @a 2>&1 | ForEach-Object { "$_" } }) -join "`n"
    [pscustomobject]@{ Out = $o; Code = $LASTEXITCODE }
  }
  $cli = NewForm 'cli'
  $dfm = Join-Path $cli 'uEventGen.dfm'
  $pas = Join-Path $cli 'uEventGen.pas'
  function Hashes { (Get-FileHash $dfm).Hash + (Get-FileHash $pas).Hash }
  $h0 = Hashes
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders')
  Check 'C1 dry run: exit 0, the plan line, 5 changes / 2 blocked, the QTY handler, the PRICE remark, the dry-run line, no file changed' (($r.Code -eq 0) -and ($r.Out -match '(?m)^# plan [0-9a-f]{16}\r?$') -and ($r.Out -match 'gen-events ORDERS -> tvOrders \(TcxGridDBTableView, layout DBTable\) in uEventGen\.dfm: 5 changes, 2 blocked') -and ($r.Out -match 'tvOrdersQTYGetDisplayText') -and ($r.Out -match 'tvOrdersPRICE\.OnGetDisplayText is assigned to tvOrdersPRICEGetDisplayText already: not replaced') -and ($r.Out -match 'dry run: nothing written') -and ((Hashes) -eq $h0)) $r.Out
  $plan = ([regex]::Match($r.Out, '# plan ([0-9a-f]{16})')).Groups[1].Value
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'C2 --json: one object; verb, mode dry-run, the same plan, layout, 3 handlers, 5 changes, not written' (($r.Code -eq 0) -and ($null -ne $j) -and ($j.verb -eq 'gen-events') -and ($j.mode -eq 'dry-run') -and ($j.plan -eq $plan) -and ($j.form -eq 'frmEvents') -and ($j.class -eq 'TcxGridDBTableView') -and ($j.layout -eq 'DBTable') -and ($j.table -eq 'ORDERS') -and (@($j.handlers).Count -eq 3) -and ($j.handlers[0].handler -eq 'tvOrdersQTYGetDisplayText') -and ($j.changeSet.count -eq 5) -and ($j.changeSet.blocked -eq 2) -and ($j.written -eq $false) -and ($j.applied -eq 0) -and (@($j.backups).Count -eq 0)) $r.Out
  $r = Run @('--dfm', $dfm)
  Check 'C3 no --to: exit 2, nothing written' (($r.Code -eq 2) -and ($r.Out -match 'give the grid view') -and ((Hashes) -eq $h0)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'tvNone')
  Check 'C4 a view the form does not have: exit 1' (($r.Code -eq 1) -and ($r.Out -match 'no grid view tvNone')) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'cxGrid1')
  Check 'C5 a component that is no grid view: exit 1' (($r.Code -eq 1) -and ($r.Out -match 'is a TcxGrid, not a TcxGridDBTableView')) $r.Out
  $sel = Join-Path $work 'noplan.txt'
  [IO.File]::WriteAllText($sel, "1`r`n")
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--select', $sel)
  Check 'C6 a --select file without the plan line: exit 2, no file changed' (($r.Code -eq 2) -and ($r.Out -match 'has no line') -and ((Hashes) -eq $h0)) $r.Out
  [IO.File]::WriteAllText($sel, "# plan $plan`r`n3`r`n")
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--select', $sel)
  Check 'C7 a --select file naming a blocked id: exit 2, no file changed' (($r.Code -eq 2) -and ((Hashes) -eq $h0)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--apply', '--dry-run')
  Check 'C8 --dry-run wins over --apply' (($r.Code -eq 0) -and ($r.Out -match 'dry run: nothing written') -and ((Hashes) -eq $h0)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--apply')
  Check 'C9 --apply: 3 applied, the DFM and the unit written, a backup of each beside it' (($r.Code -eq 0) -and ($r.Out -match 'applied 3, written 2') -and (@(Get-ChildItem -LiteralPath $cli -Filter '*.before-write-dfm-*').Count -eq 2)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'bvOrders')
  $p1 = ([regex]::Match($r.Out, '# plan ([0-9a-f]{16})')).Groups[1].Value
  [IO.File]::WriteAllText($sel, "# plan $p1`r`nall`r`n")
  $r = Run @('--dfm', $dfm, '--to', 'bvOrders', '--select', $sel, '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'C10 the banded view by --select all: layout DBBanded, mode select, 1 applied (OnGetCellHint), written' (($r.Code -eq 0) -and ($null -ne $j) -and ($j.layout -eq 'DBBanded') -and ($j.mode -eq 'select') -and ($j.applied -eq 1) -and ($j.written -eq $true) -and ($j.handlers[0].handler -eq 'bvOrdersQTYGetCellHint')) $r.Out
  $h1 = Hashes
  $r = Run @('--dfm', $dfm, '--to', 'tvOrders', '--apply')
  Check 'C11 a second run adds nothing: only the 2 blocked changes, the new handlers reported as assigned, no file changed' (($r.Code -eq 0) -and ($r.Out -match '2 changes, 2 blocked') -and ($r.Out -match 'applied 0, written 0') -and ($r.Out -match 'tvOrdersQTY\.OnCustomDrawCell is assigned to tvOrdersQTYCustomDrawCell already') -and ((Hashes) -eq $h1)) $r.Out
  $r = & { $ErrorActionPreference = 'Continue'; & $Exe repo gen-events --repo (Join-Path $work 'none.dlrepo') --dfm $dfm --to tvOrders 2>&1 | ForEach-Object { "$_" } }
  Check 'C12 a repository that does not exist: exit 1' (($LASTEXITCODE -eq 1) -and (($r -join "`n") -match 'does not exist')) ($r -join "`n")
  # REV-FR 1.63: the layout view -- items placed under a group and an auto-created group, OnCustomDrawCell not blocked
  $r = Run @('--dfm', $dfm, '--to', 'lvOrders', '--apply')
  Check 'C13 the layout view: layout DBLayout, both items, 2 applied, OnCustomDrawCell generated' (($r.Code -eq 0) -and ($r.Out -match 'layout DBLayout') -and ($r.Out -match 'applied 2, written 2') -and ($r.Out -match 'lvOrdersQTYCustomDrawCell') -and ($r.Out -match 'lvOrdersNOTEGetDataText')) $r.Out

  if ($SkipForm) {
    if ($script:bad -gt 0) { Write-Host "V161 FR2EVENTS: FAIL -- $($script:bad) check(s)" -ForegroundColor Red; exit 1 }
    Write-Host 'V161 FR2EVENTS: PASS (unit tests and CLI only: -SkipForm)' -ForegroundColor Green; exit 0
  }
  # ---- part 3: the written form compiles, LOADS and its handlers run (dcc64 + DevExpress) ----
  $formBat = Join-Path $Repo 'build\_build_fieldrepo_eventgen_form_local.bat'
  function BuildForm($dir) {
    $l = Join-Path $dir 'b.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $formBat + '" "' + $dir + '" > "' + $l + '" 2>&1"') -Wait -NoNewWindow
    $t = Get-Content -LiteralPath $l -Raw
    if ($t -notmatch 'BUILD_EXITCODE=0') { return 'BUILD FAILED ' + (($t -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 3) -join ' / ') }
    (& { $ErrorActionPreference = 'Continue'; & (Join-Path $dir 'EventGenLoad.exe') 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  }
  $before = BuildForm (NewForm 'load0')
  Check 'F1 control: the fixture form loads; QTY has no handler, PRICE its hand-written one' (($before -match 'LOADED$') -and ($before -match '(?m)^  tvOrdersQTY\|text=>x\|data=>abc\|draw=\|hint=>\r?$') -and ($before -match '(?m)^  tvOrdersPRICE\|text=tvOrdersPRICEGetDisplayText>hand\|') -and ($before -match '(?m)^  lvOrdersQTY\|text=>x\|data=>abc\|draw=\|hint=>\r?$')) $before
  $after = BuildForm $cli
  Check 'F2 the form the CLI wrote compiles and loads' ($after -match 'LOADED$') $after
  Check 'F3 QTY: the generated OnGetDisplayText RUNS (x -> <x>), OnCustomDrawCell assigned' ($after -match '(?m)^  tvOrdersQTY\|text=tvOrdersQTYGetDisplayText><x>\|data=>abc\|draw=tvOrdersQTYCustomDrawCell\|hint=>\r?$') $after
  Check 'F4 NOTE: the generated OnGetDataText RUNS (abc -> ABC); the blocked OnFooBar left nothing' ($after -match '(?m)^  tvOrdersNOTE\|text=>x\|data=tvOrdersNOTEGetDataText>ABC\|draw=\|hint=>\r?$') $after
  Check 'F5 PRICE keeps its hand-written handler; ID (two bodies, blocked) has none' (($after -match '(?m)^  tvOrdersPRICE\|text=tvOrdersPRICEGetDisplayText>hand\|') -and ($after -match '(?m)^  tvOrdersID\|text=>x\|data=>abc\|draw=\|hint=>\r?$')) $after
  Check 'F6 the banded column: the generated OnGetCellHint RUNS' ($after -match '(?m)^  bvOrdersQTY\|text=>x\|data=>abc\|draw=\|hint=bvOrdersQTYGetCellHint>qty hint\r?$') $after
  Check 'F7 the layout view: QTY OnCustomDrawCell assigned, NOTE''s generated OnGetDataText RUNS (abc -> ABC)' (($after -match '(?m)^  lvOrdersQTY\|text=>x\|data=>abc\|draw=lvOrdersQTYCustomDrawCell\|hint=>\r?$') -and ($after -match '(?m)^  lvOrdersNOTE\|text=>x\|data=lvOrdersNOTEGetDataText>ABC\|draw=\|hint=>\r?$')) $after
  if ($script:bad -gt 0) { Write-Host "V161 FR2EVENTS: FAIL -- $($script:bad) check(s)" -ForegroundColor Red; exit 1 }
  Write-Host 'V161 FR2EVENTS: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
