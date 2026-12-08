<#
  run_v167_PTR167.ps1 -- the BUILT-IN type Pointer (and any System built-in) is never typed or bound as a project's
  GENERIC type of the same name (the Spring4D shape, spring4d\Source\Base\Spring.pas:2540 `Pointer<T> = record`):
  not as the element type of a non-generic TList subscript through a COND-SEL copy of System.Classes (Items: Pointer),
  not as the type of a variable / Result declared `Pointer`, and not as the target of the bare `Pointer` type use
  itself. 1.67 lane PTR167 (row COPY-PTR of C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt; its RED runner
  run_v169_EXT_COPY_PTR.ps1 + fixture v169\copy_ptr, lane/v169-ext-prep 26d842805, are superseded by this one):
  src\index\DRagLint.Index.CallResolver.pas ResolveTypeNameToSymbol + LookupTypeName bound the bare text 'Pointer'
  to the arity-1 generic.

  Fixture tests\fixtures\v167\ptr167: lib\System.Classes.pas (non-generic TList, POnly under PROJ_P) is a library
  root through a registry fixture; Spring.pas (project unit) declares Pointer<T>, Cardinal<T>, TBox<T> and uses a
  bare Pointer itself (S1); Twins.pas declares the non-generic TBox; PMain.pas markers P1..P8 (statements) and
  D1..D6 (type uses). ProjQ (PROJ_P) is indexed with settings.conditionalCopies off (control) and auto (the copy).
  I* = instrument.  P* = positive controls (green before and after).  X* = the contract (RED on 1.67 before PTR167).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v167_ptr167_$PID"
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
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v167\ptr167\*') $Work -Recurse
$Lib = Join-Path $Work 'lib'
$CopyPath = (Join-Path $Lib 'System.Classes.pas').ToLower()

# lib\ is a registry library path (the closure stops there); the fixture replaces the whole registry.
$regFix = Join-Path $WorkDir 'bds-registry.json'
$libPath = @{ 'Search Path' = $Lib; 'Browsing Path' = '' }
[IO.File]::WriteAllText($regFix, (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $libPath; Win64 = $libPath }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6))
$env:DRAGLINT_TEST_BDS_REGISTRY = $regFix
function SetCopies([string]$Value) {
  [IO.File]::WriteAllText((Join-Path $Work '.drag-lint.json'), ('{ "settings": { "conditionalCopies": "' + $Value + '" } }'), [Text.Encoding]::ASCII)
}
function Run([string[]]$A) {
  Push-Location $Work
  try { $out = (& { $ErrorActionPreference = 'Continue'; & $Exe @A 2>&1 | ForEach-Object { "$_" } }) -join "`n" }
  finally { Pop-Location }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Db, [string]$Q) {
  Push-Location $Work
  try { $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $Db --json --limit 0 2>$null }) -join "`n" }
  finally { Pop-Location }
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return ,@() }
  if ($null -eq $j) { return ,@() }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  return ,$out.ToArray()
}
# Markers: '// P<n>' / '// D<n>' in PMain.pas, '// S<n>' in Spring.pas -> line numbers.
$Lines = @{}
foreach ($u in @('PMain.pas', 'Spring.pas')) {
  $src = [IO.File]::ReadAllLines((Join-Path $Work $u))
  for ($i = 0; $i -lt $src.Length; $i++) { if ($src[$i] -match '// ([PDS]\d)\b') { $Lines[$Matches[1]] = $i + 1 } }
}
# One fact of one ref: '<type_qname>#<bound: gen = the Pointer<T> symbol, sym:<qname> = another symbol, - = none>' or
# 'none' (no row); Table = ref_types | ref_subscript_types; 'refs=0' when the ref is missing.
function FactAt([string]$Db, [string]$M, [string]$Kind, [string]$Name, [string]$Table) {
  $g = Sql $Db ("SELECT t.type_qname AS tq, t.type_symbol_id AS tid, (SELECT s.qualified_name FROM symbols s WHERE s.id = t.type_symbol_id) AS tsq, " +
                "r.id AS rid " +
                "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN $Table t ON t.ref_id = r.id " +
                "WHERE lower(f.path) LIKE '%\pmain.pas' AND r.start_line = $($Lines[$M]) AND r.kind = '$Kind' AND r.name_text = '$Name' ORDER BY r.start_col")
  if ($g.Count -lt 1) { return 'refs=0' }
  $r = $g[0]
  if ($null -eq $r.tq -and $null -eq $r.tid) { return 'none' }
  $b = if ($null -eq $r.tid) { '-' } elseif ($r.tsq -eq 'Spring.Pointer') { 'gen' } else { "sym:$($r.tsq)" }
  "$($r.tq)#$b"
}
# The binding of one type_use ref: the qualified name of refs.symbol_id, '-' unbound, 'refs=0' when missing.
function UseAt([string]$Db, [string]$Unit, [string]$M, [string]$Name) {
  $g = Sql $Db ("SELECT (SELECT s.qualified_name FROM symbols s WHERE s.id = r.symbol_id) AS q FROM refs r JOIN files f ON f.id = r.file_id " +
                "WHERE lower(f.path) LIKE '%\$($Unit.ToLower())' AND r.start_line = $($Lines[$M]) AND r.kind = 'type_use' AND r.name_text = '$Name' ORDER BY r.start_col")
  if ($g.Count -lt 1) { return 'refs=0' }
  if ($null -eq $g[0].q) { return '-' }
  $g[0].q
}
function IsGenericPointer([string]$F) { $F -like '*#gen' -or $F -like 'Spring.Pointer#*' }
function Snap([string]$Db) {
  [ordered]@{
    'P1.sub'    = FactAt $Db 'P1' 'read' 'L' 'ref_subscript_types'
    'P1.P'      = FactAt $Db 'P1' 'write' 'P' 'ref_types'
    'P2.sub'    = FactAt $Db 'P2' 'member-access' 'Items' 'ref_subscript_types'
    'P2.Items'  = FactAt $Db 'P2' 'member-access' 'Items' 'ref_types'
    'P2.Result' = FactAt $Db 'P2' 'write' 'Result' 'ref_types'
    'P4.N'      = FactAt $Db 'P4' 'write' 'N' 'ref_types'
    'P5.G'      = FactAt $Db 'P5' 'read' 'G' 'ref_types'
    'P6.C'      = FactAt $Db 'P6' 'write' 'C' 'ref_types'
    'P7.B'      = FactAt $Db 'P7' 'write' 'B' 'ref_types'
    'P8.GB'     = FactAt $Db 'P8' 'read' 'GB' 'ref_types'
    'D1.use'    = UseAt $Db 'PMain.pas' 'D1' 'Pointer'
    'D2.use'    = UseAt $Db 'PMain.pas' 'D2' 'Pointer'
    'D3.use'    = UseAt $Db 'PMain.pas' 'D3' 'Pointer'
    'D4.use'    = UseAt $Db 'PMain.pas' 'D4' 'Cardinal'
    'D5.use'    = UseAt $Db 'PMain.pas' 'D5' 'TBox'
    'D6.use'    = UseAt $Db 'PMain.pas' 'D6' 'TBox'
    'S1.use'    = UseAt $Db 'Spring.pas' 'S1' 'Pointer'
  }
}
function SnapText($S) { ($S.Keys | ForEach-Object { "$_=$($S[$_])" }) -join '; ' }

