<#
  run_v167_COPYBIND.ps1 -- 1.67 COPYBIND-167: a generic container whose library unit the project holds as a
  COND-SEL PROJECT COPY types its elements exactly as through the library unit. `List[i].Member` binds to the
  element type's member, the subscript fact (ref_subscript_types on the list name) and the element fact
  (ref_element_types on the member) name the element type -- for an alias of TList<T> (the YADF shape,
  YADF.Groups.pas:171 `ATokens[i].Kind`), TList<T> spelled out, TObjectList<T> and TDictionary<K, V>.

  Before the fix the copy put TList / TDictionary among the PROJECT's type names, and the library collection
  recognizers (CallResolver LibraryListElementText / LibraryIndexedElementText) decline a name the project
  declares itself: 241 YADF refs went bound -> unbound once 1.67 copied System.Generics.Collections.

  Fixture tests\fixtures\v167\copybind (README there): lib\ is made a LIBRARY root through a registry fixture
  (DRAGLINT_TEST_BDS_REGISTRY), a private library index is built over lib\, ProjG (PROJ_G) is indexed twice:
  settings.conditionalCopies off (control: the library answers) and auto (the copy answers).

  I* = the instrument.  P* = positive controls.  X* = the contract (RED before COPYBIND-167).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v167_copybind_$PID",
  [switch]$Keep   # leave the work folder (DBs, fixture copy) for inspection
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
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v167\copybind\*') $Work -Recurse
$Lib = Join-Path $Work 'lib'
$CopyPath = (Join-Path $Lib 'System.Generics.Collections.pas').ToLower()

# lib\ is a registry library path (the closure stops there); the fixture replaces the whole registry.
$regFix = Join-Path $WorkDir 'bds-registry.json'
$libPath = @{ 'Search Path' = $Lib; 'Browsing Path' = '' }
[IO.File]::WriteAllText($regFix, (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $libPath; Win64 = $libPath }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6))
$env:DRAGLINT_TEST_BDS_REGISTRY = $regFix
$Manifest = Join-Path $Work '.drag-lint.json'
function SetCopies([string]$Value) {
  [IO.File]::WriteAllText($Manifest, ('{ "settings": { "conditionalCopies": "' + $Value + '" } }'), [Text.Encoding]::ASCII)
}

function Run([string[]]$A) {
  Push-Location $Work
  try { $out = (& { $ErrorActionPreference = 'Continue'; & $Exe @A 2>&1 | ForEach-Object { "$_" } }) -join "`n" }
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
  @(Sql $Db "SELECT f.path AS path, c.symbols AS sym FROM project_copies c JOIN files f ON f.id = c.file_id ORDER BY f.path")
}

# marker -> 1-based line of GMain.pas, and the list name / member each marker reads
$Main = Join-Path $Work 'GMain.pas'
$Lines = @{}
$src = [IO.File]::ReadAllLines($Main)
for ($i = 0; $i -lt $src.Length; $i++) { if ($src[$i] -match '// ([GCRTA]\d+)\b') { $Lines[$Matches[1]] = $i + 1 } }
$Names = @{ G1 = @('AToks', 'Kind'); G2 = @('ADirect', 'Kind'); G3 = @('AObjs', 'Size'); G4 = @('AMap', 'Kind') }

# One marker's answer: 'm=<member binding>|e=<element fact of the member>|s=<subscript fact of the list name>'.
function Snap([string]$Db) {
  $rows = @(Sql $Db ("SELECT r.start_line AS ln, r.kind AS kind, r.name_text AS nm, s.qualified_name AS q, " +
                     "et.type_qname AS et, st.type_qname AS st FROM refs r JOIN files f ON f.id = r.file_id " +
                     "LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN ref_element_types et ON et.ref_id = r.id " +
                     "LEFT JOIN ref_subscript_types st ON st.ref_id = r.id WHERE lower(f.path) LIKE '%\gmain.pas'"))
  $snap = [ordered]@{}
  foreach ($m in ($Lines.Keys | Sort-Object)) {
    $on   = @($rows | Where-Object { [int]$_.ln -eq $Lines[$m] })
    $list = @($on | Where-Object { ($_.kind -eq 'read') -and ($_.nm -eq $Names[$m][0]) })
    $mem  = @($on | Where-Object { ($_.kind -eq 'member-access') -and ($_.nm -eq $Names[$m][1]) })
    $mq = if ($mem.Count -eq 1) { if ($mem[0].q) { $mem[0].q } else { 'none' } } else { "members=$($mem.Count)" }
    $me = if (($mem.Count -eq 1) -and $mem[0].et) { $mem[0].et } else { '-' }
    $ls = if (($list.Count -eq 1) -and $list[0].st) { $list[0].st } else { '-' }
    $snap[$m] = "m=$mq|e=$me|s=$ls"
  }
  $snap
}
function SnapText($S) { ($S.Keys | ForEach-Object { "$_=$($S[$_])" }) -join '; ' }
$Want = [ordered]@{   # member binding | element fact of the member, per marker
  G1 = 'm=GMain.TTok.Kind|e=GMain.TTok'
  G2 = 'm=GMain.TTok.Kind|e=GMain.TTok'
  G3 = 'm=GMain.TItem.Size|e=GMain.TItem'
  G4 = 'm=GMain.TTok.Kind|e=GMain.TTok'
}
function MemberPart([string]$S) { ($S -split '\|')[0..1] -join '|' }
function SubPart([string]$S) { ($S -split '\|')[2] }
$What = @{ G1 = 'alias TTokList = TList<TTok> (YADF shape)'; G2 = 'TList<TTok>'; G3 = 'TObjectList<TItem>'; G4 = 'TDictionary<string, TTok> (value type)' }

