<#
  run_cond_select.ps1 -- 1.67 COND-SEL (SPEC-COND-INDEX 2.1-2.6): the project-copy decision of
  `index --project` / `index --all`. A library unit is copied into the PROJECT index only when the
  project's active defines select DIFFERENT code in it than the library index used; environment
  conditionals never cause a copy; a library unit that only USES a copied unit is not copied.

  Fixture tests\fixtures\cond_index (README there): lib\ is made a LIBRARY root through a registry
  fixture (DRAGLINT_TEST_BDS_REGISTRY), so the project closure stops there, and a private library
  index is built over lib\ (built-ins). ProjA = PROJ_X;PROJ_Q, ProjB = none, ProjC = PROJ_Y (via the
  include libcfg.inc). settings.conditionalCopies comes from a local .drag-lint.json in the fixture.

  I* = the instrument.  P* = positive controls.  S* = the contract (RED before COND-SEL).
  -OldExe (or env DRAGLINT_COND_OLD_EXE): a pre-1.67 engine, for P3 (an old library -> copies=n/a);
  without it P3 prints [SKIP].
  REFUSES to run (exit 2, before any engine call that writes) when the engine resolves a drag-lint.json that names a
  db / outDir / include outside -WorkDir: S20's `index --all` would merge its sections (lib\ManifestGuard.ps1;
  positive control run_cond_select_guard.ps1).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$OldExe  = $env:DRAGLINT_COND_OLD_EXE,
  [string]$WorkDir = "$env:TEMP\draglint_cond_select_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$savedReg = $env:DRAGLINT_TEST_BDS_REGISTRY
try {
$ErrorActionPreference = 'Continue'
$script:nPass = 0; $script:nFail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:nPass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:nFail++; Write-Host "[FAIL] $Name" -ForegroundColor Red; if ($Detail) { Write-Host "      $Detail" -ForegroundColor DarkGray } }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
. (Join-Path $PSScriptRoot 'lib\EngineCompanions.ps1')
Assert-EngineCompanions -Exe $Exe
# ---- manifest guard (1.67 TYU1B, INCIDENT 2026-12-05): S20 runs `index --all`, which MERGES the sections of the
#      manifest the engine resolves (beside the exe, %APPDATA% under layout v2, DRAGLINT_MANIFEST) with this run's
#      local .drag-lint.json -- an engine copy carrying the REAL manifest re-indexed 5 real ORM3 databases. Refuse the
#      whole run, before any engine call that writes, when that manifest names a path outside this run's folder. ----
. (Join-Path $PSScriptRoot 'lib\ManifestGuard.ps1')
$foreign = @(Get-ForeignManifestFindings -Exe $Exe -WorkDir $WorkDir)
if ($foreign.Count -gt 0) {
  Write-Host "REFUSED: run_cond_select.ps1 runs ``index --all`` (S20), and the engine $Exe resolves a manifest that names paths OUTSIDE this run's folder $WorkDir :" -ForegroundColor Red
  foreach ($w in $foreign) { Write-Host "  $w" -ForegroundColor Red }
  Write-Host '  index --all would MERGE those sections and re-index the databases they name. Run with an engine folder that holds no drag-lint.json (rename it), or point DRAGLINT_MANIFEST at a manifest inside the run folder.' -ForegroundColor Red
  exit 2
}
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\cond_index\*') $Work -Recurse
$Lib = Join-Path $Work 'lib'

# The REAL platform libraries must not move (real-DB guard, S12).
$realLibs = @(Get-ChildItem 'C:\Projects\.drag-lint' -Filter 'library-*.sqlite' -ErrorAction SilentlyContinue)
$realBefore = @($realLibs | ForEach-Object { "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" })

# lib\ is a registry library path (the closure stops there); the fixture replaces the whole registry.
$regFix = Join-Path $WorkDir 'bds-registry.json'
$libPath = @{ 'Search Path' = $Lib; 'Browsing Path' = '' }
[IO.File]::WriteAllText($regFix, (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $libPath; Win64 = $libPath }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6))
$env:DRAGLINT_TEST_BDS_REGISTRY = $regFix
$Manifest = Join-Path $Work '.drag-lint.json'
function SetCopies([string]$Value) {
  [IO.File]::WriteAllText($Manifest, ('{ "settings": { "conditionalCopies": "' + $Value + '" } }'), [Text.Encoding]::ASCII)
}
SetCopies 'auto'

