#Requires -Version 7.3
<#
  run_v163_FR3WRITE.ps1 -- `repo write-grid` into an FDGridProvider TFDGPGridTableView (1.63 lane FR3-WRITE, FR3 spec
  section 2.4): new columns are TFDGPGridColumn, the table comes from the view's DescribeKey (TABLE=X|...), and the
  stored grid-event bodies are expanded in the provider macro dialect (TFDGPGridTableView(view).FieldValue(record, 'F')).
  (tests\fieldrepo\GridWriteTests.dpr cases PM* and FD*; fixture tests\fixtures\fieldrepo\gridfdgp.)

  A MISSING Delphi toolchain, test exe, engine or FDGridProvider source tree is a FAIL here, never a skip. Exit 0 only
  when every part passes. FDGridProvider (and ORM3 COMMON\Flat, which it uses) are compiled from source READ ONLY:
  every dcu goes to this run's TEMP folder.

  Parameters:
    -Repo       repo root (default: two levels above this script)
    -Exe        drag-lint.exe for part 2 (default: src\cli\Win64\Debug\drag-lint.exe of this checkout)
    -SkipBuild  run the test exe already on disk (tests\fieldrepo\GridWriteTests.exe)

  PART 1  the unit tests (the whole GridWriteTests runner; the PM* / FD* cases must be there and pass).
  PART 2  the CLI on a copy of the FDGP fixture and a schema-7 repository: dry run (text, JSON), --apply, a second
          write, a unit without System.Variants.
  PART 3  the written form COMPILES (dcc64 + DevExpress + FDGridProvider) and LOADS, before and after, and the
          generated OnGetDisplayText RUNS on a memtable attached to the view: a dry run proves the plan, never the bytes.
#>
[CmdletBinding()]
param([string]$Repo = '',
      [string]$Exe = '',
      [switch]$SkipBuild)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