# ---- I: the private library (folder index over lib\ = built-ins), the markers ----
$LibDb = Join-Path $WorkDir 'library.sqlite'
$rL = Run @('index', $Lib, '--db', $LibDb)
Check 'I1 private library index over lib\ built' (($rL.Code -eq 0) -and (Test-Path $LibDb)) $rL.Out
Check 'I2 the markers G1..G4, C1, R1, R2, T1, T2, A1, A2 are found in GMain.pas' (($Lines.Count -eq 11) -and $Lines.ContainsKey('C1') -and $Lines.ContainsKey('R2') -and $Lines.ContainsKey('T2') -and $Lines.ContainsKey('A2')) (($Lines.Keys | Sort-Object) -join ',')
$C1Line = $Lines['C1']; $R1Line = $Lines['R1']; $R2Line = $Lines['R2']; $T1Line = $Lines['T1']; $T2Line = $Lines['T2']
$PickLine = 1 + [Array]::IndexOf($src, ($src | Where-Object { $_ -match '^function Pick\(' } | Select-Object -First 1))
$A1Line = $Lines['A1']; $A2Line = $Lines['A2']
foreach ($k in 'C1', 'R1', 'R2', 'T1', 'T2', 'A1', 'A2') { $Lines.Remove($k) | Out-Null }   # read by GOnlyAt / RoutineAt, not by Snap
# The copy marker C1 `ADirect.GOnly`: GOnly exists only in the PROJECT build of the container unit (PROJ_G).
function GOnlyAt([string]$Db) {
  $g = @(Sql $Db ("SELECT f2.path AS p FROM refs r JOIN files f ON f.id = r.file_id JOIN call_edges ce ON ce.ref_id = r.id " +
                  "JOIN symbols s ON s.id = ce.target_symbol_id JOIN files f2 ON f2.id = s.file_id " +
                  "WHERE lower(f.path) LIKE '%\gmain.pas' AND r.kind = 'call' AND r.name_text = 'GOnly' AND r.start_line = $C1Line"))
  if ($g.Count -eq 1) { if (([string]$g[0].p).ToLower() -eq $CopyPath) { 'copy' } else { 'other' } } else { "edges=$($g.Count)" }
}

