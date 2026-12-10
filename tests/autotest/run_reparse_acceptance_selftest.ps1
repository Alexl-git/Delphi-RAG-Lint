#Requires -Version 7.3
<#
  run_reparse_acceptance_selftest.ps1 -- v163 TESTINFRA4 (T8): guard for reparse_acceptance.ps1, the re-parse
  acceptance table. Builds two tiny scratch DBs with the engine (OLD = one unit, NEW = the same plus one
  unit) and drives the tool through every verdict it must be able to reach:
    A  unexplained table delta -> exit 1 (the positive control: the tool CAN fail)
    B  the same delta with an Explain row (right direction) -> exit 0; wrong direction -> exit 1
    C  OldDb == NewDb -> exit 2; a DB inside a _D-RAG folder -> exit 2
    D  logs: equal summaries -> 0; parse-errors grown -> 1; committed != attempted -> 1; a project in one log only -> 1;
       logs with no summary line at all -> 1 (never a vacuous green)
    E  controls: a true one -> 0; a false one -> 1; a query that fails -> 1; an empty controls file -> 1
    F  real-DB fingerprint: -Snapshot then -Compare unchanged -> 0; after a write -> 1
    G  1.67 project copies (COND-SEL), fixture tests\fixtures\cond_index: ProjA indexed against a private library
       over lib\ with conditionalCopies off (OLD) and auto (NEW = the same files + 1 copy): a copy-only growth
       -> 0 with a '1 project copies' line and the copy rows counted apart; CONTROLS: a symbol dropped from a
       common file -> 1; a new file that is not a copy -> 1
    H  1.67 COPYBIND-167, fixture tests\fixtures\v167\copybind (ProjG off vs auto): init_deps rows naming a copy unit
       by text and the '?' row a copy replaced are copy rows -> 0; CONTROL: a '?' row gone with no row into a copy -> 1
    I  1.68 REPARSE-FINDINGS: -Explain base,pair (the later file overrides per table, and says so) -> 0; -WriteExplain
       drafts a delta on new / source-changed files only as an active SRC-EDIT row that explains it on the next run;
       CONTROL: copy gains on sha-unchanged files stay a commented TODO; a Win32 OLD vs Win64 NEW pair -> exit 2
  Run: pwsh -File tests\autotest\run_reparse_acceptance_selftest.ps1 [-Exe <drag-lint.exe>] [-WorkDir <dir>]
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$WorkDir = "$env:TEMP\drag-lint-reparse-acc-$PID")
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
$ErrorActionPreference = 'Stop'; $script:Failed = $false
$savedReg = $env:DRAGLINT_TEST_BDS_REGISTRY
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
try {
  if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\DefaultEngineExe.ps1" }
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
  $Exe = (Resolve-Path -LiteralPath $Exe).Path
  $Tool = Join-Path $PSScriptRoot 'reparse_acceptance.ps1'
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
  [void](New-Item -ItemType Directory -Path $WorkDir)
  $fa = Join-Path $WorkDir 'fxa'; $fb = Join-Path $WorkDir 'fxb'
  [void](New-Item -ItemType Directory -Path $fa, $fb)
  $unitA = "unit A;`r`ninterface`r`nprocedure PA;`r`nimplementation`r`nprocedure PA; begin end;`r`nend.`r`n"
  $unitB = "unit B;`r`ninterface`r`nprocedure PB;`r`nimplementation`r`nprocedure PB; begin end;`r`nend.`r`n"
  [IO.File]::WriteAllText((Join-Path $fa 'A.pas'), $unitA, [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $fb 'A.pas'), $unitA, [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $fb 'B.pas'), $unitB, [Text.Encoding]::ASCII)
  $old = Join-Path $WorkDir 'old.sqlite'; $new = Join-Path $WorkDir 'new.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fa --db $old 2>&1 | Out-Null; & $Exe index $fb --db $new 2>&1 | Out-Null }
  Check 'setup: both scratch DBs exist' ((Test-Path -LiteralPath $old) -and (Test-Path -LiteralPath $new))

  function Run-Tool([string[]]$a) {
    $o = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File $Tool -Exe $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
    return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $o }
  }
  function Write-Scratch([string]$name, [string]$text) { $p = Join-Path $WorkDir $name; [IO.File]::WriteAllText($p, $text, [Text.Encoding]::ASCII); return $p }

  # A
  $r = Run-Tool @('-OldDb', $old, '-NewDb', $new)
  Check 'A: an unexplained table delta fails (exit 1)' ($r.Code -eq 1 -and $r.Out -match 'UNEXPLAINED') "exit=$($r.Code)"
  $oldCopy = Join-Path $WorkDir 'oldcopy.sqlite'; Copy-Item -LiteralPath $old -Destination $oldCopy
  $r0 = Run-Tool @('-OldDb', $old, '-NewDb', $oldCopy)
  Check 'A: CONTROL: old vs an identical copy passes (exit 0)' ($r0.Code -eq 0) "exit=$($r0.Code)"
  # B
  $changed = @([regex]::Matches($r.Out, '(?m)^\s{2}(\S+)\s+\d+\s+\d+\s+(-?\d+)\s+changed UNEXPLAINED') | ForEach-Object { [pscustomobject]@{ T = $_.Groups[1].Value; D = [int]$_.Groups[2].Value } })
  Check 'B: at least one table changed between the two DBs' ($changed.Count -gt 0) "tables=$($changed.Count)"
  $up = (($changed | ForEach-Object { '{0}|X-TEST|{1}' -f $_.T, $(if ($_.D -gt 0) { 'up' } else { 'down' }) }) -join "`r`n") + "`r`n"
  $bad = (($changed | ForEach-Object { '{0}|X-TEST|{1}' -f $_.T, $(if ($_.D -gt 0) { 'down' } else { 'up' }) }) -join "`r`n") + "`r`n"
  $rb = Run-Tool @('-OldDb', $old, '-NewDb', $new, '-Explain', (Write-Scratch 'explain-ok.txt' $up))
  Check 'B: every changed table explained in the right direction -> exit 0' ($rb.Code -eq 0 -and $rb.Out -match 'explained by X-TEST') "exit=$($rb.Code)"
  $rb = Run-Tool @('-OldDb', $old, '-NewDb', $new, '-Explain', (Write-Scratch 'explain-bad.txt' $bad))
  Check 'B: CONTROL: an Explain row with the wrong direction does not explain (exit 1)' ($rb.Code -eq 1) "exit=$($rb.Code)"
  # C
  $rc = Run-Tool @('-OldDb', $old, '-NewDb', $old)
  Check 'C: OldDb == NewDb -> exit 2' ($rc.Code -eq 2) "exit=$($rc.Code)"
  $realish = Join-Path $WorkDir '_D-RAG'; [void](New-Item -ItemType Directory -Path $realish)
  Copy-Item -LiteralPath $new -Destination (Join-Path $realish 'R.sqlite')
  $rc = Run-Tool @('-OldDb', $old, '-NewDb', (Join-Path $realish 'R.sqlite'))
  Check 'C: a DB inside a _D-RAG folder is refused -> exit 2' ($rc.Code -eq 2 -and $rc.Out -match '_D-RAG') "exit=$($rc.Code)"
  # D
  function Get-SumLine([string]$n, [int]$files, [int]$walked, [int]$att, [int]$com, [int]$perr) { "=== $n [X] -> C:\x.sqlite : files=$files symbols=5 refs=3 walked=$walked attempted=$att up-to-date=0 committed=$com [1.0s, 4 attempted/min] parse-errors=$perr ===`r`n" }
  $exp = Write-Scratch 'explain-all.txt' $up
  $lg1 = Write-Scratch 'old.log' ((Get-SumLine 'P1' 10 10 10 10 2) + (Get-SumLine 'P2' 5 5 5 5 0))
  $lgOk = Write-Scratch 'new-ok.log' ((Get-SumLine 'P1' 10 10 10 10 2) + (Get-SumLine 'P2' 5 5 5 5 0))
  $lgPe = Write-Scratch 'new-perr.log' ((Get-SumLine 'P1' 10 10 10 10 3) + (Get-SumLine 'P2' 5 5 5 5 0))
  $lgRb = Write-Scratch 'new-rb.log' ((Get-SumLine 'P1' 10 10 10 9 2) + (Get-SumLine 'P2' 5 5 5 5 0))
  $lgMs = Write-Scratch 'new-missing.log' (Get-SumLine 'P1' 10 10 10 10 2)
  $lgNo = Write-Scratch 'new-empty.log' "nothing to see here`r`n"
  $b = @('-OldDb', $old, '-NewDb', $new, '-Explain', $exp, '-OldLog', $lg1)
  Check 'D: equal summaries pass' ((Run-Tool ($b + @('-NewLog', $lgOk))).Code -eq 0) ''
  Check 'D: parse-errors grown fails' ((Run-Tool ($b + @('-NewLog', $lgPe))).Code -eq 1) ''
  Check 'D: committed != attempted fails' ((Run-Tool ($b + @('-NewLog', $lgRb))).Code -eq 1) ''
  Check 'D: a project in one log only fails' ((Run-Tool ($b + @('-NewLog', $lgMs))).Code -eq 1) ''
  Check 'D: logs with no summary line fail (not vacuous)' ((Run-Tool @('-OldDb', $old, '-NewDb', $oldCopy, '-OldLog', $lgNo, '-NewLog', $lgNo)).Code -eq 1) ''
  # E
  $good = Write-Scratch 'ctl-good.txt' "# comment`r`nX-A|new|select count(*) from symbols|ge|1`r`nX-B|old|select count(*) from symbols|lt|100000`r`n"
  $false1 = Write-Scratch 'ctl-false.txt' "X-C|new|select count(*) from symbols|eq|123456`r`n"
  $broken = Write-Scratch 'ctl-broken.txt' "X-D|new|select count(*) from no_such_table|ge|0`r`n"
  $empty = Write-Scratch 'ctl-empty.txt' "# nothing`r`n"
  $e = @('-OldDb', $old, '-NewDb', $new, '-Explain', $exp)
  Check 'E: true controls pass' ((Run-Tool ($e + @('-Controls', $good))).Code -eq 0) ''
  Check 'E: a false control fails' ((Run-Tool ($e + @('-Controls', $false1))).Code -eq 1) ''
  Check 'E: a control whose query fails is a FAIL, not a skip' ((Run-Tool ($e + @('-Controls', $broken))).Code -eq 1) ''
  Check 'E: an empty controls file fails' ((Run-Tool ($e + @('-Controls', $empty))).Code -eq 1) ''
  # G -- lib\ is a registry library path (the closure stops there), as in run_cond_select.ps1
  $cx = Join-Path $WorkDir 'cx'; [void](New-Item -ItemType Directory -Path $cx)
  Copy-Item (Join-Path $PSScriptRoot '..\fixtures\cond_index\*') $cx -Recurse
  $lp = @{ 'Search Path' = (Join-Path $cx 'lib'); 'Browsing Path' = '' }
  $env:DRAGLINT_TEST_BDS_REGISTRY = Write-Scratch 'bds-registry.json' (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $lp; Win64 = $lp }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6)
  $libDb = Join-Path $WorkDir 'cx-lib.sqlite'
  function Invoke-Cx([string[]]$a) { Push-Location $cx; try { & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | Out-Null } } finally { Pop-Location } }
  function Index-Cx([string]$Copies, [string]$Db) {
    [IO.File]::WriteAllText((Join-Path $cx '.drag-lint.json'), ('{ "settings": { "conditionalCopies": "' + $Copies + '" } }'), [Text.Encoding]::ASCII)
    Invoke-Cx @('index', '--project', (Join-Path $cx 'ProjA.dproj'), '--db', $Db, '--library-db', $libDb)
  }
  function Get-Count([string]$Db, [string]$Q) {
    $j = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $Db --json --query $Q 2>$null }) -join "`n"
    try { return [long](($j | ConvertFrom-Json | ForEach-Object { $_ }).rows[0][0]) } catch { return -1 }
  }
  Invoke-Cx @('index', (Join-Path $cx 'lib'), '--db', $libDb)
  $cOld = Join-Path $WorkDir 'cx-old.sqlite'; $cNew = Join-Path $WorkDir 'cx-new.sqlite'
  Index-Cx 'off' $cOld; Index-Cx 'auto' $cNew
  $nOld = Get-Count $cOld 'SELECT count(*) FROM project_copies'; $nNew = Get-Count $cNew 'SELECT count(*) FROM project_copies'
  Check 'G: setup: OLD holds 0 project copies, NEW exactly 1 (the instrument)' ($nOld -eq 0 -and $nNew -eq 1) "old=$nOld new=$nNew"
  $rg = Run-Tool @('-OldDb', $cOld, '-NewDb', $cNew)
  Check 'G: a run whose only growth is a project copy passes, with a 1 project copies line' ($rg.Code -eq 0 -and $rg.Out -match '(?m)^\s+1 project copies in the new DB') "exit=$($rg.Code)"
  Check 'G: the copy rows are counted apart (files / symbols same, [copy rows 0 -> n])' (($rg.Out -match '(?m)^\s{2}files\s+(\d+)\s+\1\s+0\s+same\s+\[copy rows 0 -> 1\]') -and ($rg.Out -match '(?m)^\s{2}symbols\s+(\d+)\s+\1\s+0\s+same\s+\[copy rows 0 -> [1-9]\d*\]')) ''
  $dpr = Join-Path $cx 'ProjA.dpr'; $dprText = [IO.File]::ReadAllText($dpr)
  $dropText = [regex]::Replace($dprText, '(?m)^var\r?\n\s+T: TLibThing;\r?\n', '')
  Check 'G: setup: the drop fixture really changes ProjA.dpr' ($dropText -ne $dprText) ''
  [IO.File]::WriteAllText($dpr, $dropText, [Text.Encoding]::ASCII)
  $cDrop = Join-Path $WorkDir 'cx-drop.sqlite'; Index-Cx 'auto' $cDrop
  $rd = Run-Tool @('-OldDb', $cOld, '-NewDb', $cDrop)
  Check 'G: CONTROL: a symbol dropped from a common file still fails (symbols UNEXPLAINED)' ($rd.Code -eq 1 -and $rd.Out -match '(?m)^\s{2}symbols\s+\d+\s+\d+\s+-\d+\s+changed UNEXPLAINED') "exit=$($rd.Code)"
  [IO.File]::WriteAllText($dpr, $dprText.Replace("  LibPlain;", "  LibPlain,`r`n  Extra in 'Extra.pas';"), [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $cx 'Extra.pas'), "unit Extra;`r`ninterface`r`nprocedure PE;`r`nimplementation`r`nprocedure PE; begin end;`r`nend.`r`n", [Text.Encoding]::ASCII)
  $cExtra = Join-Path $WorkDir 'cx-extra.sqlite'; Index-Cx 'auto' $cExtra
  $rx = Run-Tool @('-OldDb', $cOld, '-NewDb', $cExtra)
  Check 'G: CONTROL: a new file that is not a copy still fails (files UNEXPLAINED, named not a copy)' ($rx.Code -eq 1 -and $rx.Out -match '(?m)^\s{2}files\s+\d+\s+\d+\s+1\s+changed UNEXPLAINED' -and $rx.Out -match '1 not a copy') "exit=$($rx.Code)"
  # H -- COPYBIND-167 C2: init_deps names a reached unit by TEXT (target_unit): a row naming a COPY unit, and the
  #      old '?' row a copy REPLACED (the unit's names now bind into copies), are copy rows. Fixture v167\copybind
  #      (GInit: '?' kept + two rows into copies; GInit2: its only '?' replaced by one row into a copy).
  $hx = Join-Path $WorkDir 'hx'; [void](New-Item -ItemType Directory -Path $hx)
  Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v167\copybind\*') $hx -Recurse
  $hp = @{ 'Search Path' = (Join-Path $hx 'lib'); 'Browsing Path' = '' }
  $env:DRAGLINT_TEST_BDS_REGISTRY = Write-Scratch 'bds-registry-h.json' (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $hp; Win64 = $hp }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6)
  $hLib = Join-Path $WorkDir 'hx-lib.sqlite'
  function Invoke-Hx([string[]]$a) { Push-Location $hx; try { & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | Out-Null } } finally { Pop-Location } }
  function Index-Hx([string]$Copies, [string]$Db) {
    [IO.File]::WriteAllText((Join-Path $hx '.drag-lint.json'), ('{ "settings": { "conditionalCopies": "' + $Copies + '" } }'), [Text.Encoding]::ASCII)
    Invoke-Hx @('index', '--project', (Join-Path $hx 'ProjG.dproj'), '--db', $Db, '--library-db', $hLib)
  }
  Invoke-Hx @('index', (Join-Path $hx 'lib'), '--db', $hLib)
  $hOld = Join-Path $WorkDir 'hx-old.sqlite'; $hNew = Join-Path $WorkDir 'hx-new.sqlite'
  Index-Hx 'off' $hOld; Index-Hx 'auto' $hNew
  $hq = @((Get-Count $hOld "SELECT count(*) FROM init_deps WHERE target_unit = '?'"), (Get-Count $hOld 'SELECT count(*) FROM project_copies'),
          (Get-Count $hNew 'SELECT count(*) FROM project_copies'), (Get-Count $hNew "SELECT count(*) FROM init_deps WHERE target_unit IN ('System.Classes', 'System.Generics.Collections')"),
          (Get-Count $hNew "SELECT count(*) FROM init_deps WHERE target_unit = '?'"))
  Check "H: setup: OLD 2 '?' rows and no copy; NEW 2 copies, 3 rows naming a copy unit, 1 '?' row (the instrument)" ((($hq -join ',') -eq '2,0,2,3,1')) "old ?,copies / new copies,copy-unit rows,? = $($hq -join ',')"
  # The fixture's OTHER copy gains (members / types bound through the copies: run_v167_COPYBIND) have no link to attribute;
  # an up-only Explain row each keeps this section about init_deps.
  $hExp = Write-Scratch 'hx-explain.txt' "member_accesses|H copy gains|up`r`nref_types|H copy gains|up`r`n"
  $rh = Run-Tool @('-OldDb', $hOld, '-NewDb', $hNew, '-Explain', $hExp)
  Check "H: rows naming a copy unit and the '?' row a copy replaced are copy rows (init_deps same, [copy rows 1 -> 3]); exit 0" ($rh.Code -eq 0 -and $rh.Out -match '(?m)^\s{2}init_deps\s+1\s+1\s+0\s+same\s+\[copy rows 1 -> 3\]') "exit=$($rh.Code)"
  $g2 = Join-Path $hx 'GInit2.pas'; $g2Text = [IO.File]::ReadAllText($g2); $g2Drop = $g2Text.Replace("  GClassesOnly;`r`n", '')
  Check 'H: setup: the control really edits GInit2.pas' ($g2Drop -ne $g2Text) ''
  [IO.File]::WriteAllText($g2, $g2Drop, [Text.Encoding]::ASCII)
  $hGone = Join-Path $WorkDir 'hx-gone.sqlite'; Index-Hx 'auto' $hGone
  $rq = Run-Tool @('-OldDb', $hOld, '-NewDb', $hGone, '-Explain', $hExp)
  Check "H: CONTROL: a '?' row that vanished with NO row into a copy still fails (init_deps down, UNEXPLAINED)" ($rq.Code -eq 1 -and $rq.Out -match '(?m)^\s{2}init_deps\s+\d+\s+\d+\s+-\d+\s+changed UNEXPLAINED') "exit=$($rq.Code)"
  # I -- 1.68 REPARSE-FINDINGS (the ACCEPT-167 NO-GO on attributable deltas): layered per-pair Explain files,
  #      the -WriteExplain draft (a delta that sits only on source-changed / new files is written as an active
  #      SRC-EDIT row; any delta on a sha-unchanged file stays a commented TODO), a platform mismatch refused.
  $base = (($changed | ForEach-Object { '{0}|X-BASE|any' -f $_.T }) -join "`r`n") + "`r`n"
  $pairT = $changed[0].T
  $ri = Run-Tool @('-OldDb', $old, '-NewDb', $new, '-Explain', ((Write-Scratch 'x-base.txt' $base) + ',' + (Write-Scratch 'x-pair.txt' "$pairT|X-PAIR|any`r`n")))
  Check 'I: layered Explain files (base,pair in one argument) -> exit 0' ($ri.Code -eq 0) "exit=$($ri.Code)"
  Check 'I: the later (pair) file overrides the base row for its table, and says so' (($ri.Out -match ('(?m)^\s{2}' + [regex]::Escape($pairT) + '\s.*explained by X-PAIR')) -and ($ri.Out -match ("override.*'" + [regex]::Escape($pairT) + "'"))) ''
  $draft = Join-Path $WorkDir 'draft-ab.txt'
  $rw = Run-Tool @('-OldDb', $old, '-NewDb', $new, '-WriteExplain', $draft)
  $dt = if (Test-Path -LiteralPath $draft) { [IO.File]::ReadAllText($draft) } else { '' }
  Check 'I: -WriteExplain writes the per-pair draft (run still exit 1: the draft is not yet accepted)' ($rw.Code -eq 1 -and $dt.Length -gt 0) "exit=$($rw.Code)"
  Check 'I: a delta only on a NEW file (B.pas) is drafted as an active SRC-EDIT row (symbols)' ($dt -match '(?m)^symbols\|SRC-EDIT auto: [^|]*\|up\r?$') ''
  $rr = Run-Tool @('-OldDb', $old, '-NewDb', $new, '-Explain', $draft)
  Check 'I: the drafted rows explain symbols on the next run' ($rr.Out -match '(?m)^\s{2}symbols\s.*explained by SRC-EDIT auto') "exit=$($rr.Code)"
  $draftH = Join-Path $WorkDir 'draft-h.txt'
  [void](Run-Tool @('-OldDb', $hOld, '-NewDb', $hNew, '-WriteExplain', $draftH))
  $dh = if (Test-Path -LiteralPath $draftH) { [IO.File]::ReadAllText($draftH) } else { '' }
  Check 'I: CONTROL: copy gains on sha-UNCHANGED common files stay a commented TODO, never an active row (ref_types)' (($dh -match '(?m)^# ref_types\|TODO') -and ($dh -notmatch '(?m)^ref_types\|')) ''
  $p32 = Join-Path $WorkDir 'p32.sqlite'
  $p64 = Join-Path $WorkDir 'p64.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fa --db $p32 --platform Win32 2>&1 | Out-Null; & $Exe index $fb --db $p64 --platform Win64 2>&1 | Out-Null }
  $rp = Run-Tool @('-OldDb', $p32, '-NewDb', $p64)
  Check 'I: a Win32 OLD vs a Win64 NEW index is not comparable -> exit 2 naming the platform' ($rp.Code -eq 2 -and $rp.Out -match 'plat') "exit=$($rp.Code)"
  # F
  $snap = Join-Path $WorkDir 'real.snap'
  $rf = Run-Tool @('-Snapshot', $snap, '-RealDb', $old)
  Check 'F: -Snapshot writes the fingerprint' ($rf.Code -eq 0 -and (Test-Path -LiteralPath $snap)) "exit=$($rf.Code)"
  Check 'F: -Compare on an untouched DB passes' ((Run-Tool @('-Compare', $snap)).Code -eq 0) ''
  [IO.File]::AppendAllText($old, 'x')
  Check 'F: -Compare after a write fails' ((Run-Tool @('-Compare', $snap)).Code -eq 1) ''
}
finally { $env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg; Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
if ($script:Failed) { Write-Host 'run_reparse_acceptance_selftest: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_reparse_acceptance_selftest: PASS' -ForegroundColor Green
exit 0
