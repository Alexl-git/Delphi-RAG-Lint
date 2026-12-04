<#
  run_v166_GATE_A_proof.ps1 -- lane GATE-A (1.66): the compile gate PROVES that build 2 compiled the rewritten units.

  Before 1.66 the gate trusted any clean build of the project it was given. A project that does not compile the
  edited unit (a sibling copy, a unit outside the project, a same-named unit first on the search path) built clean
  and the gate kept a fix that does not compile at all. Since 1.66 ApplyGated puts a {$MESSAGE HINT 'dlgp-..'} at the
  top of every changed .pas/.dpr/.dpk for build 2 (built with /p:DCC_Hints=true), reads the hints back from the
  log and takes the lines out again; no other file is touched (CONTRACT: C:\TEMP\claude\lanes\v166\GATE-A\CONTRACT.md, TGateProof).

  Fixture tests\fixtures\refactor\gatefix: GfUnit.pas line 35 `Take(AWalk as TObject)`, AWalk an interface: the fix
  `Take(AWalk)` is E2010. Line 27 `Take(P as TObject)`: that fix compiles.
    N1  the breaking fix in copy A, gated by the SIBLING copy B's project: exit 1, REFUSED (not-compiled),
        A\GfUnit.pas byte-identical, B\GfDemo.dpr byte-identical and its time kept. THE RED: 1.65 exits 0
        and writes `Take(AWalk);` into A.
    P1  positive control, the good fix gated by A's own project: exit 0, `compile gate: proof: ... (1)`, line 27
        rewritten, no `dlgp` left in any file, the build-2 counts line shows 0 hint(s) (the proof hints are the
        gate's, not the project's).
    P2  the project hides hints (DCC_Hints=false): the gate builds with /p:DCC_Hints=true, so the proof still holds:
        exit 0, proved, no `dlgp` left.
    P3  a UTF-8 BOM unit: the proof line goes after the BOM and comes out again: exit 0, proved, the file starts
        with the BOM and is otherwise the fixed text.
  Needs dcc: SKIPs (exit 0) when rsvars.bat is missing.
