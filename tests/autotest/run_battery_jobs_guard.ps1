<#
  run_battery_jobs_guard.ps1 -- the battery's -Jobs option and its serial
  quarantine.

  WHY THIS EXISTS
  ---------------
  `tests\run_battery.ps1 -Jobs N` runs most runners concurrently and a named
  quarantine serially. A runner joins the quarantine by carrying
  `# dl:serial: <reason>` in its first 60 lines. Two things can rot silently:

    * the marker regex and the driver's reader drift apart, so a runner that
      LOOKS quarantined is silently run in parallel;
    * a new runner joins the LSP proxy family without a marker.

  Neither fails anything today -- a battery that runs a proxy guard in parallel
  usually still passes, and only flakes later, which is the worst way to find
  out. So both are asserted here.

  WHAT THE QUARANTINE IS, AND WHAT IT IS NOT
  ------------------------------------------
  It is NOT "the runners that write the shared staged exe". The note that asked
  for -Jobs (INBOX-battery-is-single-threaded-on-a-9-thread-box) said eight
  runners write it and named them. MEASURED 2026-08-30: **zero do.** Every hit
  was a mention of `build_draglint_win64.bat` inside a block comment or a
  Write-Host advice string, or a Copy-Item pulling the tree-sitter DLLs OUT of
  dll-win64 into the runner's own scratch dir. run_engine_hold does take an
  exclusive FileShare.None lock, but on its own $tmp\target.exe.

  That refutation is asserted below (check 3), because it is the load-bearing
  premise: if a runner ever does start writing the staged engine, parallelism
  becomes unsafe and this guard must go red.

  The quarantine IS the LSP proxy family, which is documented to have interfered
  with itself while strictly SERIALISED.
#>
[CmdletBinding()]
param(
  [string]$RepoRoot = ''
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $RepoRoot) { $RepoRoot = "$PSScriptRoot\..\.." }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

$RepoRoot  = (Resolve-Path $RepoRoot).Path
$driver    = Join-Path $RepoRoot 'tests\run_battery.ps1'
$testsRoot = Join-Path $RepoRoot 'tests'
if (-not (Test-Path $driver)) { Write-Host "FATAL: no driver at $driver" -ForegroundColor Red; exit 2 }

$driverText = Get-Content -LiteralPath $driver -Raw

Write-Host ''
Write-Host 'The driver exposes -Jobs and defaults it to serial' -ForegroundColor Cyan
Check 'run_battery.ps1 declares [int]$Jobs' `
  ($driverText -match '\[int\]\$Jobs\s*=\s*1') `
  'must default to 1 -- the serial path is the reference every green claim is measured against'
Check 'the driver reads the dl:serial marker' `
  ($driverText -match 'dl:serial') ''

# The driver's own reader, quoted here so the two cannot drift apart silently.
function SerialReason([string]$path) {
  foreach ($ln in (Get-Content -LiteralPath $path -TotalCount 60 -ErrorAction SilentlyContinue)) {
    $m = [regex]::Match($ln, '^\s*#\s*dl:serial:\s*(.+?)\s*$')
    if ($m.Success) { return $m.Groups[1].Value }
  }
  return ''
}

# THIS FILE IS EXCLUDED FROM ITS OWN SCANS, and that is not a convenience.
# It is a guard ABOUT markers, so it necessarily quotes the marker syntax and the
# staged-engine patterns in its prose and its regexes. Included, it marks itself
# quarantined and reports itself as a writer -- which is exactly the "a text scan
# cannot tell code from prose" error it exists to pin. The positive control below
# plants a REAL unmarked runner, so excluding self does not weaken anything.
$selfPath = $MyInvocation.MyCommand.Path
$runners = @(Get-ChildItem -Path $testsRoot -Recurse -File -Filter 'run_*.ps1' |
             Where-Object { $_.FullName -ne $driver -and $_.FullName -ne $selfPath })
$marked = @()
foreach ($r in $runners) {
  $why = SerialReason $r.FullName
  if ($why -ne '') { $marked += [pscustomobject]@{ Path = $r.FullName; Why = $why } }
}
Write-Host ("  {0} runner(s) enumerated, {1} quarantined" -f $runners.Count, $marked.Count) -ForegroundColor DarkGray
foreach ($m in $marked) {
  Write-Host ("      {0}" -f (Split-Path $m.Path -Leaf)) -ForegroundColor DarkGray
}

Write-Host ''
Write-Host 'Every quarantined runner states a reason' -ForegroundColor Cyan
Check 'the quarantine is not empty' ($marked.Count -gt 0) `
  'an empty quarantine means the marker regex stopped matching, not that the hazard went away'