# R1 / R2: the routine a bare call (GText(..)) or a parenless read (GYear) on that line of GMain binds to, or 'none'.
function RoutineAt([string]$Db, [int]$Line, [string]$Name) {
  $g = @(Sql $Db ("SELECT s.qualified_name AS q FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id " +
                  "WHERE lower(f.path) LIKE '%\gmain.pas' AND r.name_text = '$Name' AND r.start_line = $Line"))
  if ($g.Count -ne 1) { return "refs=$($g.Count)" }
  if ($g[0].q) { [string]$g[0].q } else { 'none' }
}
# P7: GInit's `GClassesOnly` -- a routine ONLY the copy declares -- binds into the copy (the filter drops a copy only beside an own one).
function ClassesOnlyAt([string]$Db) {
  $g = @(Sql $Db ("SELECT f2.path AS p FROM refs r JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id JOIN files f2 ON f2.id = s.file_id " +
                  "WHERE lower(f.path) LIKE '%\ginit.pas' AND r.kind = 'call' AND r.name_text = 'GClassesOnly'"))
  if ($g.Count -eq 1) { [IO.Path]::GetFileName([string]$g[0].p) } else { "bound=$($g.Count)" }
}
# T1 / T2: what a generic type TEXT names. `TArray<TTok>` (Pick's parameter, its type_use and the AArr read on T1) can never be
# the non-generic static class TArray the container unit also declares; `TList<TTok>.Create` (T2) never the non-generic
# System.Classes TList. Answer per ref: '<type qname>@<file leaf or ->' (ref_types) / 'use:<bound qname or none>' (type_use).
function TypeAt([string]$Db, [int]$Line, [string]$Kind, [string]$Name) {
  $g = @(Sql $Db ("SELECT r.kind AS k, s.qualified_name AS q, t.type_qname AS tq, (SELECT f2.path FROM symbols s2 JOIN files f2 ON f2.id = s2.file_id WHERE s2.id = t.type_symbol_id) AS tp " +
                  "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN ref_types t ON t.ref_id = r.id " +
                  "WHERE lower(f.path) LIKE '%\gmain.pas' AND r.start_line = $Line AND r.kind = '$Kind' AND r.name_text = '$Name' ORDER BY r.start_col"))
  if ($g.Count -lt 1) { return 'refs=0' }
  if ($Kind -eq 'type_use') { return "use:$(if ($g[0].q) { $g[0].q } else { 'none' })" }
  "$($g[0].tq)@$(if ($g[0].tp) { [IO.Path]::GetFileName([string]$g[0].tp) } else { '-' })"
}
# A1: `AToks.Count` -- a member of the library generic reached through the project ALIAS TTokList = TList<TTok>.
# Answer: 'sym:<qname>@<file leaf>' (bound to a symbol of this index), 'ext:<library name>' (refs.external_target) or 'none'.
function BindingAt([string]$Db, [int]$Line, [string]$Name) {
  $g = @(Sql $Db ("SELECT s.qualified_name AS q, (SELECT f2.path FROM files f2 WHERE f2.id = s.file_id) AS p, r.external_target AS x " +
                  "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id " +
                  "WHERE lower(f.path) LIKE '%\gmain.pas' AND r.start_line = $Line AND r.kind = 'member-access' AND r.name_text = '$Name'"))
  if ($g.Count -ne 1) { return "refs=$($g.Count)" }
  if ($g[0].q) { return "sym:$($g[0].q)@$([IO.Path]::GetFileName([string]$g[0].p))" }
  if ($g[0].x) { return "ext:$($g[0].x)" }
  'none'
}
# A2 / X11: what a ref answers at all -- 'sym:<qname>', 'edge:<qname>/<confidence>' (call edge, ambiguous kept), 'ext:<library name>' or 'none'.
# AKind/ACol pick the ref: the N-th ref of that kind and name on the line (1-based, by column).
function AnswerAt([string]$Db, [int]$Line, [string]$Kind, [string]$Name, [int]$Nth = 1) {
  $g = @(Sql $Db ("SELECT s.qualified_name AS q, r.external_target AS x, (SELECT s2.qualified_name FROM symbols s2 WHERE s2.id = ce.target_symbol_id) AS t, ce.confidence AS c " +
                  "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id " +
                  "WHERE lower(f.path) LIKE '%\gmain.pas' AND r.start_line = $Line AND r.kind = '$Kind' AND r.name_text = '$Name' ORDER BY r.start_col"))
  if ($g.Count -lt $Nth) { return "refs=$($g.Count)" }
  $r = $g[$Nth - 1]
  if ($r.q) { return "sym:$($r.q)" }
  if ($r.t) { return "edge:$($r.t)/$($r.c)" }
  if ($r.x) { return "ext:$($r.x)" }
  'none'
}
# ---- P: control, conditionalCopies off -- the library answers ----
SetCopies 'off'
$DbOff = Join-Path $WorkDir 'projG-off.sqlite'
$rO = Run @('index', '--project', (Join-Path $Work 'ProjG.dproj'), '--db', $DbOff, '--library-db', $LibDb)
$offFiles = @(Sql $DbOff "SELECT lower(path) AS p FROM files" | ForEach-Object { $_.p })
Check 'I3 control: ProjG indexed with copies off -- no project_copies row, the container unit not in the project index' `
  (($rO.Code -eq 0) -and (@(Copies $DbOff).Count -eq 0) -and ($offFiles -notcontains $CopyPath)) "files: $($offFiles -join ', ')`n$($rO.Out)"