Write-Host '== v163 FR3-WRITE: repo write-grid into a TFDGPGridTableView ==' -ForegroundColor Cyan
$bat = Join-Path $Repo 'build\_build_fieldrepo_gridwrite_tests_local.bat'
$formBat = Join-Path $Repo 'build\_build_fieldrepo_fdgp_form_local.bat'
$fdgp = if ($env:FDGP_ROOT) { $env:FDGP_ROOT } else { 'C:\Projects\FDGridProvider' }
$work = Join-Path $env:TEMP "drag-lint-v163-fr3write-$PID"
$bin = Join-Path $work 'GridWriteTests.exe'
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:bad = 0
function Check($n, $ok, $d = '') {
  Write-Host ("[{0}] {1} {2}" -f (@('FAIL','PASS')[[int][bool]$ok]), $n, $(if ($ok) { '' } else { $d })) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if (-not $ok) { $script:bad++ }
}
try {
  if (-not (Test-Path -LiteralPath (Join-Path $fdgp 'Source\FDGP.GridView.pas'))) {
    Write-Host "V163 FR3WRITE: FAIL -- FDGridProvider sources not found: $fdgp (set FDGP_ROOT)" -ForegroundColor Red; exit 1 }
  # ---- part 1: unit tests ----
  if ($SkipBuild) { $bin = Join-Path $Repo 'tests\fieldrepo\GridWriteTests.exe' }
  else {
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $bat + '" "' + $work + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "V163 FR3WRITE: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red; exit 1 }
  }
  if (-not (Test-Path -LiteralPath $bin)) { Write-Host "V163 FR3WRITE: FAIL -- test exe not found: $bin" -ForegroundColor Red; exit 1 }
  $fix = Join-Path $Repo 'tests\fixtures\fieldrepo\gridwrite'
  $log = Join-Path $work 'run.log'
  & { $ErrorActionPreference = 'Continue'; & $bin $fix *> $log }
  $code = $LASTEXITCODE
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  Select-String -LiteralPath $log -Pattern '^FAIL|^SKIP' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $own = @(Select-String -LiteralPath $log -Pattern '^PASS (PM|FD)\d+ ').Count
  Check 'U1 the unit tests pass (SUMMARY fail=0, exit 0)' (($code -eq 0) -and $sum -and ($sum.Line -match 'fail=0\b')) "$($sum.Line)"
  Check 'U2 the 27 FDGP cases ran and passed (PM1-PM14, FD1-FD13)' ($own -eq 27) "PASS PM/FD lines: $own"

  # ---- part 2: the CLI ----
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V163 FR3WRITE: FAIL -- engine not found: $Exe" -ForegroundColor Red; exit 1 }
  $fdFix = Join-Path $Repo 'tests\fixtures\fieldrepo\gridfdgp'
  function NewForm($name) {
    $d = Join-Path $work $name
    [IO.Directory]::CreateDirectory($d) | Out-Null
    foreach ($f in 'uGridFdgp.dfm', 'uGridFdgp.pas', 'GridFdgpLoad.dpr') { [IO.File]::Copy((Join-Path $fdFix $f), (Join-Path $d $f), $true) }
    $d
  }
  $repoFile = Join-Path $work 'orders-fdgp.dlrepo'
  $mk = (& { $ErrorActionPreference = 'Continue'; & $bin --make-repo-fdgp $repoFile 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  Check 'C0 the repository of the FDGP fixture rows is made' (Test-Path -LiteralPath $repoFile) $mk
  function Run([string[]]$a) {
    $o = (& { $ErrorActionPreference = 'Continue'; & $Exe repo write-grid --repo $repoFile @a 2>&1 | ForEach-Object { "$_" } }) -join "`n"
    [pscustomobject]@{ Out = $o; Code = $LASTEXITCODE }
  }
  $cli = NewForm 'cli'
  $dfm = Join-Path $cli 'uGridFdgp.dfm'
  $pas = Join-Path $cli 'uGridFdgp.pas'
  $h0 = (Get-FileHash $dfm).Hash + (Get-FileHash $pas).Hash
  $r = Run @('--dfm', $dfm, '--to', 'fvOrders')
  Check 'C1 dry run, no --table: the table from DescribeKey, the FDGP class, 7 TFDGPGridColumn inserts (the stored PRICE column first), none blocked, nothing written' (($r.Code -eq 0) -and ($r.Out -match 'write-grid ORDERS -> fvOrders \(TFDGPGridTableView\) in uGridFdgp\.dfm: 7 changes, 0 blocked') -and ($r.Out -match '\[1\] insert uGridFdgp\.dfm fvOrdersPRICE:  -> TFDGPGridColumn PRICE') -and ($r.Out -match 'OnGetDisplayText = fvOrdersLABEL_TEXTGetDisplayText') -and ($r.Out -match 'dry run: nothing written') -and (((Get-FileHash $dfm).Hash + (Get-FileHash $pas).Hash) -eq $h0)) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'fvOrders', '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  Check 'C2 --json: class TFDGPGridTableView, table ORDERS, 8 columns, the text column has its handler, not written' (($r.Code -eq 0) -and ($null -ne $j) -and ($j.class -eq 'TFDGPGridTableView') -and ($j.table -eq 'ORDERS') -and (@($j.columns).Count -eq 8) -and ($j.columns[0].column -eq 'fvOrdersQTY') -and (-not $j.columns[0].new) -and ($j.columns[7].events[0].handler -eq 'fvOrdersLABEL_TEXTGetDisplayText') -and ($j.written -eq $false)) $r.Out
  $bare = NewForm 'bare'
  $bpas = Join-Path $bare 'uGridFdgp.pas'
  [IO.File]::WriteAllText($bpas, [IO.File]::ReadAllText($bpas).Replace(' System.Variants,', ''), [Text.Encoding]::ASCII)
  $r = Run @('--dfm', (Join-Path $bare 'uGridFdgp.dfm'), '--to', 'fvOrders')
  Check 'C3 a unit without System.Variants: the two handler columns are blocked naming it, the 5 others are not' (($r.Code -eq 0) -and ($r.Out -match '7 changes, 2 blocked') -and ($r.Out -match 'System\.Variants')) $r.Out
  $r = Run @('--dfm', $dfm, '--to', 'fvOrders', '--apply')
  Check 'C4 --apply: 7 applied, the DFM and the unit written, a backup of each beside it' (($r.Code -eq 0) -and ($r.Out -match 'applied 7, written 2') -and (@(Get-ChildItem -LiteralPath $cli -Filter '*.before-write-dfm-*').Count -eq 2)) $r.Out
  $after = [IO.File]::ReadAllText($pas)
  Check 'C5 the written unit: TFDGPGridColumn fields, the macros in the provider dialect, no macro left' (($after -match '(?m)^    fvOrdersLABEL_TEXT: TFDGPGridColumn;\r$') -and $after.Contains("TFDGPGridTableView(Sender.GridView).FieldValue(ARecord, 'NOTE')") -and $after.Contains("TFDGPGridTableView(Sender).FieldValue(AViewInfo.GridRecord, 'QTY')") -and -not $after.Contains('{{')) $after
  $r = Run @('--dfm', $dfm, '--to', 'fvOrders')
  Check 'C6 a second write has nothing to do' (($r.Code -eq 0) -and ($r.Out -match '0 changes, 0 blocked') -and ($r.Out -match 'fvOrders has a column for every field and entry of ORDERS already')) $r.Out

  # ---- part 3: the written form compiles and LOADS (dcc64 + DevExpress + FDGridProvider) ----
  function BuildForm($dir) {
    $l = Join-Path $dir 'b.log'
    Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $formBat + '" "' + $dir + '" > "' + $l + '" 2>&1"') -Wait -NoNewWindow
    $t = Get-Content -LiteralPath $l -Raw
    if ($t -notmatch 'BUILD_EXITCODE=0') { return 'BUILD FAILED ' + (($t -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 3) -join ' / ') }
    (& { $ErrorActionPreference = 'Continue'; & (Join-Path $dir 'GridFdgpLoad.exe') 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  }
  $before = BuildForm (NewForm 'load0')
  Check 'F1 control: the fixture form loads; 1 FDGP column, 2 records attached, no handler ran' (($before -match 'LOADED$') -and ($before -match '(?m)^fvOrders\|TFDGPGridTableView\|items=1\r?$') -and ($before -match '(?m)^records=2\r?$') -and ($before -notmatch '(?m)^  run\|')) $before
  $load = BuildForm $cli
  Check 'F2 the form the CLI wrote compiles and loads: 8 columns' (($load -match 'LOADED$') -and ($load -match '(?m)^fvOrders\|TFDGPGridTableView\|items=8\r?$')) $load
  $qty = ($before -split "`n" | Where-Object { $_ -match '^  fvOrdersQTY\|' }) -join ''
  Check 'F3 the existing column is as before (class, field, caption, width, editor)' (($qty -ne '') -and ($load -match [regex]::Escape($qty.TrimEnd("`r")))) "$qty"
  Check 'F4 the new columns: TFDGPGridColumn, field, caption, width, the stored editor (DL_GRID_COLUMNS row of fvOrders), published' (($load -match '(?m)^  fvOrdersID\|TFDGPGridColumn\|ID\|caption=Id\|width=40\|editor=\|text=\|draw=\|published=TRUE\r?$') -and ($load -match '(?m)^  fvOrdersPRICE\|TFDGPGridColumn\|PRICE\|caption=Price\|width=72\|editor=TcxSpinEditProperties\|') -and ($load -match '(?m)^  fvOrdersSTATUS_NAME\|TFDGPGridColumn\|STATUS_NAME\|caption=Status\|')) $load
  Check 'F5 the unbound columns: no field, their generated handlers are assigned' (($load -match '(?m)^  fvOrdersSTATUS_ICON\|TFDGPGridColumn\|\|caption=State\|width=24\|editor=\|text=\|draw=fvOrdersSTATUS_ICONCustomDrawCell\|published=TRUE\r?$') -and ($load -match '(?m)^  fvOrdersLABEL_TEXT\|TFDGPGridColumn\|\|caption=Label\|width=80\|editor=\|text=fvOrdersLABEL_TEXTGetDisplayText\|draw=\|published=TRUE\r?$')) $load
  Check 'F6 the generated OnGetDisplayText RUNS on the provider rows: NOTE/QTY of row 1 (n/12), the Null branch of row 2 (-)' ($load -match '(?m)^  run\|fvOrdersLABEL_TEXT\|n/12\|-\r?$') $load
  if ($script:bad -gt 0) { Write-Host "V163 FR3WRITE: FAIL -- $($script:bad) check(s)" -ForegroundColor Red; exit 1 }
  Write-Host 'V163 FR3WRITE: PASS' -ForegroundColor Green
  exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}