$vague = @($marked | Where-Object { $_.Why.Length -lt 20 })
Check 'no quarantine entry has a stub reason' ($vague.Count -eq 0) `
  ("vague: " + (($vague | ForEach-Object { Split-Path $_.Path -Leaf }) -join ', '))

Write-Host ''
Write-Host 'Runners measured flaky under -Jobs 8 stay quarantined' -ForegroundColor Cyan
# 2026-10-15: each failed only in parallel batteries and passed
# every serial re-run. Named here so dropping the marker is a red, not a surprise.
# run_forward_decl_shadow.ps1 was in this list until 1.70 (TESTCONVK): its DLTester twin DLT.T170k.ForwardDeclShadow spawns its engines one by one, no marker to carry.
# run_score_cycle_playbook_selftest.ps1 left in 1.70 (TESTCONVBJ): retired into its DLTester twin.
$loadSensitive = @(# run_readonly_then_writer_same_process.ps1 left in 2.1 CONV1: retired into DLT.T4cs4.ReadonlyThenWriterSameProcess
                   # v163 TESTINFRA4: the five 1.62 battery flakes (-Jobs 4 only; each passed serially)
                   # run_fieldrepo_lookup_orm3_cache.ps1 left in 2.4 PS24-04: retired into DLT.T4e3.FieldrepoLookupOrm3Cache
                   )
# run_lsp_project_created_mid_session_guard.ps1 left in 1.70 TESTCONVA (DLT.T170a.LspProjectCreatedMidSession); run_uses_fix_include_skip.ps1 left in 1.70 TESTCONVBN (DLT.T4gs2.UsesFixIncludeSkip; the twin is not a PS runner, so its marker left with it).
$unmarkedLoad = @($loadSensitive | Where-Object {
  $f = Join-Path $RepoRoot "tests\autotest\$_"
  -not (Test-Path $f) -or ((SerialReason $f) -eq '')
})
Check 'every load-sensitive runner carries dl:serial' ($unmarkedLoad.Count -eq 0) "unmarked: $($unmarkedLoad -join ', ')"

Write-Host 'The LSP proxy family is quarantined -- it interfered even SERIALLY' -ForegroundColor Cyan
# Match the family by FILENAME. Matching on file CONTENT would sweep in
# DLTester DLT.T4fs1.FlowTyperefNotARead, whose fixture merely quotes the identifier
# TLspProxyOptions in a Pascal sample -- a text scan reading prose as code,
# which is the same mistake that produced the phantom "eight writers".
# The word 'proxy' anywhere in the name, not only lsp_proxy: run_v1523_PROXY_shutdown.ps1 was the last member that
# was a PowerShell runner (2.0; retired in 2.5), and the narrow pattern had never covered it.
$proxyNameRe = '(^|_)proxy(_|\.)'
$proxyFamily = @($runners | Where-Object { $_.Name -match $proxyNameRe })
# 2.5 PS25-07: the last PowerShell member (run_v1523_PROXY_shutdown.ps1) is retired into the DLTester twin
# DLT.Ps2507.ProxyShutdown, so the family may be empty; the marker check below stays for any proxy runner added again.
Write-Host "  proxy runners left: $($proxyFamily.Count)"
$unmarkedProxy = @($proxyFamily | Where-Object { (SerialReason $_.FullName) -eq '' })
Check 'every proxy runner carries dl:serial' ($unmarkedProxy.Count -eq 0) `
  ("unmarked: " + (($unmarkedProxy | ForEach-Object { $_.Name }) -join ', '))