$C = Snap $DbOff
$cm = [ordered]@{}; foreach ($m in $C.Keys) { $cm[$m] = MemberPart $C[$m] }
Check 'P1 control: through the LIBRARY unit every marker binds its member, and the element fact names the element type' `
  ((SnapText $cm) -eq (SnapText $Want)) "got:  $(SnapText $cm)`n      want: $(SnapText $Want)"
Check 'P2 control: the list subscript fact (ref_subscript_types) names the element type for G1..G3' `
  (((SubPart $C['G1']) -eq 's=GMain.TTok') -and ((SubPart $C['G2']) -eq 's=GMain.TTok') -and ((SubPart $C['G3']) -eq 's=GMain.TItem')) (SnapText $C)
Check 'P3 control: C1 ADirect.GOnly has no edge (the library build of the container unit has no GOnly)' ((GOnlyAt $DbOff) -eq 'edges=0') (GOnlyAt $DbOff)
$r1o = RoutineAt $DbOff $R1Line 'GText'; $r2o = RoutineAt $DbOff $R2Line 'GYear'
Check 'P6 control: through the library R1 GText(..) and R2 GYear bind to the project''s own GUtil routines' (($r1o -eq 'GUtil.GText') -and ($r2o -eq 'GUtil.GYear')) "R1 $r1o  R2 $r2o"
$to = @((TypeAt $DbOff $PickLine 'type_use' 'TArray'), (TypeAt $DbOff $T1Line 'read' 'AArr'), (TypeAt $DbOff $T2Line 'member-access' 'Create'))
$a1o = BindingAt $DbOff $A1Line 'Count'
Check 'P9 control: through the library A1 AToks.Count (alias of TList<TTok>) answers the library name' ($a1o -eq 'ext:System.Generics.Collections.TList.Count') "got '$a1o'"
$a2o = AnswerAt $DbOff $A2Line 'call' 'Add' 2; $x11o = AnswerAt $DbOff $Lines['G2'] 'index-access' '[]'
Check 'P10 control: through the library the chained B.Add(K).Add(K) and the [] of G2 answer the library names' (($a2o -eq 'ext:System.Classes.TBuilder.Add') -and ($x11o -eq 'ext:System.Generics.Collections.TList.Items')) "A2 '$a2o'  G2[] '$x11o'"
$x13o = AnswerAt $DbOff $T2Line 'member-access' 'Create'
Check 'P11 control: through the library T2 TList<TTok>.Create answers the library constructor by name' ($x13o -eq 'ext:System.Generics.Collections.TList.Create') "got '$x13o'"
Check 'P8 control: through the library TArray<TTok> / TList<TTok>.Create are typed by text only (use unbound, TArray@-, TList@-)' (($to -join ' ') -eq 'use:none TArray@- TList@-') ($to -join ' ')

# ---- X: conditionalCopies auto -- the container units are project copies ----
SetCopies 'auto'
$DbAuto = Join-Path $WorkDir 'projG-auto.sqlite'
$rA = Run @('index', '--project', (Join-Path $Work 'ProjG.dproj'), '--db', $DbAuto, '--library-db', $LibDb)
$cA = @(Copies $DbAuto)
$cLeaf = ($cA | ForEach-Object { [IO.Path]::GetFileName([string]$_.path) + '=' + [string]$_.sym }) -join ','
Check 'I4 copies auto: System.Classes.pas and System.Generics.Collections.pas copied, attributed to proj_g' `
  (($rA.Code -eq 0) -and ($cLeaf -eq 'System.Classes.pas=proj_g,System.Generics.Collections.pas=proj_g')) "copies: $cLeaf`n$($rA.Out)"