#>
param(
  [string]$Exe    = '',
  [string]$Rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Continue'  # native stderr must not terminate; every call is checked by exit code
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  ok   $Name" } else { $script:Failed = $true; Write-Host "  FAIL $Name $Detail" -ForegroundColor Red }
}
if (-not (Test-Path $Rsvars)) { Write-Host "SKIP: no rsvars.bat ($Rsvars)" -ForegroundColor Yellow; exit 0 }
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fx  = (Resolve-Path "$PSScriptRoot\..\fixtures\refactor\gatefix").Path
$Tmp = Join-Path $env:TEMP ('v166gatea_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null
$Rule = 'redundant-as-tobject'
function New-Copy([string]$Tag) {
  $d = Join-Path $Tmp $Tag
  Copy-Item $Fx $d -Recurse
  return @{ Dir = $d; Proj = (Join-Path $d 'GfDemo.dproj'); Dpr = (Join-Path $d 'GfDemo.dpr'); Unit = (Join-Path $d 'GfUnit.pas'); Db = (Join-Path $d 'p.sqlite') }
}
function Index-Copy($C) {
  & { $ErrorActionPreference = 'Continue'; & $Exe index --project $C.Proj --db $C.Db --library-db none *> (Join-Path $Tmp ((Split-Path $C.Dir -Leaf) + '.index.log')) }
  if ($LASTEXITCODE -ne 0) { throw "index $($C.Dir) exit $LASTEXITCODE" }
}
function Fix($C, [int]$Line, [string]$Proj) {
  $a = @('lint', '--in', $C.Unit, '--db', $C.Db, '--enable', $Rule, '--fix', '--fix-rule', $Rule, '--fix-line', "$Line",
         '--apply', '--no-backup', '--rsvars', $Rsvars, '--project', $Proj)
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  return @{ Code = $LASTEXITCODE; Out = $out }
}
function Hash($p) { return (Get-FileHash $p -Algorithm SHA1).Hash }
function LineOf($p, [int]$n) { return (Get-Content $p)[$n - 1].Trim() }
function NoMarker($C) {
  foreach ($f in Get-ChildItem $C.Dir -File -Include *.pas, *.dpr, *.inc -Recurse) { if ([IO.File]::ReadAllText($f.FullName) -match 'dlgp-') { return $false } }
  return $true
}
try {
  # N1: the edit is in A, the gate builds B -- B builds clean without ever compiling A\GfUnit.pas
  $A = New-Copy 'n1a'; $B = New-Copy 'n1b'; Index-Copy $A
  $hA = Hash $A.Unit; $hB = Hash $B.Dpr; $mB = (Get-Item $B.Dpr).LastWriteTimeUtc
  $r = Fix $A 35 $B.Proj
  Check 'N1a exit 1' ($r.Code -eq 1) "exit $($r.Code) $($r.Out)"
  Check 'N1b REFUSED (not-compiled) names the unit' (($r.Out -match 'REFUSED \(not-compiled\)') -and ($r.Out -match 'GfUnit\.pas')) $r.Out
  Check 'N1c A\GfUnit.pas byte-identical' ((Hash $A.Unit) -eq $hA) (LineOf $A.Unit 35)
  Check 'N1d B\GfDemo.dpr byte-identical' ((Hash $B.Dpr) -eq $hB)
  Check 'N1e B\GfDemo.dpr last-write time kept (ms)' ([Math]::Abs(((Get-Item $B.Dpr).LastWriteTimeUtc - $mB).TotalMilliseconds) -lt 2)
  # P1: positive control, the project that compiles the unit
  $P = New-Copy 'p1'; Index-Copy $P; $hP = Hash $P.Dpr
  $r = Fix $P 27 $P.Proj
  Check 'P1a exit 0' ($r.Code -eq 0) "exit $($r.Code) $($r.Out)"
  Check 'P1b proof line' ($r.Out -match 'compile gate: proof: build 2 compiled every rewritten source file \(1\)') $r.Out
  Check 'P1c line 27 rewritten' ((LineOf $P.Unit 27) -eq 'Take(P);') (LineOf $P.Unit 27)
  Check 'P1d no proof line left' (NoMarker $P)
  Check 'P1e dpr byte-identical' ((Hash $P.Dpr) -eq $hP)
  Check 'P1f build 2 counts no proof hint' ($r.Out -match 'build 2 \(after the write\): 0 error\(s\), \d+ warning\(s\), 0 hint\(s\)') $r.Out
  # P2: hints hidden in the project -> the gate's own /p:DCC_Hints=true still proves
  $H = New-Copy 'p2'
  $x = [IO.File]::ReadAllText($H.Proj).Replace("<PropertyGroup Condition=`"'`$(Base)'!=''`">", "<PropertyGroup Condition=`"'`$(Base)'!=''`">`r`n<DCC_Hints>false</DCC_Hints>")
  [IO.File]::WriteAllText($H.Proj, $x, [Text.Encoding]::ASCII)
  Index-Copy $H
  $r = Fix $H 27 $H.Proj
  Check 'P2a exit 0' ($r.Code -eq 0) "exit $($r.Code) $($r.Out)"
  Check 'P2b proved despite DCC_Hints=false' ($r.Out -match 'compile gate: proof: build 2 compiled every rewritten source file \(1\)') $r.Out
  Check 'P2c line 27 rewritten' ((LineOf $H.Unit 27) -eq 'Take(P);') (LineOf $H.Unit 27)
  Check 'P2d no proof line left' (NoMarker $H)
  # P3: UTF-8 BOM unit
  $U = New-Copy 'p3'
  $bytes = [IO.File]::ReadAllBytes($U.Unit); [IO.File]::WriteAllBytes($U.Unit, [byte[]](0xEF, 0xBB, 0xBF) + $bytes)
  Index-Copy $U
  $r = Fix $U 27 $U.Proj
  Check 'P3a exit 0' ($r.Code -eq 0) "exit $($r.Code) $($r.Out)"
  Check 'P3b proved' ($r.Out -match 'compile gate: proof: build 2 compiled every rewritten source file \(1\)') $r.Out
  $after = [IO.File]::ReadAllBytes($U.Unit)
  Check 'P3c BOM kept first' (($after[0] -eq 0xEF) -and ($after[1] -eq 0xBB) -and ($after[2] -eq 0xBF))
  Check 'P3d no proof line left' (NoMarker $U)
  Check 'P3e line 27 rewritten' ((LineOf $U.Unit 27) -eq 'Take(P);') (LineOf $U.Unit 27)
}
finally { try { [IO.Directory]::Delete($Tmp, $true) } catch { } }
if ($script:Failed) { Write-Host 'FAILED' -ForegroundColor Red; exit 1 }
Write-Host 'run_v166_GATE_A_proof: PASS'