Write-Host ''
Write-Host 'PREMISE CHECK: no runner writes the shared staged engine' -ForegroundColor Cyan
# If this ever goes red, parallelism is no longer safe and the quarantine must
# grow. Deliberately checks for an INVOCATION or a write, not a mention: the
# phantom eight were all mentions.
$writers = @()
foreach ($r in $runners) {
  $raw = Get-Content -LiteralPath $r.FullName -Raw
  # strip <# block comments #>, trailing # line comments, and Write-Host lines
  $code = [regex]::Replace($raw, '(?s)<#.*?#>', ' ')
  $code = ($code -split "`n" | ForEach-Object {
             $ln = $_
             $h = $ln.IndexOf('#')
             if ($h -ge 0 -and (($ln.Substring(0, $h).ToCharArray() | Where-Object { $_ -eq "'" }).Count % 2 -eq 0)) {
               $ln = $ln.Substring(0, $h)
             }
             if ($ln -match 'Write-Host') { '' } else { $ln }
           }) -join "`n"
  # For the build-script check, ALSO strip quoted string literals. run_exe_freshness
  # builds the advice text 'run build\build_draglint_win64.bat' inside a $(if ...)
  # expression on an ordinary line -- a message, not an invocation. Naming the
  # build script in a string you print is precisely what the phantom eight did.
  $codeNoStr = [regex]::Replace($code, "'[^'`n]*'", ' ')
  $codeNoStr = [regex]::Replace($codeNoStr, '"[^"`n]*"', ' ')
  if ($codeNoStr -match 'build_draglint\w*\.bat') {
    $writers += ($r.Name + ' (invokes the build script)')
  }
  foreach ($ln in ($code -split "`n")) {
    if ($ln -match '(Copy-Item|Move-Item|robocopy|xcopy)' -and $ln -match 'dll-win64') {
      # dll-win64 as the FIRST path is a read (copying OUT of the staged tree)
      $paths = [regex]::Matches($ln, '"[^"]+"|\$\w[\w\\.$]*')
      if ($paths.Count -gt 0 -and $paths[0].Value -notmatch 'dll-win64') {
        $writers += ($r.Name + ' (writes into dll-win64)')
      }
    }
  }
}
Check 'zero runners stage or overwrite third_party\dll-win64' ($writers.Count -eq 0) `
  (($writers | Select-Object -Unique) -join '; ')

Write-Host ''
Write-Host 'Every writer of the SHARED engine rules dir is quarantined' -ForegroundColor Cyan
# THE CHECK ABOVE WAS NOT ENOUGH, and this one exists because the A/B said so.
# "No runner writes the staged exe" is true, and three runners nonetheless
# re-stage <exeDir>\rules -- the catalogue every other runner READS. That is a
# genuine write to shared state that the dll-win64 question simply did not ask
# about, and it cost a real red: run_store_tests failed its circular-uses case
# under -Jobs 8 while passing serially.
#
# So this asserts CONTAINMENT (they carry the marker), not absence. Deleting the
# staging would be wrong -- these runners need it when invoked standalone.
#
# 2.2: the last PS rules-writer (run_v167_RCF3.ps1) was retired into its DLTester
# twin, so the real set is now EMPTY and "found at all" can no longer be the
# non-vacuity premise. The premise is now a POSITIVE CONTROL on the detector
# itself: a planted writer line must be caught, a commented one must not.
function Test-RulesWriterText([string]$raw) {
  $code = [regex]::Replace($raw, '(?s)<#.*?#>', ' ')
  foreach ($ln in ($code -split "`n")) {
    if ($ln -match '^\s*#') { continue }
    if ($ln -match '(Copy-Item|New-Item|Remove-Item|Out-File|Set-Content)' -and
        $ln -match '\$rulesDst') { return $true }
  }
  return $false
}
$ruleWriters = @($runners | Where-Object { Test-RulesWriterText (Get-Content -LiteralPath $_.FullName -Raw) })
$unquarantined = @($ruleWriters | Where-Object { (SerialReason $_.FullName) -eq '' })
$plantHit  = Test-RulesWriterText ("`$x = 1`n  Copy-Item -Path `$src -Destination `$rulesDst -Force`n")
$plantMiss = Test-RulesWriterText ("  # Copy-Item -Path `$src -Destination `$rulesDst`n<# Set-Content `$rulesDst #>`n")
Check 'POSITIVE CONTROL the rules-writer scan catches a planted writer and skips commented ones' ($plantHit -and -not $plantMiss) `
  "planted=$plantHit commented=$plantMiss; real rules-writers found $($ruleWriters.Count)"
Check 'every rules-writer carries dl:serial' ($unquarantined.Count -eq 0) `
  ("unquarantined: " + (($unquarantined | ForEach-Object { $_.Name }) -join ', '))