function Run([string]$E, [string[]]$A) {
  Push-Location $Work
  try { $out = (& { $ErrorActionPreference = 'Continue'; & $E @A 2>&1 | ForEach-Object { "$_" } }) -join "`n" }
  finally { Pop-Location }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
# sql --json rows are POSITIONAL arrays: map them onto columns[].name; every caller wraps the call in @().
function Sql([string]$Db, [string]$Q) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $Db --json --limit 0 2>$null }) -join "`n"
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return }
  if ($null -eq $j) { return }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  $out.ToArray()
}
function Copies([string]$Db) {
  @(Sql $Db "SELECT f.path AS path, c.symbols AS sym, c.library_db AS lib FROM project_copies c JOIN files f ON f.id = c.file_id ORDER BY f.path")
}
function HasFile([string]$Db, [string]$Leaf) {
  @(Sql $Db "SELECT path FROM files" | Where-Object { ([string]$_.path).ToLower().EndsWith('\' + $Leaf.ToLower()) }).Count -gt 0
}
function Leafs($Rows) { (@($Rows | ForEach-Object { [IO.Path]::GetFileName([string]$_.path) + '=' + [string]$_.sym }) -join ',') }
function IndexProject([string]$Proj, [string]$Db, [string[]]$Extra = @()) {
  Run $Exe (@('index', '--project', (Join-Path $Work $Proj), '--db', $Db, '--library-db', $LibDb) + $Extra)
}
function Bump([string]$Path, [int]$Minutes) { (Get-Item $Path).LastWriteTime = (Get-Date).AddMinutes($Minutes) }

# ---- I: the private library (folder index over lib\ = built-ins) ----
$LibDb = Join-Path $WorkDir 'library.sqlite'
$rL = Run $Exe @('index', $Lib, '--db', $LibDb)
$fb = @(Sql $LibDb "SELECT COUNT(*) AS n FROM file_build")
Check 'I1 private library index over lib\ built, with file_build rows' (($rL.Code -eq 0) -and ($fb.Count -eq 1) -and ([int]$fb[0].n -ge 3)) $rL.Out

# ---- S: ProjA (PROJ_X;PROJ_Q) ----
$DbA = Join-Path $WorkDir 'projA.sqlite'
$rA = IndexProject 'ProjA.dproj' $DbA
$cA = @(Copies $DbA)
Check 'S1 ProjA: exactly one copy, LibUnit, attributed to proj_x (PROJ_Q is undefined by the unit before its test)' `
  (($rA.Code -eq 0) -and ($cA.Count -eq 1) -and ((Leafs $cA) -eq 'LibUnit.pas=proj_x')) "copies='$(Leafs $cA)'`n$($rA.Out)"
Check 'S2 ProjA: the stage line and the Done line both say copies=1' `
  (($rA.Out -match '(?m)^cond-select: copies=1 ') -and ($rA.Out -match '(?m)^Done\. Files: \d+,.*parse-errors=\d+, copies=1\s*$')) $rA.Out
Check 'S3 ProjA: LibUser (only uses LibUnit) and LibPlain (no user conditional) are not copied' `
  ((HasFile $DbA 'LibUnit.pas') -and -not (HasFile $DbA 'LibUser.pas') -and -not (HasFile $DbA 'LibPlain.pas'))
$xo = @(Sql $DbA "SELECT s.name AS name FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE '%LibUnit.pas' AND s.name IN ('XOnly','QOnly')")
$bd = @(Sql $DbA "SELECT b.profile_digest AS pd FROM file_build b JOIN files f ON f.id = b.file_id WHERE f.path LIKE '%LibUnit.pas'")
Check 'S4 the copy is indexed with the project defines (XOnly present, QOnly absent, a project profile digest)' `
  ((@($xo | Where-Object { $_.name -eq 'XOnly' }).Count -ge 1) -and (@($xo | Where-Object { $_.name -eq 'QOnly' }).Count -eq 0) -and
   ($bd.Count -eq 1) -and ([string]$bd[0].pd -cmatch '^[0-9a-f]{8}$')) "syms=$(($xo | ForEach-Object { $_.name }) -join ',') pd=$(if ($bd.Count) { $bd[0].pd })"
Check 'S5 the copy row names the library it was compared with' (($cA.Count -eq 1) -and ([string]$cA[0].lib -eq $LibDb)) "lib='$(if ($cA.Count) { $cA[0].lib })'"

$rA2 = IndexProject 'ProjA.dproj' $DbA
Check 'S6 a second run with nothing changed reuses the selection (stamp) and keeps the copy' `
  (($rA2.Code -eq 0) -and ($rA2.Out -match 'cond-select: copies=1 \(unchanged since the last run') -and (@(Copies $DbA).Count -eq 1)) $rA2.Out

# ---- S: ProjB (no extra define), ProjC (PROJ_Y through the include) ----
$DbB = Join-Path $WorkDir 'projB.sqlite'
$rB = IndexProject 'ProjB.dproj' $DbB
Check 'S7 ProjB (no project define): copies=0, LibUnit not in the project index' `
  (($rB.Code -eq 0) -and (@(Copies $DbB).Count -eq 0) -and (-not (HasFile $DbB 'LibUnit.pas')) -and ($rB.Out -match 'copies=0')) $rB.Out
$DbC = Join-Path $WorkDir 'projC.sqlite'
$rC = IndexProject 'ProjC.dproj' $DbC
$cC = @(Copies $DbC)
Check 'S8 ProjC (PROJ_Y, tested only inside libcfg.inc): one copy, LibUnit, attributed to proj_y' `
  (($rC.Code -eq 0) -and ((Leafs $cC) -eq 'LibUnit.pas=proj_y')) "copies='$(Leafs $cC)'`n$($rC.Out)"
$DbB64 = Join-Path $WorkDir 'projB64.sqlite'
$rB64 = IndexProject 'ProjB.dproj' $DbB64 @('--platform', 'Win64')
Check 'S9 ProjB on Win64 (environment symbols only): no copy' `
  (($rB64.Code -eq 0) -and (@(Copies $DbB64).Count -eq 0) -and (-not (HasFile $DbB64 'LibUnit.pas'))) $rB64.Out

# ---- S: eviction when the define is removed, and back ----
$pa = Join-Path $Work 'ProjA.dproj'
$paText = [IO.File]::ReadAllText($pa)
$filesBefore = @(Sql $DbA "SELECT COUNT(*) AS n FROM files")
[IO.File]::WriteAllText($pa, $paText.Replace('PROJ_X;PROJ_Q;', 'PROJ_Q;'), [Text.Encoding]::ASCII)
$rE = IndexProject 'ProjA.dproj' $DbA
$filesAfter = @(Sql $DbA "SELECT COUNT(*) AS n FROM files")
Check 'S10 PROJ_X removed from ProjA: the copy is evicted (row gone, LibUnit gone, files= one less)' `
  (($rE.Code -eq 0) -and (@(Copies $DbA).Count -eq 0) -and (-not (HasFile $DbA 'LibUnit.pas')) -and
   ([int]$filesAfter[0].n -eq [int]$filesBefore[0].n - 1) -and ($rE.Out -match 'cond-select: evicted 1 copy')) `
  "files $($filesBefore[0].n) -> $($filesAfter[0].n)`n$($rE.Out)"
[IO.File]::WriteAllText($pa, $paText, [Text.Encoding]::ASCII)
$rE2 = IndexProject 'ProjA.dproj' $DbA
Check 'S11 PROJ_X restored: the copy is back' (((Leafs @(Copies $DbA)) -eq 'LibUnit.pas=proj_x') -and (HasFile $DbA 'LibUnit.pas')) $rE2.Out

# ---- P: the setting off holds no copy (positive control of the whole stage) ----
SetCopies 'off'
$rOff = IndexProject 'ProjA.dproj' $DbA
Check 'P1 conditionalCopies=off: copies=off, the existing copy evicted, LibUnit gone' `
  (($rOff.Code -eq 0) -and ($rOff.Out -match 'cond-select: copies=off') -and (@(Copies $DbA).Count -eq 0) -and (-not (HasFile $DbA 'LibUnit.pas'))) $rOff.Out
$DbOff = Join-Path $WorkDir 'projA-off.sqlite'
$rOff2 = IndexProject 'ProjA.dproj' $DbOff
Check 'P2 conditionalCopies=off on a fresh index: no copy at all' ((@(Copies $DbOff).Count -eq 0) -and (-not (HasFile $DbOff 'LibUnit.pas'))) $rOff2.Out
SetCopies 'auto'
$rOn = IndexProject 'ProjA.dproj' $DbA
Check 'S23 the copy set changed (setting back to auto, the copy added): the resolve pass re-derives the WHOLE project index' `
  ((@(Copies $DbA).Count -eq 1) -and ($rOn.Out -match 'resolve: calls\s+starting WHOLE-DB pass')) $rOn.Out

# ---- S24: a copy-set change re-derives EVERY call edge (COND-ORACLE request), also when the run
#      changed so few files that the resolve pass would otherwise scope itself to them. ProjS is
#      ProjA's defines over six own units, generated here (the shared fixture stays as it is). ----
$own = 1..6 | ForEach-Object { "Own$_" }
foreach ($u in $own) {
  [IO.File]::WriteAllText((Join-Path $Work "$u.pas"), "unit $u;`r`n`r`ninterface`r`n`r`nprocedure P$u;`r`n`r`nimplementation`r`n`r`nprocedure P$u;`r`nbegin`r`nend;`r`n`r`nend.`r`n", [Text.Encoding]::ASCII)
}
[IO.File]::WriteAllText((Join-Path $Work 'ProjS.dpr'), ("program ProjS;`r`n`r`n{`$APPTYPE CONSOLE}`r`n`r`nuses`r`n  LibUnit,`r`n  " + ($own -join ",`r`n  ") +
  ";`r`n`r`nvar`r`n  T: TLibThing;`r`nbegin`r`n  T:= TLibThing.Create;`r`n  T.Free;`r`n  POwn1;`r`nend.`r`n"), [Text.Encoding]::ASCII)
[IO.File]::WriteAllText((Join-Path $Work 'ProjS.dproj'), ([IO.File]::ReadAllText($pa).Replace('ProjA', 'ProjS')), [Text.Encoding]::ASCII)
$DbSo = Join-Path $WorkDir 'projS.sqlite'
# The library comes from the manifest and the section does not opt into libraryResolve, so the resolve
# pass has no extra store: its own "type names moved" rule cannot force the whole database here.
function SetCopiesWithLibrary([string]$Value) {
  [IO.File]::WriteAllText($Manifest, ('{ "settings": { "conditionalCopies": "' + $Value + '" }, "indexes": { "sections": [ ' +
    '{ "name": "Library", "db": "' + $LibDb.Replace('\', '\\') + '", "source": "registry-libraries", "platforms": ["Win32"], "include": ["lib"] } ] } }'), [Text.Encoding]::ASCII)
}
$projS = Join-Path $Work 'ProjS.dproj'
SetCopiesWithLibrary 'off'
$null = Run $Exe @('index', '--project', $projS, '--db', $DbSo)
$rSo = Run $Exe @('index', '--project', $projS, '--db', $DbSo)
# 1.67 OD-4: 'auto' copies only for a project that resolves against a library (libraryResolve or --library-db);
# this section does not, so S24 turns copies on EXPLICITLY ('on' overrides auto either way).
SetCopiesWithLibrary 'on'
$rSa = Run $Exe @('index', '--project', $projS, '--db', $DbSo)
Check 'S24 ProjS: the copy appears with no project file changed, and the resolve pass runs WHOLE-DB (not scoped to the one new file)' `
  (($rSo.Out -match 'copies=off') -and ((Leafs @(Copies $DbSo)) -eq 'LibUnit.pas=proj_x') -and ($rSa.Out -match 'resolve: calls\s+starting WHOLE-DB pass')) $rSa.Out

# ---- A: 1.67 OD-4 -- 'auto' holds copies ONLY when the project resolves against a library ----
$DbSn = Join-Path $WorkDir 'projS-auto-nolib.sqlite'
SetCopiesWithLibrary 'auto'
$rSn = Run $Exe @('index', '--project', $projS, '--db', $DbSn)
Check 'A1 auto, no libraryResolve, no --library-db (manifest library only): copies=off naming libraryResolve, no copy, LibUnit not indexed' `
  (($rSn.Code -eq 0) -and ($rSn.Out -match '(?m)^cond-select: copies=off \(.*libraryResolve') -and (@(Copies $DbSn).Count -eq 0) -and (-not (HasFile $DbSn 'LibUnit.pas'))) $rSn.Out
$rSn2 = Run $Exe @('index', '--project', $projS, '--db', $DbSo)
Check 'A2 auto on an index that held a copy (made by on), no libraryResolve: the copy is evicted' `
  (($rSn2.Code -eq 0) -and (@(Copies $DbSo).Count -eq 0) -and (-not (HasFile $DbSo 'LibUnit.pas')) -and ($rSn2.Out -match 'cond-select: evicted 1 copy')) $rSn2.Out
$rSl = Run $Exe @('index', '--project', $projS, '--db', $DbSn, '--library-db', $LibDb)
Check 'A3 auto with an explicit --library-db (the CLI form of libraryResolve): the copy is made' `
  (($rSl.Code -eq 0) -and ((Leafs @(Copies $DbSn)) -eq 'LibUnit.pas=proj_x')) $rSl.Out
SetCopies 'auto'

# ---- S: lint-all and document never treat a copy as project code (spec 2.6) ----
$la = Run $Exe @('lint-all', '--db', $DbA, '--library-db', $LibDb, '--enable', 'magic-literal,multiple-statements-per-line,commented-out-code')
Check 'S12 lint-all on ProjA reports no finding in the copy and says it skipped it as library code' (($la.Out -notmatch '\\lib\\LibUnit\.pas:\d') -and ($la.Out -match 'conditional copy of a library unit')) $la.Out
$dp = Run $Exe @('document', '--project', $pa, '--db', $DbA)
Check 'S13 document --project (preview) would write no file under lib\' ($dp.Out -notmatch 'File: .*\\lib\\Lib') $dp.Out
$da = Run $Exe @('document-all', '--db', $DbA)
Check 'S14 document-all (preview) skips the copy, says so, and would write no file under lib\' (($da.Out -notmatch 'File: .*\\lib\\Lib') -and ($da.Out -match 'doc: skipped 1 conditional copy')) $da.Out

$dcLib = Run $Exe @('find-deadcode', '--db', $LibDb)
$dcA   = Run $Exe @('find-deadcode', '--db', $DbA)
Check 'S22 find-deadcode: LibUnit members are dead code in the library index (control), never in ProjA (the copy is library code)' `
  (($dcLib.Out -match 'TLibThing\.WinOnly') -and ($dcA.Out -notmatch 'TLibThing\.')) "library:`n$($dcLib.Out)`nProjA:`n$($dcA.Out)"

# ---- S: library-stale -- the unit, then an include, edited after the library index ----
$lu = Join-Path $Lib 'LibUnit.pas'
$luText = [IO.File]::ReadAllText($lu)
[IO.File]::WriteAllText($lu, $luText + "`r`n{ edited after the library index }`r`n", [Text.Encoding]::ASCII)
Bump $lu 1
$DbS = Join-Path $WorkDir 'projA-stale.sqlite'
$rS = IndexProject 'ProjA.dproj' $DbS
Check 'S15 LibUnit edited after the library index: library-stale NOTE, no copy' `
  (($rS.Out -match 'library-stale') -and ($rS.Out -match 'LibUnit\.pas') -and (@(Copies $DbS).Count -eq 0)) $rS.Out
$rL2 = Run $Exe @('index', $Lib, '--db', $LibDb)
$rS2 = IndexProject 'ProjA.dproj' $DbS
Check 'S16 after the library reindex the copy is made again, and the copy set change re-derives the WHOLE index (no project file changed)' `
  (((Leafs @(Copies $DbS)) -eq 'LibUnit.pas=proj_x') -and ($rS2.Out -notmatch 'library-stale') -and ($rS2.Out -match 'resolve: calls\s+starting WHOLE-DB pass')) $rS2.Out
$inc = Join-Path $Lib 'libcfg.inc'
Start-Sleep -Seconds 2   # the edit must be newer than the library's parse (whole seconds), never in the future
[IO.File]::AppendAllText($inc, "{ edited after the library index }`r`n")
$DbCs = Join-Path $WorkDir 'projC-stale.sqlite'
$rCs = IndexProject 'ProjC.dproj' $DbCs
Check 'S17 libcfg.inc (an include of LibUnit) edited after the library index: library-stale, no copy' `
  (($rCs.Out -match 'library-stale') -and (@(Copies $DbCs).Count -eq 0)) $rCs.Out
$rL3 = Run $Exe @('index', $Lib, '--db', $LibDb)
Check 'S18 the library reindex re-parses the HOST of the edited include (LibUnit), not only the include' `
  ($rL3.Out -match 'LibUnit\.pas -> \d+ symbols') $rL3.Out
$rCs2 = IndexProject 'ProjC.dproj' $DbCs
Check 'S19 ... and ProjC copies LibUnit again' ((Leafs @(Copies $DbCs)) -eq 'LibUnit.pas=proj_y') $rCs2.Out

# ---- P3: an old (pre-1.67) library: copies=n/a, never a silent 0 ----
if ($OldExe -and (Test-Path $OldExe)) {
  $OldLib = Join-Path $WorkDir 'old-library.sqlite'
  $null = Run (Resolve-Path $OldExe).Path @('index', $Lib, '--db', $OldLib)
  $DbO = Join-Path $WorkDir 'projA-oldlib.sqlite'
  $rO = Run $Exe @('index', '--project', $pa, '--db', $DbO, '--library-db', $OldLib)
  Check 'P3 a library indexed before 1.67: copies=n/a (no conditional header), no copy' `
    (($rO.Out -match 'copies=n/a \(library .*no conditional header') -and (@(Copies $DbO).Count -eq 0)) $rO.Out
} else {
  Write-Host '[SKIP] P3 (no -OldExe / DRAGLINT_COND_OLD_EXE: needs a pre-1.67 engine)' -ForegroundColor Yellow
}

# ---- S20: index --all, a project section reads the setting and the manifest library ----
$allMan = @"
{ "settings": { "conditionalCopies": "auto" },
  "indexes": { "outDir": "$($WorkDir.Replace('\','\\'))\\all", "sections": [
    { "name": "Library", "source": "registry-libraries", "platforms": ["Win32"], "include": ["lib"] },
    { "name": "ProjA", "include": ["ProjA.dproj"] } ] } }
"@
# 1.67 OD-4: the ProjA section without libraryResolve holds no copy under auto (A4); with it, it does (S20).
[IO.File]::WriteAllText($Manifest, $allMan, [Text.Encoding]::ASCII)
$rAll0 = Run $Exe @('index', '--all', '--jobs', '1')
$allDb0 = @(Get-ChildItem (Join-Path $Work '_D-RAG') -Filter 'ProjA.sqlite' -ErrorAction SilentlyContinue)
$allCopies0 = if ($allDb0.Count -eq 1) { Leafs @(Copies $allDb0[0].FullName) } else { "<$($allDb0.Count) project DBs>" }
Check 'A4 index --all, ProjA section without libraryResolve, auto: cond-select copies=off, no copy' `
  (($rAll0.Out -match '(?m)^\s+cond-select: copies=off \(.*libraryResolve') -and ($allCopies0 -eq '')) "copies='$allCopies0'`n$($rAll0.Out)"
[IO.File]::WriteAllText($Manifest, $allMan.Replace('"include": ["ProjA.dproj"] }', '"include": ["ProjA.dproj"], "libraryResolve": true }'), [Text.Encoding]::ASCII)
$rAll = Run $Exe @('index', '--all', '--jobs', '1')
$allDb = @(Get-ChildItem (Join-Path $Work '_D-RAG') -Filter 'ProjA.sqlite' -ErrorAction SilentlyContinue)
$allCopies = if ($allDb.Count -eq 1) { Leafs (Copies $allDb[0].FullName) } else { "<$($allDb.Count) project DBs>" }
Check 'S20 index --all: the ProjA section (libraryResolve) prints cond-select and copies LibUnit' `
  (($rAll.Out -match '(?m)^\s+cond-select: copies=1') -and ($allCopies -eq 'LibUnit.pas=proj_x')) "copies='$allCopies'`n$($rAll.Out)"
SetCopies 'auto'

$realAfter = @($realLibs | ForEach-Object { $g = Get-Item $_.FullName; "$($g.FullName)|$($g.Length)|$($g.LastWriteTimeUtc.Ticks)" })
Check 'S21 real-DB guard: the real platform libraries are untouched (size + mtime)' (($realBefore -join ';') -eq ($realAfter -join ';')) "$($realBefore -join ';') -> $($realAfter -join ';')"

Write-Host ''
Write-Host ("run_cond_select: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
$env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg
if (-not $env:DL_KEEP_WORKDIR -and (Test-Path $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:nFail -gt 0) { exit 1 } else { exit 0 }
} catch {
  $env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg
  Write-Host "FATAL: $($_.Exception.Message)" -ForegroundColor Red
  exit 2
}
