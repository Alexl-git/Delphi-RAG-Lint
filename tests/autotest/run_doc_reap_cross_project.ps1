<#
  run_doc_reap_cross_project.ps1 -- 1.67 DOC-REAP-FIX (HIGH, data loss; found by COND-DOC finding 1).

  Owner rule: each project's notes live under its own project label and OTHER PROJECTS NEVER TOUCH
  THEM; a legacy untagged note is never lost. Before this fix `document` for ProjB deleted ProjA's
  untagged entries in a shared unit through Doc.SharedFacts' legacy reaping:
    * 'main block (ProjA.dpr)' failed PlausibleEntry (the engine's own label has a space);
    * 'SharedUnit.TShared.XWork (SharedUnit.pas)' was "vouched absent" because ProjB's index holds
      SharedUnit.pas -- while ProjB's defines compile XWork (and Mid's call to Work) out.

  Fixture tests\fixtures\doc_reap_xproj: shared\SharedUnit.pas (XWork only with PROJ_X, YWork only
  without, Mid calls Work only with PROJ_X; Gone holds a hand-written block), shared\SharedPlain.pas
  (no conditional code; PlainHelper holds a hand-written block), ProjA (PROJ_X), ProjB (no define),
  lib\ = a private library root through a registry fixture. Every DB is private; nothing real is
  indexed or written.

  I* = the instrument.  A* = document ProjA (first writer).  B* = document ProjB: ProjA's notes
  survive (RED before the fix).  C* = ProjA again: ProjB's notes survive.  D* = fixed point.
  P* = positive controls: same-project reaping still removes what it should.  R1 = real-DB guard.
  E* = 1.67 TAILS167 R2: the CHECKER agrees with the WRITERS. A stale managed facts block is
  reported as doc-engine-refresh (the 1.61 split), not doc-drift -- which is why `lint --rule
  doc-drift` read 0 on these out-of-project units; the checker does run there (P4). The real
  disagreement was ProjB's Mid: doc-engine-refresh offered it as fixable while `document` REFUSES
  it (B7) and `lint --fix` silently planned no edit for it.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_doc_reap_$PID",
  [switch]$KeepWork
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\doc_reap_xproj\*') $Work -Recurse
$Lib = Join-Path $Work 'lib'

# The REAL platform libraries must not move (real-DB guard).
$realLibs = @(Get-ChildItem 'C:\Projects\.drag-lint' -Filter 'library-*.sqlite' -ErrorAction SilentlyContinue)
$realBefore = @($realLibs | ForEach-Object { "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" })

$regFix = Join-Path $WorkDir 'bds-registry.json'
$libPath = @{ 'Search Path' = $Lib; 'Browsing Path' = '' }
[IO.File]::WriteAllText($regFix, (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $libPath; Win64 = $libPath }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6))
$env:DRAGLINT_TEST_BDS_REGISTRY = $regFix
[IO.File]::WriteAllText((Join-Path $Work '.drag-lint.json'), '{ "settings": { "conditionalCopies": "auto" } }', [Text.Encoding]::ASCII)

