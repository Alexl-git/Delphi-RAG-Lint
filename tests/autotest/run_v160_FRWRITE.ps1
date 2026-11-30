#Requires -Version 7.3
<#
  run_v160_FRWRITE.ps1 -- `repo write-grid` (1.60 lane FR-WRITE): columns for the data, calculated and lookup fields
  and the unbound (graphic / text) entries of a repository table into a TcxGridDBTableView or a TDBGrid.
  (tests\fieldrepo\GridWriteTests.dpr; unit DRagLint.FieldRepo.GridWrite on tests\fixtures\fieldrepo\gridwrite.)

  A MISSING Delphi toolchain, test exe or engine is a FAIL here, never a skip. Exit 0 only when every part passes.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -Exe        drag-lint.exe for part 2 (default: src\cli\Win64\Debug\drag-lint.exe of this checkout)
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
  Check 'C3 no --to: exit 2, nothing written' (($r.Code -eq 2) -and ($r.Out -match 'give the TcxGridDBTableView or TDBGrid')) $r.Out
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
  if ($script:bad -gt 0) { Write-Host "V160 FRWRITE: FAIL -- $($script:bad) check(s)" -ForegroundColor Red; exit 1 }
  Write-Host 'V160 FRWRITE: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
