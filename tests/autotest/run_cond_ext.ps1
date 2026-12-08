<#
  run_cond_ext.ps1 -- 1.67 COND-EXT (SPEC-COND-INDEX sections 1.1-1.3, 2.2): every indexed host unit carries its
  CONDITIONAL HEADER (file_conditionals: each define symbol it tests / defines / undefines, in its own text and in
  every include it reaches, active AND inactive branches) and its ACTIVE-CODE FINGERPRINT (file_build.active_fp,
  16 hex of SHA1 over the preprocessed bytes + each include site). The header must not depend on the profile the
  unit was indexed with; the fingerprint must. project_copies is created (empty: COND-SEL writes it).

  Fixture tests\fixtures\cond_index (README there): lib\LibUnit.pas tests PROJ_X / PROJ_Y (via libcfg.inc) /
  PROJ_Z / MSWINDOWS / LOCAL / PROJ_Q / PROJ_W (whose inactive include libextra.inc tests EXTRA_SYM);
  ProjA = PROJ_X;PROJ_Q, ProjB = none, ProjC = PROJ_Y.

  I* = the instrument (indexes built).  P* = positive controls.  X* = the contract (RED before COND-EXT).
  -OldExe (or env DRAGLINT_COND_OLD_EXE): an engine from BEFORE the 1.67 bump, for the additive-migration pair
  P1 / X9; without it those two print [SKIP] and count as neither PASS nor FAIL.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$OldExe  = $env:DRAGLINT_COND_OLD_EXE,
  [string]$WorkDir = "$env:TEMP\draglint_cond_ext_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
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
Assert-EngineCompanions -Exe $Exe   # an exe without its tree-sitter / sqlite DLLs fails every index: say so once (exit 2)
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\cond_index\*') $Work -Recurse