function Run([string[]]$A) {
  Push-Location $Work
  try { $out = (& { $ErrorActionPreference = 'Continue'; & $Exe @A 2>&1 | ForEach-Object { "$_" } }) -join "`n" }
  finally { Pop-Location }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
$Shared = Join-Path $Work 'shared\SharedUnit.pas'
$Plain  = Join-Path $Work 'shared\SharedPlain.pas'
$LibDb  = Join-Path $WorkDir 'library-Win32.sqlite'
$DbA    = Join-Path $WorkDir 'ProjA.sqlite'
$DbB    = Join-Path $WorkDir 'ProjB.sqlite'
$ProjA  = Join-Path $Work 'ProjA\ProjA.dproj'
$ProjB  = Join-Path $Work 'ProjB\ProjB.dproj'
function IndexA { Run @('index', '--project', $ProjA, '--db', $DbA, '--library-db', $LibDb) }
function IndexB { Run @('index', '--project', $ProjB, '--db', $DbB, '--library-db', $LibDb) }
# document refuses a stale index, and both indexes hold the shared units: reindex both after every write.
function DocA { $r = Run @('document', '--project', $ProjA, '--db', $DbA, '--apply', '--no-backup', '--document-third-party'); $null = IndexA; $null = IndexB; $r }
function DocB { $r = Run @('document', '--project', $ProjB, '--db', $DbB, '--apply', '--no-backup', '--document-third-party'); $null = IndexA; $null = IndexB; $r }
# A whole-run refusal (stale index) writes nothing; a per-declaration REFUSED is an answer (B7).
function Ran($R) { ($R.Code -eq 0) -and ($R.Out -notmatch 'NOTHING was rendered or written') }

# The $Label line of the doc block right above the FIRST line matching $DeclRx.
function CalledFrom([string]$File, [string]$DeclRx, [string]$Label = 'Called from:') {
  $lines = [IO.File]::ReadAllLines($File)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match $DeclRx) {
      for ($j = $i - 1; ($j -ge 0) -and ($lines[$j].TrimStart().StartsWith('///')); $j--) {
        if ($lines[$j].Contains($Label)) { return $lines[$j].Trim() }
      }
      return ''
    }
  }
  ''
}
function HasAll([string]$Line, [string[]]$Entries) { foreach ($e in $Entries) { if (-not $Line.Contains($e)) { return $false } }; $true }
# The 1-based first line of the doc block right above the FIRST line matching $DeclRx (0 = none).
function DocStart([string]$File, [string]$DeclRx) {
  $lines = [IO.File]::ReadAllLines($File)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match $DeclRx) {
      $j = $i - 1
      while (($j -ge 0) -and $lines[$j].TrimStart().StartsWith('///')) { $j-- }
      if ($j -eq ($i - 1)) { return 0 } else { return $j + 2 }
    }
  }
  0
}
# Checker vs writer on one unit: doc-engine-refresh lines the checker offers as fixable (no 'not
# auto-fixed' suffix) and the count `lint --fix` (dry run) actually plans.
function Agreement([string]$Db, [string]$Unit) {
  $rep = (Run @('lint', $Unit, '--db', $Db, '--project-rules', '--rule', 'doc-engine-refresh')).Out
  $fix = (Run @('lint', $Unit, '--db', $Db, '--project-rules', '--rule', 'doc-engine-refresh', '--fix')).Out
  $offered = @(($rep -split "`n") | Where-Object { ($_ -match 'doc-engine-refresh:') -and ($_ -notmatch 'not auto-fixed') })
  $m = [regex]::Match($fix, 'autofix: (\d+) fixable')
  [pscustomobject]@{ Offered = $offered; Planned = $(if ($m.Success) { [int]$m.Groups[1].Value } else { 0 }); Report = $rep; Fix = $fix }
}

# ---- I: private library + the two projects ----
$rL = Run @('index', $Lib, '--db', $LibDb)
$rA = IndexA; $rB = IndexB
Check 'I1 library + ProjA + ProjB indexed' (($rL.Code -eq 0) -and ($rA.Code -eq 0) -and ($rB.Code -eq 0)) "$($rL.Out)`n$($rA.Out)`n$($rB.Out)"
function Inactive([string]$Db) {
  $o = (Run @('sql', '--query', "select count(*) as n from pp_regions r join files f on f.id = r.file_id where r.active = 0 and f.path like '%\SharedUnit.pas'", '--db', $Db)).Out
  $m = [regex]::Match($o, '(?m)^\s*(\d+)\s*$'); if ($m.Success) { [int]$m.Groups[1].Value } else { -1 }
}
$inA = Inactive $DbA; $inB = Inactive $DbB
Check 'I2 the builds differ: SharedUnit.pas has inactive branches in BOTH indexes (IFNDEF in ProjA, IFDEF in ProjB)' (($inA -gt 0) -and ($inB -gt 0)) "ProjA=$inA ProjB=$inB"

# ---- A: ProjA documents first (writes untagged, the first writer) ----
$dA = DocA
$work0 = CalledFrom $Shared '^\s*procedure Work;'
Check 'A1 ProjA wrote TShared.Work: main block (ProjA.dpr), Mid, XWork' `
  ((Ran $dA) -and (HasAll $work0 @('main block (ProjA.dpr)', 'SharedUnit.TShared.Mid (SharedUnit.pas)', 'SharedUnit.TShared.XWork (SharedUnit.pas)'))) "$work0`n$($dA.Out)"
