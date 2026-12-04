<#
  run_lint_circular_uses_per_file.ps1 -- E18 Task 15b: `lint <file>` (the Structure tree's call)
  reports circular-uses for EVERY unit of a cycle, at the uses entry a person would edit.

  Until 15b the rule fired once per strongly-connected component, anchored at the SCC's
  alphabetically-first unit `:1:1` -- so `lint DemoUIConnect.pas` printed `[]` and the IDE had no
  node to hang "Fix this cycle" on. Asserts, on a COPY of circular-demo (no platform library:
  every run passes --library-db none):
    (a) `lint DemoUIConnect.pas --rule circular-uses --format json`: exactly 1 finding,
        rule circular-uses, severity warning, start_line 43 (DemoGagePort in the implementation
        uses), start_col 1, the SAME message lint-all prints for that cycle up to its fix pointer
        (T16: ` fix: drag-lint cycles --fix --project <X.dproj> --unit <stem>`, this unit's stem and
        the --project given, in JSON and text), and a fix_hint
        `cycles --fix --project "<X.dproj>" --db "<db>" --unit demouiconnect` (placeholder
        project without --project; the given one with it).
    (b) the SCC's anchor unit (DemoGagePort.pas) gets ONE finding too, at its own uses line 56 --
        not the 1:1 anchor AND the uses line.
    (c) DemoBlueprint.Interfaces.pas (in no cycle) -> 0 findings.
    (d) lint-all: one finding per SCC, at the first unit's intra-cycle uses entry (H2 2026-10-25; it was
        `:1:1`) -- the SAME line `lint <that unit>` reports -- no fix_hint; its message ends with the
        fix pointer (anchor stem; --project names the project), text output too.
    (h) ONE dl:ok at the anchor reviews the cycle in lint-all and in `lint` of EVERY unit of it;
        the other cycles keep reporting (positive control).
    (e) `rules --json` keeps circular-uses fixable:false (the fix is a verb, not lint --fix).
    (f) POSITIVE CONTROL: a copy with the cycle cut by hand (DemoGagePort removed from
        DemoUIConnect's implementation uses), re-indexed -> 0 findings for DemoUIConnect.pas.
        (The brief's "apply R2 by the follower" needs the platform library, which this runner
        never opens or copies; the hand cut is the same graph change.)
    (g) fix round 1, tests\fixtures\cyclefix\incuses: a cycle closed inside {$IFDEF} -> exactly one
        finding + fix_hint on each unit; a cycle closed through {$I} is printed as a NOTE (the index
        records no uses row from an include).
  Run from any CWD, pwsh 7. -KeepScratch keeps the scratch dir on failure.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [switch]$KeepScratch,
  [string]$WorkDir = "$env:TEMP\drag-lint-circular-per-file-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
function Remove-Scratch {
  if ($script:Failed -and $KeepScratch) { Write-Host "scratch kept: $WorkDir" -ForegroundColor Yellow; return }
  Set-Location -LiteralPath $env:TEMP
  if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
}
trap { $script:Failed = $true; Remove-Scratch; break }

$ErrorActionPreference = 'Stop'
$script:Failed = $false
$script:Passed = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $n) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe  = (Resolve-Path $Exe).Path
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