# ---- I: library index, markers, both project runs ----
$LibDb = Join-Path $WorkDir 'library.sqlite'
$rL = Run @('index', $Lib, '--db', $LibDb)
$libRows = Sql $LibDb "SELECT qualified_name AS q FROM symbols WHERE qualified_name IN ('System.Classes.TList', 'System.Classes.TList.Items')"
Check 'I1 private library index over lib\ built: TList + TList.Items read back (2 rows)' (($rL.Code -eq 0) -and ($libRows.Count -eq 2)) $rL.Out
Check 'I2 markers P1..P8 + D1..D6 (PMain.pas) and S1 (Spring.pas) found (15)' ($Lines.Count -eq 15) (($Lines.Keys | Sort-Object) -join ',')
SetCopies 'off'
$DbOff = Join-Path $WorkDir 'projQ-off.sqlite'
$rO = Run @('index', '--project', (Join-Path $Work 'ProjQ.dproj'), '--db', $DbOff, '--library-db', $LibDb)
$cOff = Sql $DbOff "SELECT c.file_id AS id FROM project_copies c"
$gen = Sql $DbOff "SELECT s.signature AS sig FROM symbols s WHERE s.qualified_name IN ('Spring.Pointer', 'Spring.Cardinal', 'Spring.TBox', 'Twins.TBox')"
Check 'I3 control run (copies off): indexed, no project_copies row, the fixture types Spring.Pointer / Spring.Cardinal / Spring.TBox / Twins.TBox are 4 symbols' `
  (($rO.Code -eq 0) -and ($cOff.Count -eq 0) -and ($gen.Count -eq 4)) "$($gen.Count) row(s)`n$($rO.Out)"