$helper = CalledFrom $Plain '^procedure PlainHelper;'
Check 'A2 PlainHelper keeps the hand-written foreign "main block (Other.dpr)" (unconditional unit)' ($helper.Contains('main block (Other.dpr)')) $helper
Check 'P1 positive control: PlainHelper''s deleted caller SharedPlain.OldCaller is reaped (same unit, no conditional code)' `
  ((-not $helper.Contains('OldCaller')) -and $helper.Contains('SharedPlain.PlainWork (SharedPlain.pas)')) $helper
$gone = CalledFrom $Shared '^\s*procedure Gone;'
Check 'A3 Gone keeps the hand-written foreign "main block (Other.dpr)" (conditional unit)' ($gone.Contains('main block (Other.dpr)')) $gone
Check 'P2 positive control: Gone''s deleted caller TShared.OldGone is reaped although SharedUnit has inactive branches (its name is in none)' `
  ((-not $gone.Contains('OldGone')) -and $gone.Contains('main block (ProjA.dpr)')) $gone

# ---- B: ProjB documents: ProjA's notes must survive ----
$dB = DocB
$work1  = CalledFrom $Shared '^\s*procedure Work;'
$plain1 = CalledFrom $Plain '^procedure PlainWork;'
Check 'B1 no divergence: PlainWork keeps ProjA''s "main block (ProjA.dpr)" and gains ProjB''s' `
  ((Ran $dB) -and (HasAll $plain1 @('main block (ProjA.dpr)', 'main block (ProjB.dpr)'))) "$plain1`n$($dB.Out)"
Check 'B2 TShared.Work keeps ProjA''s "main block (ProjA.dpr)"' ($work1.Contains('main block (ProjA.dpr)')) $work1
Check 'B3 TShared.Work keeps ProjA''s XWork (a caller ProjB''s defines compile out)' ($work1.Contains('SharedUnit.TShared.XWork (SharedUnit.pas)')) $work1
Check 'B4 TShared.Work keeps ProjA''s Mid (a caller ProjB compiles, whose CALL ProjB compiles out)' ($work1.Contains('SharedUnit.TShared.Mid (SharedUnit.pas)')) $work1
Check 'B5 control: TShared.Work gains ProjB''s own callers (YWork, main block (ProjB.dpr)) under ProjB''s tag' `
  ($work1.Contains('[ProjB]SharedUnit.TShared.YWork (SharedUnit.pas)') -and $work1.Contains('[ProjB]main block (ProjB.dpr)')) $work1
$gone1 = CalledFrom $Shared '^\s*procedure Gone;'
$mid1 = CalledFrom $Shared '^\s*procedure Mid;' 'Calls:'
Check 'B7 outbound: ProjB does not delete ProjA''s "Calls: ...Work" on Mid (a call ProjB''s defines compile out): it REFUSES the declaration' `
  ($mid1.Contains('SharedUnit.TShared.Work') -and ($dB.Out -match 'REFUSED SharedUnit\.TShared\.Mid')) "$mid1`n$($dB.Out)"
Check 'B6 Gone keeps ProjA''s "main block (ProjA.dpr)" and "main block (Other.dpr)"' (HasAll $gone1 @('main block (ProjA.dpr)', 'main block (Other.dpr)', 'main block (ProjB.dpr)')) $gone1

# ---- C: ProjA again: ProjB's notes survive, ProjA's converge under its tag ----
$dA2 = DocA
$work2 = CalledFrom $Shared '^\s*procedure Work;'
$all = @('[ProjA]main block (ProjA.dpr)', '[ProjA]SharedUnit.TShared.Mid (SharedUnit.pas)', '[ProjA]SharedUnit.TShared.XWork (SharedUnit.pas)',
         '[ProjB]main block (ProjB.dpr)', '[ProjB]SharedUnit.TShared.YWork (SharedUnit.pas)')
Check 'C1 ProjA again: TShared.Work holds both projects'' callers, each under its own tag' ((Ran $dA2) -and (HasAll $work2 $all)) "$work2`n$($dA2.Out)"