Check 'I5 the copy is live: C1 ADirect.GOnly (project build only) binds into the project copy' ((GOnlyAt $DbAuto) -eq 'copy') (GOnlyAt $DbAuto)
$X = Snap $DbAuto
foreach ($m in $Want.Keys) {
  Check "X$($m.Substring(1)) $m $($What[$m]) through the COPY: member bound, element + subscript facts as through the library" `
    ($X[$m] -eq $C[$m]) "copy '$($X[$m])'  library '$($C[$m])'"
}
Check 'X5 the copy run answers every marker exactly like the library run' ((SnapText $X) -eq (SnapText $C)) "library: $(SnapText $C)`n      copy:    $(SnapText $X)"
$r1a = RoutineAt $DbAuto $R1Line 'GText'; $r2a = RoutineAt $DbAuto $R2Line 'GYear'
Check 'X6 R1 bare call GText(..): the project''s own GUtil.GText still wins beside the COPY''s System.Classes.GText' ($r1a -eq 'GUtil.GText') "got '$r1a'"
Check 'X7 R2 parenless GYear: the project''s own GUtil.GYear still wins beside the COPY''s System.Classes.GYear' ($r2a -eq 'GUtil.GYear') "got '$r2a'"
Check 'P7 control: GClassesOnly, declared only by the copy, still binds into it (a copy routine alone is not dropped)' ((ClassesOnlyAt $DbAuto) -eq 'System.Classes.pas') (ClassesOnlyAt $DbAuto)
$tu = TypeAt $DbAuto $PickLine 'type_use' 'TArray'; $ta = TypeAt $DbAuto $T1Line 'read' 'AArr'; $tc = TypeAt $DbAuto $T2Line 'member-access' 'Create'
Check 'X8 T1 TArray<TTok> through the COPY: the type use and the AArr read are NOT the copy''s non-generic class TArray (as the library: unbound, text TArray)' (($tu -eq 'use:none') -and ($ta -eq 'TArray@-')) "use '$tu'  AArr '$ta'"
$a1a = BindingAt $DbAuto $A1Line 'Count'
Check 'X10 A1 AToks.Count through the COPY: the alias of a copied generic still answers -- bound to the copy''s TList.Count' ($a1a -eq 'sym:System.Generics.Collections.TList.Count@System.Generics.Collections.pas') "got '$a1a'"
$a2a = AnswerAt $DbAuto $A2Line 'call' 'Add' 2; $x11a = AnswerAt $DbAuto $Lines['G2'] 'index-access' '[]'
Check 'X11 the [] of G2 (ADirect: TList<TTok>) through the COPY still answers -- the copy''s TList.Items, the member the library run names' (($x11a -eq ('sym:' + $x11o.Substring(4))) -or ($x11a -eq ('edge:' + $x11o.Substring(4) + '/certain'))) "copy '$x11a'  library '$x11o'"
Check 'X12 A2 the chained .Add(K) on a COPY class whose first Add is an overload tie still answers (an edge into the copy or the library name)' ($a2a -ne 'none') "got '$a2a'"
$x13a = AnswerAt $DbAuto $T2Line 'member-access' 'Create'
Check 'X13 T2 TList<TTok>.Create through the COPY binds the copy''s generic TList.Create (the class-ref receiver keeps its type arguments)' (($x13a -eq 'sym:System.Generics.Collections.TList.Create') -or ($x13a -like 'edge:System.Generics.Collections.TList.Create/*')) "got '$x13a'"
Check 'X9 T2 TList<TTok>.Create through the COPY: typed by the generic TList, never the non-generic System.Classes TList' ($tc -eq 'System.Generics.Collections.TList@System.Generics.Collections.pas') "got '$tc'"
# ---- P: the filter's control -- ProjH lists the two container units WITH an in-path: they are the project's
#      OWN units (no project_copies row), a TList the project declares itself, and the library recognizers
#      decline as they always did for a project's own TList. ----
SetCopies 'off'
# lib\ is NOT a library root for this run: a registry fixture with no library path at all.
$regOwn = Join-Path $WorkDir 'bds-registry-own.json'
$noPath = @{ 'Search Path' = ''; 'Browsing Path' = '' }
[IO.File]::WriteAllText($regOwn, (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $noPath; Win64 = $noPath }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6))
$env:DRAGLINT_TEST_BDS_REGISTRY = $regOwn
$DbOwn = Join-Path $WorkDir 'projH-own.sqlite'
$rH = Run @('index', '--project', (Join-Path $Work 'ProjH.dproj'), '--db', $DbOwn, '--library-db', $LibDb)
$env:DRAGLINT_TEST_BDS_REGISTRY = $regFix
Check 'P4 ProjH: the container units are indexed as project units, no project_copies row' `
  (($rH.Code -eq 0) -and (@(Copies $DbOwn).Count -eq 0) -and
   (@(Sql $DbOwn "SELECT lower(path) AS p FROM files" | Where-Object { $_.p -eq $CopyPath }).Count -eq 1)) $rH.Out
$Z = Snap $DbOwn
Check 'P5 control: a TList the project declares ITSELF still makes the library recognizer decline (G1, G2 unbound)' `
  (((MemberPart $Z['G1']) -eq 'm=none|e=-') -and ((MemberPart $Z['G2']) -eq 'm=none|e=-')) (SnapText $Z)
} finally {
  $env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg
  Write-Host ''
  Write-Host ("run_v167_COPYBIND: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
  if ((-not $Keep) -and (Test-Path $WorkDir)) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
}
if ($script:nFail -gt 0) { exit 1 } else { exit 0 }