Write-Host ''
Write-Host 'No two runners share a FIXED scratch directory' -ForegroundColor Cyan
# THE QUESTION THE 2026-08-30 CENSUS DID NOT ASK.
#
# That census established "zero runners write the staged exe" (check 3 above)
# and was read as clearing the tree for parallelism. It cleared exactly what it
# asked. A runner that wipes its own scratch directory recursively at startup
# is perfectly safe alone and destroys a sibling's fixtures mid-run if the two
# happen to have picked the same fixed name.
#
# Measured 2026-09-07 across 481 runners: 444 distinct literal scratch names,
# and exactly ONE genuine collision -- run_helper_edges.ps1 and
# run_helper_method_edges.ps1 both on $env:TEMP\drag-lint-helper-edges, added
# 2026-08-30, i.e. AFTER the census that had cleared the tree. Renamed in the
# same change as this check. One collision is a rename; the absence of a check
# is why nobody noticed for a week.
#
# Deliberately narrow: only FIXED literal names under a temp root. A directory
# built with a GUID or a PID is unique by construction and is skipped, so this
# cannot nag about the safe idiom.
$scratchRe = '(?:\$env:TEMP|\$env:TMP|C:\\TEMP)\\([A-Za-z0-9._-]+)'
function Get-FixedScratchNames([string]$Root) {
$byName    = @{}
foreach ($f in @(Get-ChildItem -Path $Root -Recurse -File -Filter 'run_*.ps1')) {
  $inBlockComment = $false
  foreach ($line in (Get-Content -LiteralPath $f.FullName)) {
    # COMMENTS ARE NOT CODE. Caught red-handed the first time this ran: the
    # block comment above NAMES the colliding directory, so the scan reported
    # this very guard as one of the two owners. A text scan that cannot tell
    # prose from code is the recurring shape of a false finding in this repo.
    if ($inBlockComment) { if ($line -match '#>') { $inBlockComment = $false }; continue }
    if ($line -match '<#') { if ($line -notmatch '#>') { $inBlockComment = $true }; continue }
    if ($line -match '^\s*#') { continue }
    # A GUID/PID on the same line makes the path unique per run, not fixed.
    if ($line -match 'Guid|GetRandomFileName|\$PID|ProcessId') { continue }
    foreach ($m in [regex]::Matches($line, $scratchRe)) {
      $name = $m.Groups[1].Value.ToLowerInvariant()
      if (-not $byName.ContainsKey($name)) { $byName[$name] = New-Object 'System.Collections.Generic.HashSet[string]' }
      [void]$byName[$name].Add($f.Name)
    }
  }
}
return $byName
}
$byName = Get-FixedScratchNames $testsRoot
$shared = @($byName.GetEnumerator() | Where-Object { $_.Value.Count -gt 1 })
# A collision between two runners that are BOTH quarantined can never happen in
# parallel, so it is not a defect -- report it, do not fail on it.
$unsafe = @($shared | Where-Object {
  $owners = @($_.Value)
  $parallel = @($owners | Where-Object {
    $path = @(Get-ChildItem -Path $testsRoot -Recurse -File -Filter $_ | Select-Object -First 1).FullName
    $path -and ((SerialReason $path) -eq '')
  })
  $parallel.Count -gt 1
})
# VACUITY, proven by a PLANTED pair rather than by the tree still containing the
# defect. Until 2026-09-28 this asserted the real tree had >0 fixed names -- true
# only while the bug it guards against existed. The TH-2 sweep made every runner
# per-run and this check went red for doing its job. A planted pair sharing one
# fixed name must be found with two owners; a per-run ($PID) line must not.
$plant = Join-Path ([IO.Path]::GetTempPath()) ("jobs-guard-plant-{0}" -f $PID)
try {
  New-Item -ItemType Directory -Path $plant -Force | Out-Null
  [IO.File]::WriteAllText((Join-Path $plant 'run_plant_a.ps1'), "`$d = Join-Path `$env:TEMP 'x'`r`n`$w = 'C:\TEMP\planted_shared'`r`n", [Text.Encoding]::ASCII)
  # Split so DLTester DLT.T4ds4.ScratchDirsArePerRun does not read THIS line as a fixed path.
  [IO.File]::WriteAllText((Join-Path $plant 'run_plant_b.ps1'), ("`$w = `"`$env:TEMP" + '\planted_shared' + "`"`r`n"), [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $plant 'run_plant_c.ps1'), "`$w = `"C:\TEMP\planted_safe_`$PID`"`r`n", [Text.Encoding]::ASCII)
  $pl = Get-FixedScratchNames $plant
  Check 'POSITIVE CONTROL the scan finds a planted fixed name shared by two runners' `
    ($pl.ContainsKey('planted_shared') -and ($pl['planted_shared'].Count -eq 2)) ("found: " + (($pl.Keys) -join ', '))
  Check 'POSITIVE CONTROL and skips a per-run ($PID) name' (-not ($pl.Keys | Where-Object { $_ -like 'planted_safe*' })) ''
} finally {
  if (Test-Path -LiteralPath $plant) { Remove-Item -LiteralPath $plant -Recurse -Force -ErrorAction SilentlyContinue }
}
Check 'no fixed scratch directory is shared by two parallel-eligible runners' ($unsafe.Count -eq 0) `
  (($unsafe | ForEach-Object { "$($_.Key) <- " + (@($_.Value) -join ', ') }) -join ' ; ')
if ($shared.Count -gt $unsafe.Count) {
  Write-Host ("  [note] $($shared.Count - $unsafe.Count) shared name(s) are safe because their owners are all dl:serial") -ForegroundColor DarkGray
}

Write-Host ''
Write-Host 'POSITIVE CONTROL -- a planted unmarked proxy runner makes this FAIL' -ForegroundColor Cyan
# Without this, every assertion above passes when the marker regex matches
# nothing at all.
$plant = Join-Path $testsRoot 'autotest\run_lsp_proxy_zz_guard_control.ps1'
$controlCaught = $false
try {
  Set-Content -LiteralPath $plant -Value "Write-Host 'control'`r`nexit 0" -Encoding Ascii
  $replanted = @(Get-ChildItem -Path $testsRoot -Recurse -File -Filter 'run_*.ps1' |
                 Where-Object { $_.Name -match $proxyNameRe })
  $stillUnmarked = @($replanted | Where-Object { (SerialReason $_.FullName) -eq '' })
  $controlCaught = ($stillUnmarked.Count -eq 1 -and $stillUnmarked[0].Name -eq 'run_lsp_proxy_zz_guard_control.ps1')
} finally {
  if (Test-Path $plant) { Remove-Item -LiteralPath $plant -Force }
}
Check 'an unmarked lsp_proxy runner is detected' $controlCaught `
  'if this passes vacuously the check above proves nothing'
Check 'the planted control was cleaned up' (-not (Test-Path $plant)) ''

Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