# ---- D: fixed point ----
$shaS = (Get-FileHash $Shared -Algorithm SHA256).Hash; $shaP = (Get-FileHash $Plain -Algorithm SHA256).Hash
$null = DocB; $null = DocA
Check 'D1 fixed point: ProjB then ProjA again change neither shared unit' `
  (((Get-FileHash $Shared -Algorithm SHA256).Hash -eq $shaS) -and ((Get-FileHash $Plain -Algorithm SHA256).Hash -eq $shaP)) (CalledFrom $Shared '^\s*procedure Work;')

# ---- E: ProjB's checker agrees with ProjB's writers (TAILS167 R2; RED before the fix) ----
$ddMid = (Run @('doc-drift', '--qname', 'SharedUnit.TShared.Mid', '--db', $DbB)).Out
Check 'E1 ProjB''s checker still reports Mid''s block but does NOT offer it as fixable: document REFUSES it (B7)' `
  (($ddMid -match 'ddFactsBlockStale') -and ($ddMid -match 'not auto-fixed') -and ($ddMid -notmatch '\[FIXABLE\]')) $ddMid
$agB = Agreement $DbB $Shared
Check 'E2 ProjB on SharedUnit.pas: every doc-engine-refresh offered as fixable is one lint --fix plans (and one is)' `
  (($agB.Offered.Count -eq $agB.Planned) -and ($agB.Planned -ge 1)) "offered=$($agB.Offered.Count) planned=$($agB.Planned)`n$($agB.Report)`n$($agB.Fix)"

# ---- P3: same-project reaping of a TAGGED note still works ----
$dprA = Join-Path $Work 'ProjA\ProjA.dpr'
$txt = [IO.File]::ReadAllText($dprA)
[IO.File]::WriteAllText($dprA, $txt.Replace("    S.Work;`r`n", ''), [Text.Encoding]::ASCII)
$null = IndexA
$dA3 = DocA
Check 'P3a document ProjA ran on the edited program (not refused)' (Ran $dA3) $dA3.Out
$work3 = CalledFrom $Shared '^\s*procedure Work;'
Check 'P3 positive control: ProjA drops the call in its main block -> ProjA''s run reaps its own "main block (ProjA.dpr)", keeps the rest' `
  ((-not $work3.Contains('main block (ProjA.dpr)')) -and (HasAll $work3 ($all | Select-Object -Skip 1))) "$work3`n$($dA3.Out)"

# ---- P4: the checker DOES fire on an out-of-project unit (shared\ is outside ProjA\): a stale
#      vouchable untagged caller is offered as fixable, and the writer rewrites that block ----
$txt = [IO.File]::ReadAllText($Shared)
[IO.File]::WriteAllText($Shared, $txt.Replace('Called from: main block (Other.dpr), ', 'Called from: main block (Other.dpr), SharedUnit.TShared.OldGone (SharedUnit.pas), '), [Text.Encoding]::ASCII)
$null = IndexA; $null = IndexB
$goneDoc = DocStart $Shared '^\s*procedure Gone;'
$agA = Agreement $DbA $Shared
Check 'P4a positive control: ProjA''s checker offers Gone''s stale block (OldGone) as fixable doc-engine-refresh, and lint --fix plans it' `
  ((CalledFrom $Shared '^\s*procedure Gone;').Contains('OldGone') -and ($goneDoc -gt 0) -and ($agA.Offered.Count -eq 1) -and
   ($agA.Offered[0] -match ":$($goneDoc):\d+\s") -and ($agA.Planned -eq 1)) "gone doc line=$goneDoc offered=$($agA.Offered.Count) planned=$($agA.Planned)`n$($agA.Report)`n$($agA.Fix)"
$dryA = Run @('document', '--project', $ProjA, '--db', $DbA, '--document-third-party')
Check 'P4b positive control: document ProjA (dry run) rewrites that same block' `
  ($dryA.Out -match "delete lines $($goneDoc)\.\.") $dryA.Out

# ---- R: real-DB guard ----
$realAfter = @($realLibs | ForEach-Object { $_.Refresh(); "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" })
Check 'R1 the real platform libraries are untouched (size + mtime)' (($realBefore -join ';') -eq ($realAfter -join ';'))

Write-Host ''
Write-Host "run_doc_reap_cross_project: $script:nPass pass / $script:nFail fail"
if ($script:nFail -gt 0) { exit 1 } else { exit 0 }
}
finally {
  $env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg
  if ((-not $KeepWork) -and (Test-Path $WorkDir)) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: work dir kept ($($_.Exception.Message))" } }
}