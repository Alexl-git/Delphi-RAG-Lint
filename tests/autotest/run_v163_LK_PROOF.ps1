#Requires -Version 7.3
<#
  run_v163_LK_PROOF.ps1 -- 1.63 lane LK-PROOF (PLAN-163 rows K5, K6): the lookup source resolver consumes the 1.63
  facts and proves a server route.
    K6  tests\fieldrepo\LookupSourceTests.exe on fixture tests\fixtures\fieldrepo\lookupsrc\index-v163, indexed by
        THIS checkout's engine (src\cli\Win64\Debug): X6-1 (`if X.Filtered` is a read), X6-3 (SQL set in code),
        X6-5 (argument count of Open), X6-4 / K5 key (CreateForm order breaks a tie), X6-2 + X6-6 (auto-detected
        loader roles, empty where) -- each flips RANKED / FILTERED -> PROVED with its negative twin kept; the same
        fixture indexed by a pre-1.63 engine (-OldEngine) and the 1.63 index behind a closed version gate answer as
        1.62 did (doubt). Without -OldEngine the pre-1.63 checks run on the closed gate only.
    K5  LookupRouteProof on fixture server units (region DL-LOOKUP-TABLES: proved / not served / unknown) and the
        verb: `repo lookup-source --server-unit <file>` prints `server: route for <T> proved | not served | not known`.
    NO-INDEX GOLDEN  `repo lookup-source --form ... --explain` (text, and --json normalised) without an index is
        byte-identical to the 1.62.0-alpha output stored in expected-noindex.txt / expected-noindex.json.
  Lane mode: until EXT-PIN bumps DRAGLINT_EXTRACTOR_VERSION the checkout's engine stamps v=1.61.x; the runner then
  passes that stamp as the minimum extractor of the facts (prints LANE MODE); after the bump it passes '-' (the
  default V163_FACTS_MIN_EXTRACTOR).
  A missing toolchain, exe or engine is a FAIL, never a skip. Exit 0 only when every check passed.

  Parameters:
    -Repo        repo root (default: two levels above this script)
    -OldEngine   a pre-1.63 drag-lint.exe (1.61 / 1.62) for the pre-1.63 index; optional
    -SkipBuild   run the test exe already on disk