function Copy-Tree([string]$From, [string]$To) {
  New-Item -ItemType Directory -Force $To | Out-Null
  Get-ChildItem $From -File | Where-Object { $_.Extension -in '.pas', '.dpr', '.dproj' } |
    ForEach-Object { Copy-Item $_.FullName (Join-Path $To $_.Name) -Force }
}
function Index-Copy([string]$Dir, [string]$Tag) {
  $db = Join-Path $WorkDir "$Tag.sqlite"
  $idx = & { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $Dir 'CircularDemo.dproj') --db $db --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check "${Tag}: SANITY the 10 units indexed with 0 errors" `
    (([regex]::Matches($idx, 'Demo[\w.]+\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors')).Count -eq 10) $idx
  return $db
}
# `lint <file> --rule circular-uses --format json`; the JSON is a bare array (field start_line).
function Lint-One([string]$File, [string]$Db, [string[]]$Extra = @()) {
  $a = @('lint', $File, '--db', $Db, '--rule', 'circular-uses', '--format', 'json', '--library-db', 'none') + $Extra
  $out = (& { $ErrorActionPreference = 'Continue'; & $Exe @a 2>$null } | Out-String)
  $rows = @()
  try { $rows = @(($out | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $rows = $null }
  return @{ Out = $out; Rows = $rows }
}

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory -Force $WorkDir | Out-Null
Push-Location $WorkDir
try {
  $demo  = Join-Path $WorkDir 'demo'
  Copy-Tree (Join-Path $Repo 'circular-demo') $demo
  $db    = Index-Copy $demo 'demo'
  $dproj = Join-Path $demo 'CircularDemo.dproj'

  Write-Host '== (d) lint-all: one finding per SCC at the first unit, on ITS intra-cycle uses entry (read first, the oracle for (a))' -ForegroundColor Cyan
  $allOut = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --rule circular-uses --json --library-db none 2>$null } | Out-String)
  $all = @()
  try { $all = @(($allOut | ConvertFrom-Json | ForEach-Object { $_ }) | Where-Object { $_.rule -eq 'circular-uses' }) } catch { $all = @() }
  Check 'd: lint-all prints 3 circular-uses findings' ($all.Count -eq 3) $allOut
  # H2 (2026-10-25): lint-all used to anchor at the unit header :1:1 while `lint <anchor unit>` anchored
  # on the uses entry, so no single dl:ok could review the cycle in both scopes. Same line now.
  Check 'd: DemoGagePort cycle at start_line 56 (the line lint DemoGagePort.pas reports), start_col 1' `
    (@($all | Where-Object { $_.file_path -like '*DemoGagePort.pas' -and $_.start_line -eq 56 -and $_.start_col -eq 1 }).Count -eq 1) $allOut
  foreach ($af in $all) {
    $one = Lint-One $af.file_path $db
    Check "d: PARITY lint $([IO.Path]::GetFileName($af.file_path)) reports the anchor at the lint-all line $($af.start_line)" `
      ($one.Rows -and $one.Rows.Count -eq 1 -and $one.Rows[0].start_line -eq $af.start_line) "lint: $($one.Out) lint-all line: $($af.start_line)"
  }
  Check 'd: no anchor left on the unit header :1:1' (@($all | Where-Object { $_.start_line -eq 1 }).Count -eq 0) $allOut
  Check 'd: anchored at DemoAudit / DemoBlueprint / DemoGagePort' `
    ((@($all | ForEach-Object { [IO.Path]::GetFileName($_.file_path) } | Sort-Object) -join ',') -eq 'DemoAudit.pas,DemoBlueprint.pas,DemoGagePort.pas') $allOut
  Check 'd: no fix_hint on a lint-all finding' (@($all | Where-Object { $_.PSObject.Properties.Name -contains 'fix_hint' }).Count -eq 0) $allOut
  $gageMsg = @($all | Where-Object { $_.file_path -like '*DemoGagePort.pas' } | ForEach-Object { $_.message }) | Select-Object -First 1
  # E18 T16: the message carries the command pointer (the IDE Messages pane shows the message, not fix_hint)
  $sfx = ' fix: drag-lint cycles --fix --project {0} --unit {1}'
  Check 'd: lint-all message ends with the fix pointer (placeholder project, anchor stem)' `
    ("$gageMsg".EndsWith(($sfx -f '<X.dproj>', 'demogageport'))) "got: $gageMsg"
  $allTxt = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --rule circular-uses --library-db none 2>$null } | Out-String)
  Check 'd: lint-all TEXT output carries the fix pointer' `
    ($allTxt -match [regex]::Escape(($sfx -f '<X.dproj>', 'demogageport'))) $allTxt
  $allTxtP = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --project $dproj --rule circular-uses --library-db none 2>$null } | Out-String)
  Check 'd: lint-all --project: the fix pointer names that project' `
    ($allTxtP -match [regex]::Escape(($sfx -f $dproj, 'demogageport'))) $allTxtP
  $gageBase = "$gageMsg" -replace ' fix: drag-lint cycles --fix .*$', ''

  Write-Host '== (a) lint DemoUIConnect.pas: the finding, on the uses line' -ForegroundColor Cyan
  $r = Lint-One (Join-Path $demo 'DemoUIConnect.pas') $db
  $f = if ($r.Rows -and $r.Rows.Count -ge 1) { $r.Rows[0] } else { $null }
  Check 'a: exactly 1 finding' ($r.Rows -and $r.Rows.Count -eq 1) $r.Out
  Check 'a: rule = circular-uses, severity warning' ($f -and $f.rule -eq 'circular-uses' -and $f.severity -eq 'warning') $r.Out
  Check 'a: file_path = DemoUIConnect.pas' ($f -and $f.file_path -like '*DemoUIConnect.pas') $r.Out
  Check 'a: start_line 43 (DemoGagePort in the implementation uses), start_col 1' ($f -and $f.start_line -eq 43 -and $f.start_col -eq 1) $r.Out
  Check 'a: the same message lint-all prints for the cycle, up to the fix pointer' `
    ($f -and $gageBase -and $f.message -eq ($gageBase + ($sfx -f '<X.dproj>', 'demouiconnect'))) "per-file: $($f.message) | lint-all: $gageMsg"
  Check 'a: fix_hint names the unit' ($f -and "$($f.fix_hint)" -like '*--unit demouiconnect*') $r.Out
  Check 'a: fix_hint without --project carries the placeholder and the db' `
    ($f -and "$($f.fix_hint)" -eq ('cycles --fix --project "<X.dproj>" --db "{0}" --unit demouiconnect' -f $db)) "got: $($f.fix_hint)"
  $r = Lint-One (Join-Path $demo 'DemoUIConnect.pas') $db @('--project', $dproj)
  $f = if ($r.Rows -and $r.Rows.Count -ge 1) { $r.Rows[0] } else { $null }
  Check 'a: with --project the fix_hint names it' `
    ($f -and "$($f.fix_hint)" -eq ('cycles --fix --project "{0}" --db "{1}" --unit demouiconnect' -f $dproj, $db)) "got: $($f.fix_hint) out: $($r.Out)"
  Check 'a: with --project the message fix pointer names it and the unit' `
    ($f -and "$($f.message)".EndsWith(($sfx -f $dproj, 'demouiconnect'))) "got: $($f.message)"
  $r = & { $ErrorActionPreference = 'Continue'; & $Exe lint (Join-Path $demo 'DemoUIConnect.pas') --db $db --rule circular-uses --library-db none 2>$null } | Out-String
  Check 'a: text output has the one-line finding at :43:1' ($r -match 'DemoUIConnect\.pas:43:1  \[warning\] circular-uses: Circular unit dependency among 2 units') $r
  Check 'a: lint <file> TEXT output carries the fix pointer for this unit' `
    ($r -match ('(?m)DemoUIConnect\.pas:43:1 .*' + [regex]::Escape(($sfx -f '<X.dproj>', 'demouiconnect')) + '\r?$')) $r

  Write-Host '== (b) the anchor unit: one finding, on its own uses line' -ForegroundColor Cyan
  $r = Lint-One (Join-Path $demo 'DemoGagePort.pas') $db
  Check 'b: DemoGagePort.pas: exactly 1 finding' ($r.Rows -and $r.Rows.Count -eq 1) $r.Out
  Check 'b: ... at start_line 56 (DemoUIConnect in its implementation uses)' ($r.Rows -and $r.Rows[0].start_line -eq 56) $r.Out
  Check 'b: ... fix_hint --unit demogageport' ($r.Rows -and "$($r.Rows[0].fix_hint)" -like '*--unit demogageport') $r.Out

  Write-Host '== (c) a unit in no cycle' -ForegroundColor Cyan
  $r = Lint-One (Join-Path $demo 'DemoBlueprint.Interfaces.pas') $db
  Check 'c: DemoBlueprint.Interfaces.pas -> 0 findings' ($null -ne $r.Rows -and $r.Rows.Count -eq 0) $r.Out

  Write-Host '== (e) rules --json: circular-uses stays fixable:false' -ForegroundColor Cyan
  $rules = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null } | Out-String) | ConvertFrom-Json | ForEach-Object { $_ }
  $cu = @(@($rules) + @($rules.rules) | Where-Object { $_ -and $_.id -eq 'circular-uses' }) | Select-Object -First 1
  Check 'e: circular-uses listed, fixable = false' ($cu -and $cu.fixable -eq $false) "got: $($cu | ConvertTo-Json -Compress)"

  Write-Host '== (h) ONE dl:ok at the anchor reviews the cycle in BOTH scopes, for every unit of it' -ForegroundColor Cyan
  $rev = Join-Path $WorkDir 'rev'
  Copy-Tree (Join-Path $Repo 'circular-demo') $rev
  $rdb = Index-Copy $rev 'rev'
  $gp  = Join-Path $rev 'DemoGagePort.pas'
  $al  = & { $ErrorActionPreference = 'Continue'; & $Exe allow $gp --fix-line 56 --fix-rule circular-uses --apply --db $rdb --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'h: SANITY allow wrote the marker on DemoGagePort.pas:56' (([IO.File]::ReadAllLines($gp))[55] -match 'dl:ok circular-uses@[0-9a-f]{4}') $al
  $ra = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $rdb --json --library-db none 2>$null } | Out-String)
  $rows = @(); try { $rows = @(($ra | ConvertFrom-Json | ForEach-Object { $_ }) | Where-Object { $_.rule -eq 'circular-uses' -or ($_.rule -like 'review-marker-*' -and $_.file_path -like '*DemoGagePort.pas') }) } catch { $rows = @() }
  Check 'h: lint-all: the reviewed 2-unit cycle is gone' (@($rows | Where-Object { $_.rule -eq 'circular-uses' -and $_.file_path -like '*DemoGagePort.pas' }).Count -eq 0) $ra
  Check 'h: lint-all: POSITIVE CONTROL the two unreviewed cycles still report' (@($rows | Where-Object { $_.rule -eq 'circular-uses' }).Count -eq 2) $ra
  Check 'h: lint-all: the marker is neither unused nor stale' (@($rows | Where-Object { $_.rule -like 'review-marker-*' }).Count -eq 0) $ra
  $r = Lint-One $gp $rdb
  Check 'h: lint DemoGagePort.pas (the anchor) -> 0 findings' ($null -ne $r.Rows -and $r.Rows.Count -eq 0) $r.Out
  $r = Lint-One (Join-Path $rev 'DemoUIConnect.pas') $rdb
  Check 'h: lint DemoUIConnect.pas (same cycle, not the anchor) -> 0 findings' ($null -ne $r.Rows -and $r.Rows.Count -eq 0) $r.Out
  $r = Lint-One (Join-Path $rev 'DemoAudit.pas') $rdb
  Check 'h: POSITIVE CONTROL lint DemoAudit.pas (another cycle) still -> 1 finding' ($r.Rows -and $r.Rows.Count -eq 1) $r.Out

  Write-Host '== (f) POSITIVE CONTROL: the cycle cut -> no finding' -ForegroundColor Cyan
  $cut = Join-Path $WorkDir 'cut'
  Copy-Tree (Join-Path $Repo 'circular-demo') $cut
  $p = Join-Path $cut 'DemoUIConnect.pas'
  $txt = [IO.File]::ReadAllText($p)
  $new = [regex]::Replace($txt, '(?m)^(\s*)DemoGagePort(\s*[,;])', '${1}System.Types${2}', 1)
  Check 'f: SANITY the hand cut changed DemoUIConnect.pas' ($new -ne $txt) ''
  [IO.File]::WriteAllText($p, $new, [Text.Encoding]::ASCII)
  $cdb = Index-Copy $cut 'cut'
  $r = Lint-One $p $cdb
  Check 'f: DemoUIConnect.pas in the cut copy -> 0 findings' ($null -ne $r.Rows -and $r.Rows.Count -eq 0) $r.Out
  $r = Lint-One (Join-Path $cut 'DemoAudit.pas') $cdb
  Check 'f: CONTROL the untouched 4-unit cycle still reports on DemoAudit.pas' ($r.Rows -and $r.Rows.Count -eq 1) $r.Out

  Write-Host '== (g) fix round 1: a closing edge inside {$IFDEF} / {$I} (tests\fixtures\cyclefix\incuses)' -ForegroundColor Cyan
  $inc = Join-Path $WorkDir 'incuses'
  New-Item -ItemType Directory -Force $inc | Out-Null
  Copy-Item (Join-Path $Repo 'tests\fixtures\cyclefix\incuses\*') $inc -Force
  $idb = Join-Path $WorkDir 'incuses.sqlite'
  $iout = & { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $inc 'IncUses.dproj') --db $idb --library-db none 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check 'g: SANITY incuses indexed with 0 errors' ($iout -match 'DefB\.pas\s*->.*0 errors' -and $iout -notmatch '[1-9]\d* errors') $iout
  foreach ($u in @(@('DefA.pas', 15, 'defa'), @('DefB.pas', 16, 'defb'))) {
    $r = Lint-One (Join-Path $inc $u[0]) $idb
    Check "g: $($u[0]): exactly 1 circular-uses finding" ($r.Rows -and $r.Rows.Count -eq 1) $r.Out
    Check "g: $($u[0]): on its uses entry, line $($u[1])" ($r.Rows -and $r.Rows[0].start_line -eq $u[1]) $r.Out
    Check "g: $($u[0]): fix_hint --unit $($u[2])" ($r.Rows -and "$($r.Rows[0].fix_hint)" -like "*--unit $($u[2])") $r.Out
  }
  # {$I}: the index records NO unit_uses row for a uses clause inside an include, so the IncA <-> IncB
  # cycle does not exist for lint-all, cycles or lint <file> alike (an extractor gap, reported, not
  # pinned here: a check would fail the day the gap is fixed).
  $cyc = & { $ErrorActionPreference = 'Continue'; & $Exe cycles --db $idb 2>$null } | Out-String
  $r = Lint-One (Join-Path $inc 'IncB.pas') $idb
  Write-Host ("  NOTE include cycle: cycles groups=" + ([regex]::Matches($cyc, '\[\d+ units\]')).Count + ", lint IncB.pas findings=" + @($r.Rows).Count) -ForegroundColor DarkGray
} finally {
  Pop-Location
}
Write-Host ("{0} PASS" -f $script:Passed)
Remove-Scratch
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'ALL PASS' -ForegroundColor Green
exit 0