function Run([string]$E, [string[]]$A) {
  $out = (& { $ErrorActionPreference = 'Continue'; & $E @A 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
# sql --json rows are POSITIONAL arrays: map them onto columns[].name. The rows are UNROLLED into the
# pipeline (one hashtable each; nothing for no row / an error), so every caller wraps the call in @().
function Sql([string]$Db, [string]$Q) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $Db --json --limit 0 2>$null }) -join "`n"
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return }
  if ($null -eq $j) { return }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  $out.ToArray()
}
function Tables([string]$Db) {
  @(Sql $Db "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('file_conditionals','file_build','project_copies') ORDER BY name" |
    ForEach-Object { $_.name }) -join ','
}
# The conditional header of the file whose path ends in \<Leaf>, as 'sym=roles;...' sorted by symbol.
function CondSet([string]$Db, [string]$Leaf) {
  $rows = @(Sql $Db ("SELECT f.path AS path, c.symbol AS sym, c.roles AS roles FROM file_conditionals c " +
                   "JOIN files f ON f.id = c.file_id ORDER BY c.symbol"))
  @($rows | Where-Object { ([string]$_.path).ToLower().EndsWith('\' + $Leaf.ToLower()) } |
    ForEach-Object { "$($_.sym)=$($_.roles)" }) -join ';'
}
function BuildRow([string]$Db, [string]$Leaf) {
  $rows = @(Sql $Db ("SELECT f.path AS path, b.profile_digest AS pd, b.active_fp AS fp FROM file_build b " +
                   "JOIN files f ON f.id = b.file_id"))
  $m = @($rows | Where-Object { ([string]$_.path).ToLower().EndsWith('\' + $Leaf.ToLower()) })
  if ($m.Count -eq 1) { return $m[0] } return $null
}
function Fp($R) { if ($null -eq $R) { '<no row>' } else { [string]$R.fp } }
function IsFp($R) { ($null -ne $R) -and ([string]$R.fp -cmatch '^[0-9a-f]{16}$') }

$Expected = 'compilerversion=1;extra_sym=9;lib_extra=10;lib_has_y=3;local=3;mswindows=1;proj_q=5;proj_w=1;proj_x=1;proj_y=9;proj_z=1'

# ---- the four indexes: the folder (built-ins, the library's profile) and the three projects ----
$DbA = Join-Path $WorkDir 'lib.sqlite'
$DbX = Join-Path $WorkDir 'projA.sqlite'
$DbB = Join-Path $WorkDir 'projB.sqlite'
$DbC = Join-Path $WorkDir 'projC.sqlite'
$rA = Run $Exe @('index', (Join-Path $Work 'lib'), '--db', $DbA)
Check 'I1 folder index of lib\ (built-ins) built' (($rA.Code -eq 0) -and (Test-Path $DbA)) $rA.Out
$rX = Run $Exe @('index', '--project', (Join-Path $Work 'ProjA.dproj'), '--db', $DbX)
Check 'I2 ProjA (PROJ_X;PROJ_Q) index built' (($rX.Code -eq 0) -and (Test-Path $DbX)) $rX.Out
$rB = Run $Exe @('index', '--project', (Join-Path $Work 'ProjB.dproj'), '--db', $DbB)
Check 'I3 ProjB (no extra define) index built' (($rB.Code -eq 0) -and (Test-Path $DbB)) $rB.Out
$rC = Run $Exe @('index', '--project', (Join-Path $Work 'ProjC.dproj'), '--db', $DbC)
Check 'I4 ProjC (PROJ_Y) index built' (($rC.Code -eq 0) -and (Test-Path $DbC)) $rC.Out
$files = @(Sql $DbX "SELECT path FROM files" | ForEach-Object { ([string]$_.path).ToLower() })
Check 'I5 ProjA index holds the lib units (LibUnit, LibPlain, LibUser)' `
  ((@($files | Where-Object { $_ -match '\\lib\\lib(unit|plain|user)\.pas$' }).Count) -eq 3) ($files -join ', ')

# ---- X: the tables ----
Check 'X0 file_build, file_conditionals, project_copies exist (folder + project DB)' `
  (((Tables $DbA) -eq 'file_build,file_conditionals,project_copies') -and ((Tables $DbX) -eq 'file_build,file_conditionals,project_copies')) `
  "lib: '$(Tables $DbA)'  projA: '$(Tables $DbX)'"

# ---- X: the conditional header ----
$sA = CondSet $DbA 'LibUnit.pas'
Check 'X1 LibUnit header (built-ins) = every symbol with its roles (include, inactive include, Defined(), numeric)' ($sA -ceq $Expected) "got '$sA'`n      want '$Expected'"
$sX = CondSet $DbX 'LibUnit.pas'; $sB = CondSet $DbB 'LibUnit.pas'; $sC = CondSet $DbC 'LibUnit.pas'
Check 'X2 LibUnit header is the same under every profile (ProjA, ProjB, ProjC)' `
  (($sX -ceq $sA) -and ($sB -ceq $sA) -and ($sC -ceq $sA) -and ($sA -ne '')) "A='$sA'`n      X='$sX'`n      B='$sB'`n      C='$sC'"
$all = @(Sql $DbA "SELECT symbol AS sym FROM file_conditionals" | ForEach-Object { [string]$_.sym })
Check 'X3 a Declared() argument is never stored (tlibmarker absent; extra_sym from the same inactive branch present)' `
  ((@($all | Where-Object { $_ -eq 'tlibmarker' }).Count -eq 0) -and (@($all | Where-Object { $_ -eq 'extra_sym' }).Count -eq 1)) ($all -join ',')
$sPlain = CondSet $DbA 'LibPlain.pas'; $sUser = CondSet $DbA 'LibUser.pas'
$incRows = @(Sql $DbA ("SELECT f.path AS path FROM file_conditionals c JOIN files f ON f.id = c.file_id " +
                       "WHERE lower(f.path) LIKE '%.inc'"))
Check 'X4 LibPlain = mswindows=1, LibUser has no row, no .inc carries a header (host files only)' `
  (($sPlain -ceq 'mswindows=1') -and ($sUser -eq '') -and ($incRows.Count -eq 0)) "plain='$sPlain' user='$sUser' inc rows=$($incRows.Count)"

# ---- X: the active-code fingerprint ----
$bA = @{}; $bX = @{}; $bB = @{}; $bC = @{}
foreach ($u in 'LibUnit.pas', 'LibPlain.pas', 'LibUser.pas') {
  $bA[$u] = BuildRow $DbA $u; $bX[$u] = BuildRow $DbX $u; $bB[$u] = BuildRow $DbB $u; $bC[$u] = BuildRow $DbC $u
}
$allFp = @($bA.Values + $bX.Values + $bB.Values + $bC.Values)
Check 'X5 every lib unit has one file_build row with a 16-hex active_fp in all four DBs' (@($allFp | Where-Object { -not (IsFp $_) }).Count -eq 0) `
  (($allFp | ForEach-Object { Fp $_ }) -join ', ')
Check 'X6 LibUnit active_fp: ProjA (PROJ_X) differs from the library; ProjC (PROJ_Y, via the include) differs; ProjB equals it' `
  ((IsFp $bA['LibUnit.pas']) -and ((Fp $bX['LibUnit.pas']) -ne (Fp $bA['LibUnit.pas'])) -and ((Fp $bC['LibUnit.pas']) -ne (Fp $bA['LibUnit.pas'])) -and
   ((Fp $bB['LibUnit.pas']) -eq (Fp $bA['LibUnit.pas']))) `
  "lib=$(Fp $bA['LibUnit.pas']) A=$(Fp $bX['LibUnit.pas']) B=$(Fp $bB['LibUnit.pas']) C=$(Fp $bC['LibUnit.pas'])"
Check 'X7 LibPlain and LibUser active_fp are the same under every profile' `
  ((IsFp $bA['LibPlain.pas']) -and (IsFp $bA['LibUser.pas']) -and
   (@('LibPlain.pas', 'LibUser.pas' | Where-Object { ((Fp $bX[$_]) -ne (Fp $bA[$_])) -or ((Fp $bB[$_]) -ne (Fp $bA[$_])) -or ((Fp $bC[$_]) -ne (Fp $bA[$_])) }).Count -eq 0)) `
  "plain lib/A/B/C=$(Fp $bA['LibPlain.pas'])/$(Fp $bX['LibPlain.pas'])/$(Fp $bB['LibPlain.pas'])/$(Fp $bC['LibPlain.pas']) user=$(Fp $bA['LibUser.pas'])/$(Fp $bX['LibUser.pas'])"
$pdA = if ($null -ne $bA['LibUnit.pas']) { [string]$bA['LibUnit.pas'].pd } else { '<no row>' }
$pdX = if ($null -ne $bX['LibUnit.pas']) { [string]$bX['LibUnit.pas'].pd } else { '<no row>' }
$pdB = if ($null -ne $bB['LibUnit.pas']) { [string]$bB['LibUnit.pas'].pd } else { '<no row>' }
Check "X8 profile_digest: '' for the built-ins folder run, the project's 8-hex define digest for ProjA / ProjB (and they differ)" `
  (($pdA -eq '') -and ($pdX -cmatch '^[0-9a-f]{8}$') -and ($pdB -cmatch '^[0-9a-f]{8}$') -and ($pdX -ne $pdB)) "lib='$pdA' A='$pdX' B='$pdB'"
$pc = @(Sql $DbX "SELECT COUNT(*) AS n FROM project_copies")
Check 'X10 project_copies exists and the indexer writes no row of it (COND-SEL does)' (($pc.Count -eq 1) -and ([int]$pc[0].n -eq 0)) "rows=$(if ($pc.Count) { $pc[0].n } else { '<no table>' })"

# ---- X: an edit replaces the rows (no stale symbol, no stale role) ----
$lu = Join-Path $Work 'lib\LibUnit.pas'
$t = [IO.File]::ReadAllText($lu)
$t2 = $t.Replace("{`$IFDEF PROJ_Q}`r`n    procedure QOnly;`r`n{`$ENDIF}`r`n", '').Replace("{`$IFDEF PROJ_Q}`r`nprocedure TLibThing.QOnly;`r`nbegin`r`nend;`r`n{`$ENDIF}`r`n`r`n", '')
Check 'P2 the fixture edit applies (both PROJ_Q tests removed)' (($t2 -ne $t) -and ($t2 -notmatch 'IFDEF PROJ_Q'))
[IO.File]::WriteAllText($lu, $t2, [Text.Encoding]::ASCII)
(Get-Item $lu).LastWriteTime = (Get-Date).AddMinutes(1)
$rA2 = Run $Exe @('index', (Join-Path $Work 'lib'), '--db', $DbA)
$sA2 = CondSet $DbA 'LibUnit.pas'
$want2 = $Expected.Replace('proj_q=5', 'proj_q=4')
Check 'X11 incremental reindex after the edit: proj_q is undefined-only (4), the rest unchanged' (($rA2.Code -eq 0) -and ($sA2 -ceq $want2)) "got '$sA2'`n      want '$want2'"

# ---- X: --no-preprocess stores no header and no fingerprint ----
$DbN = Join-Path $WorkDir 'nopp.sqlite'
$rN = Run $Exe @('index', (Join-Path $Work 'lib'), '--db', $DbN, '--no-preprocess')
$nC = @(Sql $DbN "SELECT COUNT(*) AS n FROM file_conditionals"); $nB = @(Sql $DbN "SELECT COUNT(*) AS n FROM file_build")
Check 'X12 an index without the preprocessor writes neither header nor fingerprint rows (tables present)' `
  (($rN.Code -eq 0) -and ($nC.Count -eq 1) -and ([int]$nC[0].n -eq 0) -and ($nB.Count -eq 1) -and ([int]$nB[0].n -eq 0)) `
  "conds=$(if ($nC.Count) { $nC[0].n } else { '<no table>' }) build=$(if ($nB.Count) { $nB[0].n } else { '<no table>' })"

# ---- P1 / X9: an index built before the bump has no table; the next writable index adds them (additive) ----
if ($OldExe -and (Test-Path $OldExe)) {
  Assert-EngineCompanions -Exe $OldExe
  $Fresh = Join-Path $WorkDir 'fx-old'
  New-Item -ItemType Directory $Fresh -Force | Out-Null
  Copy-Item (Join-Path $PSScriptRoot '..\fixtures\cond_index\*') $Fresh -Recurse
  $DbO = Join-Path $WorkDir 'old.sqlite'
  $rO = Run (Resolve-Path $OldExe).Path @('index', (Join-Path $Fresh 'lib'), '--db', $DbO)
  Check 'P1 an index built by the pre-1.67 engine has none of the three tables' (($rO.Code -eq 0) -and ((Tables $DbO) -eq '')) "tables='$(Tables $DbO)'"
  $rM = Run $Exe @('index', (Join-Path $Fresh 'lib'), '--db', $DbO, '--force-reparse')
  Check 'X9 the 1.67 engine adds the tables to that index and fills LibUnit (the bump re-parse, here --force-reparse)' `
    (($rM.Code -eq 0) -and ((Tables $DbO) -eq 'file_build,file_conditionals,project_copies') -and ((CondSet $DbO 'LibUnit.pas') -ceq $Expected)) `
    "tables='$(Tables $DbO)' set='$(CondSet $DbO 'LibUnit.pas')'"
} else {
  Write-Host '[SKIP] P1 / X9 (no -OldExe / DRAGLINT_COND_OLD_EXE: the additive-migration pair needs a pre-1.67 engine)' -ForegroundColor Yellow
}

Write-Host ''
Write-Host ("run_cond_ext: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if (-not $env:DL_KEEP_WORKDIR -and (Test-Path $WorkDir)) { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:nFail -gt 0) { exit 1 } else { exit 0 }
} catch {
  Write-Host "FATAL: $($_.Exception.Message)" -ForegroundColor Red
  exit 2
}