#>
[CmdletBinding()]
param([string]$Repo = '', [string]$OldEngine = '', [switch]$SkipBuild)
if (-not $OldEngine -and $env:DRAGLINT_OLD_EXE) { $OldEngine = $(& "$PSScriptRoot\lib\OldEngineBelow.ps1" -Below '1.63.0') }   # v164 BATTFIX2: the battery's previous release is 1.63 now; these checks need a PRE-1.63 engine   # battery: INT sets DRAGLINT_OLD_EXE to a pre-1.63 engine (the battery passes no -OldEngine)
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
$ErrorActionPreference = 'Stop'
Write-Host '== v163 LK-PROOF: lookup resolver on the 1.63 facts (K6) + server route proof (K5) ==' -ForegroundColor Cyan
$fail = 0
function Test-One([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  PASS $Name" } else { Write-Host "  FAIL $Name $Detail" -ForegroundColor Red; $script:fail++ }
}
$bat = Join-Path $Repo 'build\_build_fieldrepo_lookupsrc_tests_local.bat'
$bin = Join-Path $Repo 'tests\fieldrepo\LookupSourceTests.exe'
$cli = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe'
$fixBasic = Join-Path $Repo 'tests\fixtures\fieldrepo\lookupsrc\index-basic'
$fix = Join-Path $Repo 'tests\fixtures\fieldrepo\lookupsrc\index-v163'
$work = Join-Path $env:TEMP "drag-lint-v163-lkproof-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
try {
  if (-not $SkipBuild) {
    if (-not (Test-Path -LiteralPath $bat)) { Write-Host "LK-PROOF: FAIL -- build script missing: $bat" -ForegroundColor Red; exit 1 }
    $blog = Join-Path $work 'build.log'
    Start-Process -FilePath cmd.exe -ArgumentList (('/c ' + [char]34 + [char]34 + $bat + [char]34 + ' > ' + [char]34 + $blog + [char]34 + ' 2>&1' + [char]34)) -Wait -NoNewWindow
    $bl = Get-Content -LiteralPath $blog -Raw
    if (($bl -notmatch 'BUILD_EXITCODE=0') -or ($bl -match '\[dcc\w*\] Error|: error ')) {
      Write-Host "LK-PROOF: FAIL -- the test runner did not build (log: $blog)" -ForegroundColor Red
      exit 1
    }
  }
  foreach ($need in @($bin, $cli)) {
    if (-not (Test-Path -LiteralPath $need)) { Write-Host "LK-PROOF: FAIL -- not found: $need" -ForegroundColor Red; exit 1 }
  }
  function Index-Fixture([string]$Exe, [string]$Project, [string]$Db) {
    & { $ErrorActionPreference = 'Continue'; & $Exe index --project $Project --db $Db *> "$Db.log" }
    if (-not (Test-Path -LiteralPath $Db)) { Write-Host "LK-PROOF: FAIL -- no index built: $Db (log: $Db.log)" -ForegroundColor Red; exit 1 }
  }
  $dbBasic = Join-Path $work 'index-basic.sqlite'
  $dbNew = Join-Path $work 'index-v163.sqlite'
  Index-Fixture $cli (Join-Path $fixBasic 'LookupFix.dpr') $dbBasic
  Index-Fixture $cli (Join-Path $fix 'LookupV163.dpr') $dbNew
  $dbOld = '-'
  if ($OldEngine) {
    if (-not (Test-Path -LiteralPath $OldEngine)) { Write-Host "LK-PROOF: FAIL -- -OldEngine not found: $OldEngine" -ForegroundColor Red; exit 1 }
    $dbOld = Join-Path $work 'index-v163-old.sqlite'
    Index-Fixture $OldEngine (Join-Path $fix 'LookupV163.dpr') $dbOld
  }
  # the extractor stamp of THIS checkout's engine (lane mode until EXT-PIN)
  $fp = & { $ErrorActionPreference = 'Continue'; & $cli sql --query "SELECT value FROM schema_meta WHERE key = 'indexer_fingerprint'" --db $dbNew --json 2>$null }
  $ver = ''
  try { $ver = ((($fp -join "`n") | ConvertFrom-Json -NoEnumerate).rows[0][0] -split ';' | Where-Object { $_ -like 'v=*' } | Select-Object -First 1).Substring(2) } catch { }
  if (-not $ver) { Write-Host 'LK-PROOF: FAIL -- the extractor version of the fixture index is not readable' -ForegroundColor Red; exit 1 }
  $min = '-'
  $num = [version](($ver -split '-')[0])
  if ($num -lt [version]'1.63.0') { $min = $ver; Write-Host "  LANE MODE: engine stamps v=$ver (< 1.63.0-alpha) -- the facts are accepted from $ver until EXT-PIN" -ForegroundColor Yellow }
  # ---- K6 + K5 unit checks ----
  $log = Join-Path $work 'run.log'
  $env:PATH = (Split-Path -Parent $cli) + ';' + $env:PATH
  & { $ErrorActionPreference = 'Continue'; & $bin $dbBasic $fixBasic $dbNew $fix $min $dbOld *> $log }
  $code = $LASTEXITCODE
  Select-String -LiteralPath $log -Pattern '^(PASS|FAIL) (V163|K5)' | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor $(if ($_.Line -like 'FAIL*') { 'Red' } else { 'Gray' }) }
  Select-String -LiteralPath $log -Pattern '^FAIL' | Where-Object { $_.Line -notmatch '^FAIL (V163|K5)' } | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red }
  $sum = Select-String -LiteralPath $log -Pattern '^SUMMARY ' | Select-Object -Last 1
  $v163 = @(Select-String -LiteralPath $log -Pattern '^PASS (V163|K5)').Count
  Test-One "unit checks: SUMMARY fail=0 and exit 0 ($($sum.Line))" (($code -eq 0) -and $sum -and ($sum.Line -match 'fail=0\b')) "log: $log"
  Test-One "unit checks: the 1.63 / K5 checks ran (24 PASS, got $v163)" ($v163 -eq 24) "log: $log"
  # ---- the verb ----
  $repoFile = Join-Path $work 'fix.dlrepo'
  $form = Join-Path $fix 'forms\uOrders.dfm'
  $served = Join-Path $fix 'server\served\uDLLookupCache_SERVER.PAS'
  $none = Join-Path $fix 'server\noregion\uDLLookupCache_SERVER.PAS'
  & { $ErrorActionPreference = 'Continue'; & $cli repo init --repo $repoFile *> $null; & $cli repo read-dfm --repo $repoFile --dfm $form --direction dfm-to-repo --apply *> $null }
  function Run-Cli([string[]]$A) { $o = & { $ErrorActionPreference = 'Continue'; & $cli repo lookup-source --repo $repoFile @A 2>$null }; return @{ Rc = $LASTEXITCODE; Out = ($o -join "`n") } }
  $r = Run-Cli @('--form', $form, '--db', $dbNew, '--server-unit', $served)
  Test-One 'K5 verb: --form + --server-unit (UNITS listed): server: route for UNITS proved' (($r.Rc -eq 0) -and ($r.Out -match '(?m)^  server: route for UNITS proved \(uDLLookupCache_SERVER\.PAS\)$')) $r.Out
  $r = Run-Cli @('--table', 'ITEMS', '--db', $dbNew, '--server-unit', $served)
  Test-One 'K5 verb: --table ITEMS (not listed): server: route for ITEMS not served' (($r.Rc -eq 0) -and ($r.Out -match '(?m)^server: route for ITEMS not served \(uDLLookupCache_SERVER\.PAS\)$')) $r.Out
  $r = Run-Cli @('--table', 'UNITS', '--db', $dbNew, '--server-unit', $none)
  Test-One 'K5 verb: no region: server: route for UNITS not known -- <reason>, exit 0' (($r.Rc -eq 0) -and ($r.Out -match '(?m)^server: route for UNITS not known -- .*DL-LOOKUP-TABLES')) $r.Out
  $r = Run-Cli @('--form', $form, '--db', $dbNew)
  Test-One 'K5 verb: without --server-unit no server line (control)' (($r.Rc -eq 0) -and ($r.Out -notmatch 'server: route')) $r.Out
  # the verb opens the index with the default fact gate (V163_FACTS_MIN_EXTRACTOR): end to end only after EXT-PIN
  if ($min -eq '-') {
    Test-One 'K6 verb: UNITS read through if X.Filtered resolves PROVED end to end' ($r.Out -match 'status: PROVED  dmA\.qryUnits') $r.Out
  } else {
    Test-One 'K6 verb (LANE MODE): the default fact gate stays closed on a v=1.61 index -- UNITS FILTERED, as 1.62' ($r.Out -match '-  filtered  dmA\.qryUnits') $r.Out
  }
  $r = Run-Cli @('--form', $form, '--db', $dbNew, '--server-unit', $served, '--json')
  $j = $null; try { $j = $r.Out | ConvertFrom-Json -NoEnumerate } catch { }
  $route = ''; $rtable = ''
  try { $route = [string]$j.lookups[0].server.route; $rtable = [string]$j.lookups[0].server.table } catch { }
  Test-One 'K5 verb: --json carries lookups[0].server.route = proved' (($route -eq 'proved') -and ($rtable -eq 'UNITS')) $r.Out
  $r = Run-Cli @('--tables', '--server-unit', $served)
  Test-One 'K5 verb: --server-unit with --tables is refused (exit 1)' ($r.Rc -eq 1) $r.Out
  # ---- the no-index path is byte-identical to 1.62.0-alpha ----
  $txt = Join-Path $work 'noindex.txt'
  Push-Location $work
  try {
    cmd /c ([char]34 + [char]34 + $cli + [char]34 + ' repo lookup-source --repo ' + [char]34 + $repoFile + [char]34 + ' --form ' + [char]34 + $form + [char]34 + ' --explain > ' + [char]34 + $txt + [char]34 + ' 2>nul' + [char]34)
    $json = Join-Path $work 'noindex.json'
    cmd /c ([char]34 + [char]34 + $cli + [char]34 + ' repo lookup-source --repo ' + [char]34 + $repoFile + [char]34 + ' --form ' + [char]34 + $form + [char]34 + ' --explain --json > ' + [char]34 + $json + [char]34 + ' 2>nul' + [char]34)
  } finally { Pop-Location }
  $want = [IO.File]::ReadAllBytes((Join-Path $fix 'expected-noindex.txt'))
  $got = [IO.File]::ReadAllBytes($txt)
  Test-One 'NO-INDEX GOLDEN: text output byte-identical to 1.62.0-alpha' ([Convert]::ToBase64String($want) -eq [Convert]::ToBase64String($got)) ("got:`n" + [Text.Encoding]::ASCII.GetString($got))
  $gotJson = [IO.File]::ReadAllText($json).Replace($fix.Replace('\', '\\'), '<FIX>')
  $gotJson = [regex]::Replace($gotJson, 'REVIEWED \d{4}-\d\d-\d\d', 'REVIEWED <date>')
  $wantJson = [IO.File]::ReadAllText((Join-Path $fix 'expected-noindex.json'))
  Test-One 'NO-INDEX GOLDEN: --json output identical to 1.62.0-alpha (paths / date normalised)' ($gotJson -ceq $wantJson) $gotJson
  # positive control of the golden: an output that differs by one byte must fail the comparison
  $mut = $got.Clone(); $mut[0] = [byte](($mut[0] + 1) % 128)
  Test-One 'NO-INDEX GOLDEN control: a one-byte change is detected' ([Convert]::ToBase64String($want) -ne [Convert]::ToBase64String($mut))
} finally {
  try { [IO.Directory]::Delete($work, $true) } catch { }
}
if ($fail -gt 0) { Write-Host "LK-PROOF: FAIL -- $fail check(s)" -ForegroundColor Red; exit 1 }
Write-Host 'LK-PROOF: PASS' -ForegroundColor Green
exit 0