SetCopies 'auto'
$DbAuto = Join-Path $WorkDir 'projQ-auto.sqlite'
$rA = Run @('index', '--project', (Join-Path $Work 'ProjQ.dproj'), '--db', $DbAuto, '--library-db', $LibDb)
$cAuto = Sql $DbAuto "SELECT lower(f.path) AS p FROM project_copies c JOIN files f ON f.id = c.file_id"
Check 'I4 copy run (copies auto): exactly one project_copies row, lib\System.Classes.pas' `
  (($rA.Code -eq 0) -and ($cAuto.Count -eq 1) -and ($cAuto[0].p -eq $CopyPath)) "$($cAuto.Count) row(s)`n$($rA.Out)"
$O = Snap $DbOff; $A = Snap $DbAuto
$show = "off:  $(SnapText $O)`n      auto: $(SnapText $A)"
Check 'I5 instrument: every probed ref read back in both runs' (@(@($O.Values) + @($A.Values) | Where-Object { $_ -eq 'refs=0' }).Count -eq 0) $show
$pOnly = Sql $DbAuto ("SELECT s.qualified_name AS q FROM refs r JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id " +
                      "WHERE lower(f.path) LIKE '%\pmain.pas' AND r.kind = 'call' AND r.name_text = 'POnly' AND r.start_line = $($Lines['P3'])")
function Both([string]$Key, [scriptblock]$Ok) { (& $Ok $O[$Key]) -and (& $Ok $A[$Key]) }

# ---- P: positive controls (green before and after PTR167) ----
Check 'P1 control (library): the L[0] subscript carries no generic-Pointer fact' (-not (IsGenericPointer $O['P1.sub'])) $show
Check 'P2 copy is live: P3 L.POnly (PROJ_P-only) binds into the copy' (($pOnly.Count -eq 1) -and ($pOnly[0].q -eq 'System.Classes.TList.POnly')) $show
Check 'P3 Pointer<Integer> named WITH its type argument binds the project generic in both runs: G typed and its type use bound Spring.Pointer' `
  ((Both 'P5.G' { param($v) IsGenericPointer $v }) -and (Both 'D3.use' { param($v) $v -eq 'Spring.Pointer' })) $show
Check 'P4 a built-in with no project twin (N: Integer) is never typed by a project symbol' `
  (Both 'P4.N' { param($v) ($v -notlike '*#sym*') -and ($v -notlike '*#gen') }) $show
Check 'P5 the project''s own NON-generic TBox beside the generic TBox<T> still wins a bare TBox: B typed and its type use bound Twins.TBox' `
  ((Both 'P7.B' { param($v) $v -like '*#sym:Twins.TBox' }) -and (Both 'D5.use' { param($v) $v -eq 'Twins.TBox' })) $show
Check 'P6 TBox<Integer> WITH its argument binds the generic: GB typed and its type use bound Spring.TBox' `
  ((Both 'P8.GB' { param($v) $v -like '*#sym:Spring.TBox' }) -and (Both 'D6.use' { param($v) $v -eq 'Spring.TBox' })) $show

# ---- X: the contract (RED on 1.67 before PTR167) ----
Check 'X1 copy run: the L[0] subscript (non-generic TList, Items: Pointer) is NOT typed as the generic Spring.Pointer<T>' (-not (IsGenericPointer $A['P1.sub'])) $show
Check 'X2 copy run: L.Items[1] -- neither its subscript fact nor its type is the generic Spring.Pointer<T>' `
  ((-not (IsGenericPointer $A['P2.sub'])) -and (-not (IsGenericPointer $A['P2.Items']))) $show
Check 'X3 both runs: P (declared `P: Pointer`, the built-in) is NOT typed as the generic Spring.Pointer<T>' `
  (Both 'P1.P' { param($v) -not (IsGenericPointer $v) }) $show
Check 'X4 both runs: Result of `function Run(..): Pointer` is NOT typed as the generic Spring.Pointer<T>' `
  (Both 'P2.Result' { param($v) -not (IsGenericPointer $v) }) $show
Check 'X5 both runs: the bare type uses `: Pointer` (D1 result, D2 variable) are NOT bound to the generic Spring.Pointer<T>' `
  ((Both 'D1.use' { param($v) $v -ne 'Spring.Pointer' }) -and (Both 'D2.use' { param($v) $v -ne 'Spring.Pointer' })) $show
Check 'X6 both runs: a bare `Pointer` inside the unit that declares Pointer<T> (Spring.pas S1) is NOT bound to it' `
  (Both 'S1.use' { param($v) $v -ne 'Spring.Pointer' }) $show
Check 'X7 both runs: another built-in (C: Cardinal beside Cardinal<T>) -- neither C''s type nor its type use is the generic Spring.Cardinal<T>' `
  ((Both 'P6.C' { param($v) $v -notlike '*#sym:Spring.Cardinal' }) -and (Both 'D4.use' { param($v) $v -ne 'Spring.Cardinal' })) $show
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; $env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg; exit 2 }
$env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg
if (Test-Path $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
Write-Host ("v167 PTR167: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
