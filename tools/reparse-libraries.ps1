<#
  reparse-libraries.ps1 -- the re-parse after a DRAGLINT_EXTRACTOR_VERSION or
  resolver bump, in the owner's order (ruling Q5, 1.43):

    phase 1  every library platform, ALL IN PARALLEL, nothing else alongside
    phase 2  every project section (their resolve pass then reads a fresh library)
    phase 3  catch-up: one more `index --all`, which should find almost nothing

  reindex-all.ps1 stays for the old all-three-at-once shape. This runner differs
  in three ways: the order above; it waits for each phase and stops if a library
  fails; and it keeps ONE file, <OutDir>\SUMMARY.txt, whose first line is the
  progress line with an ETA:

    REPARSE phase=libraries elapsed=2h10m eta=2026-11-05T14:20 (left 5h40m) | ...

  The file ends with the single line `REPARSE DONE` on success, the marker other
  sessions already wait for, or `REPARSE FAILED <why>`.

  THE ETA IS AN ESTIMATE. Per-file cost is very uneven (1.42: a file took from
  under a second to three minutes), so the parse part extrapolates from the rate
  so far, and the post-parse and project parts use -PostParseMin, -ProjectsMin
  and -CatchUpMin, measured values from the 1.42 run. A resumed run counts only
  the files it re-parses, so its ETA starts high and corrects itself.

  THE SEARCH STAGE (1.52.2): a library's post-parse `search` stage writes about
  -SearchRowsPerFile rows per library file at about -SearchRowsPerSec rows/s (1.52.1:
  ~1.4M rows per library at 90-210/s, 2.7-3.7 h) -- far longer than -PostParseMin, which
  covers only the other post-parse stages. Until the stage starts the ETA adds that
  estimate; once its `search write <n> of <m>` progress lines appear, the rest is
  extrapolated from the stage's own rate so far. Since 1.54 (SEARCHFAST bulk fill) the stage
  writes ~1.4M rows in 38-71 s, in place or fresh (1.56b, 1.57, 1.59 logs), so the default
  -SearchRowsPerSec is 20000 (v160 REPARSE); 100 added a phantom ~3.9 h to every early ETA.

  ALONE MEANS ALONE. The run refuses to start while another engine is running a
  long verb (index, lint-all, ...), because concurrent work cannot be told apart
  from a slow engine afterwards. -AllowBusy overrides that and the fact is written
  to the summary. It does not stop anything: stopping lanes is the integrator's call.

  SAFE TO INTERRUPT. Per-file resume means a killed run continues where it
  stopped; re-run this script with the same -OutDir.

  Usage (from any folder; run it in the background, it waits for all phases):
    pwsh -File tools\reparse-libraries.ps1 -OutDir C:\TEMP\claude\lanes\143\reparse
    pwsh -File tools\reparse-libraries.ps1 -OutDir <dir> -Status
    pwsh -File tools\reparse-libraries.ps1 -OutDir <dir> -Fresh
    pwsh -File tools\reparse-libraries.ps1 -DryRun

  -Fresh (IDXPERF P1, 1.52.1): build each library into an EMPTY file. Before phase 1 the old
  <db>, <db>-wal and <db>-shm of every library platform are moved to <db>.before-fresh*; the
  engine then builds the library from scratch, which skips the per-file delete of old rows
  (measured 2x to 4x a first parse of the same files, in place). The old files are the way
  back: on a failed library the run stops and the summary names them, and the part-built new
  file stays so a re-run with the same -OutDir resumes it (an existing .before-fresh file is
  never overwritten and never moved again). Only THIS run's own file counts as a resume: the run
  writes <OutDir>\fresh-<library>.sqlite.marker when it moves a library, and a .before-fresh without
  that marker is a LEFTOVER of an earlier re-parse -- the run then REFUSES (exit 5, the summary names
  the file) instead of re-parsing in place. -ResumeFresh adopts such a file as this run's own. Roll back by hand: delete the new <db>, move the
  .before-fresh files back. The old files are NOT deleted on success -- do that once the new
  library is accepted. Library answers (find-unit, resolve of every project) are absent while
  the library builds. D5 is not touched (its root is a share, not a manifest section).
  A library file an editor holds open is moved after the engine hold (`ide-release`, obeyed
  by the IDE plugin and, from v158, the VS Code extension) makes it let go; the hold is
  cleared after the move (tools\reparse-fresh-move.ps1). Refuses (exit 4) only when a file is
  still held after ~90 s -- a holder that ignores the hold: `drag-lint shutdown --all --wait 30`.

  -OldCopyDir <dir> (1.70 FIXACC): before phase 1, copy every <WorkDir>\..\_D-RAG\*.sqlite (+ -wal,
  -shm) to <dir>\<path without the drive, '\' -> '~'> -- the old side of the acceptance compare.
  Hidden _D-RAG folders (the engine hides them) are included; an existing copy is never overwritten,
  so a re-run with the same -OldCopyDir keeps the pre-run side. Use it instead of a starter's own walk.

  A resumed -Fresh run counts its library total as the old library's files less the ones the
  part-built file already holds, so `parsed n/total` never exceeds the total (1.70 FIXACC).

  1.71 REPARSEA (plan docs\PLAN-171-parallel-reparse-FABLE.md, phase A):
    A1  children are checked every -PollSec (default 5 s, was 60); SUMMARY.txt is still rewritten
        only every -SummarySec (60 s) and at once when a step starts or ends, so a phase change
        shows within one poll.
    A2  a platform's project sections start as soon as THAT platform's library closes. A section's
        platform is the one stamped in its project DB (schema_meta indexer_fingerprint plat=), the
        engine's own second choice after --platform; the .dproj default is not used (on the real
        manifest it agreed with the stamp for all 32 sections that have one, but 9 have none).
        A section without a stamp, or whose library is not rebuilt in this run, waits for every
        library (the old behaviour); so does everything when the dry run fails.    A3  -ProjectJobs 0 (default) = min(sections, cores - 2). The cap counts EVERY running child
        of the run (a library counts 1, a project step counts its --jobs): a step starts only while
        fewer than the cap run, with min(its sections, cap - running) jobs, so libraries, project
        groups and the remainder together never exceed cores - 2 (-Cores = a test hook, default the
        machine's). An explicit -ProjectJobs N is the cap in the same way.
        The projects ETA scales with the jobs. -ProjectsMin APPLIES ONLY WHEN PASSED (its default
        75 is not used any more); passed, it is the whole projects estimate, as before 1.71.
    A failed step (exit not 0) starts nothing further -- not its platform's group, not the
        remainder, not the catch-up; steps already running finish; the run exits 1 and the last
        SUMMARY line is `REPARSE FAILED: <step>=<exit>[, ...]`.
    -ShowSections prints section -> platform -> how it was decided, and exits (read-only).

  -PruneBackups (2.19): no re-parse; deletes the old library backups (library-Win32 / Win64 *.sqlite.before-*) except the
  newest pair, about 9 GB for each older pair. The folder is that of the live libraries, or -LibraryDir.
    pwsh -File tools\reparse-libraries.ps1 -PruneBackups -DryRun                     lists KEEP and DELETE, deletes nothing
    pwsh -File tools\reparse-libraries.ps1 -PruneBackups -ReleaseCheck <report>      deletes, when the report is green
  Green = the last line of the report is `REPARSE ACCEPTANCE: PASS` (tools\reparse_acceptance.ps1 -Out) or `RENEW DONE`, and
  the report is newer than the newest backup. Otherwise exit 6 and nothing is deleted. Exit 1 = a file is held open and stays.
  A re-parse itself never deletes a backup; its SUMMARY.txt says how much the older ones take.

  -Platforms takes a comma list (win32,win64,d5). Both forms work: from a pwsh prompt
    & tools\reparse-libraries.ps1 -Platforms win32,win64 -OutDir <dir>
  and through -File (one comma string, split inside the script):
    pwsh -File tools\reparse-libraries.ps1 -Platforms win32,win64 -OutDir <dir>
#>
[CmdletBinding()]
param(
  [string]$Engine = '',
  [string]$OutDir = 'C:\TEMP\draglint-reparse',
  [string]$WorkDir = 'C:\Projects',
  [string[]]$Platforms = @('win32', 'win64'),
  [string]$D5Root = '\\alex9-1\D5Source',   # used only when -Platforms contains 'd5' (Delphi 5 source copy; wave 151 OPS)
  [string]$D5Db = 'C:\Projects\.drag-lint\library-D5.sqlite',
  [string]$ProjectsCsv = '',
  [int]$ProjectJobs = 0,          # 0 = auto: min(sections, cores - 2) (1.71 A3); was 4
  [int]$Cores = 0,                # test hook: 0 = this machine's logical processors
  [switch]$ShowSections,
  [int]$PollSec = 5,              # how often children are checked (1.71 A1; was 60)
  [int]$SummarySec = 60,          # SUMMARY.txt is rewritten at most this often, plus on every step start/end
  [double]$PostParseMin = 60,
  [double]$ProjectsMin = 75,
  [double]$CatchUpMin = 3,
  [double]$SearchRowsPerFile = 200,
  [double]$SearchRowsPerSec = 20000,
  [switch]$AllowBusy,
  [switch]$Fresh,
  [switch]$ResumeFresh,
[string]$OldCopyDir = '',
  [switch]$PruneBackups,
  [string]$ReleaseCheck = '',     # with -PruneBackups: the report that must be green
  [string]$LibraryDir = '',       # with -PruneBackups: the folder of the libraries; '' = ask the engine

  [switch]$DryRun,
  [switch]$Status
)

$ErrorActionPreference = 'Stop'
# Through `pwsh -File` a [string[]] arrives as ONE string (`-Platforms win32,win64` = 'win32,win64'): split on commas here.
$Platforms = @($Platforms | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ -ne '' })
if ($Engine -eq '') {
  $Engine = Join-Path $PSScriptRoot '..\third_party\dll-win64\drag-lint.exe'
  # A re-parse with a grammar DLL that is not HEAD's is hours of silently wrong facts, and
  # `info` still says current (2026-11-10, DFM v1.1 under a v1.2.0 HEAD). Only the deployed
  # engine dir is checked; an explicit -Engine is the caller's own pinned copy.
  if (-not $PruneBackups) { & pwsh -NoProfile -File (Join-Path $PSScriptRoot '..\build\check-thirdparty-head.ps1') -Root (Join-Path $PSScriptRoot '..') }
  if (-not $PruneBackups -and $LASTEXITCODE -ne 0) { throw "third_party DLLs differ from git HEAD -- fix before a re-parse (see above)" }
}
$Summary = Join-Path $OutDir 'SUMMARY.txt'
. (Join-Path $PSScriptRoot 'reparse-prune-backups.ps1')

# The folder of the platform libraries; '' when the engine names none.
function Get-LibraryDir {
  foreach ($plat in @($Platforms | Where-Object { $_ -ne 'd5' })) {
    $paths = (& $Engine resolve-dbs --platform $plat --json 2>$null) -join '' | ConvertFrom-Json
    $db = @($paths | Where-Object { $_ -match '\\library-[^\\]+\.sqlite$' }) | Select-Object -Last 1
    if ($db) { return (Split-Path -Parent $db) }
  }
  return ''
}

if ($Status) {
  if (Test-Path $Summary) { Get-Content $Summary } else { "no run found in $OutDir" }
  exit 0
}

if ($PruneBackups) {
  if ($LibraryDir -eq '') { $LibraryDir = Get-LibraryDir }
  if ($LibraryDir -eq '' -or -not [IO.Directory]::Exists($LibraryDir)) { Write-Host "PRUNE REFUSED: no library folder '$LibraryDir'"; exit 2 }
  exit (Invoke-PruneBackups $LibraryDir $ReleaseCheck $DryRun)
}

function Format-Span([double]$Seconds) {
  $s = [Math]::Max(0, [int]$Seconds)
  if ($s -ge 3600) { return '{0}h{1:00}m' -f [int][Math]::Floor($s / 3600), [int][Math]::Floor(($s % 3600) / 60) }
  return '{0}m{1:00}s' -f [int][Math]::Floor($s / 60), ($s % 60)
}

# A log the engine still holds open: share everything, never lock it.
function Read-LogLines([string]$Path) {
  if (-not (Test-Path $Path)) { return @() }
  $fs = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite,Delete')
  try {
    $sr = New-Object IO.StreamReader($fs)
    $text = $sr.ReadToEnd()
  } finally { $fs.Dispose() }
  return @($text -split "`r?`n")
}

# What one library's stdout says so far: files parsed, the running post-parse
# stage, and whether the section's closing line has been written.
function Read-LibraryProgress([string]$LogPath) {
  $parsed = 0; $stage = ''; $closed = $false; $searchSeen = $false
  $searchDone = 0; $searchTotal = 0; $searchSec = 0.0
  foreach ($line in (Read-LogLines $LogPath)) {
    if ($line -match ' -> \d+ symbols, \d+ refs, \d+ errors') { $parsed++; continue }
    if ($line -match '^\s*stage: (\S+) -- started') {
      $stage = $Matches[1]
      if ($stage -eq 'search') { $searchSeen = $true }
      continue
    }
    # e.g. `stage: search -- still running, 159m02s elapsed, search write 1374124 of 1404914, 211/s`
    if ($line -match '^\s*stage: search -- still running, (\d+)m(\d+)s elapsed, search write (\d+) of (\d+)') {
      $searchSec = [double]$Matches[1] * 60 + [double]$Matches[2]
      $searchDone = [long]$Matches[3]; $searchTotal = [long]$Matches[4]
      continue
    }
    if ($line -match '^=== Library .* files=\d+') { $closed = $true; continue }
  }
  return [pscustomobject]@{ Parsed = $parsed; Stage = $stage; Closed = $closed; SearchSeen = $searchSeen
    SearchDone = $searchDone; SearchTotal = $searchTotal; SearchSec = $searchSec }
}

# Seconds the library `search` stage still needs. Before it starts: the per-file estimate;
# while it runs: the rows left at the stage's own rate so far; after it: none.
function Get-SearchLeft($Progress, [int]$Files) {
  $estimate = [Math]::Max(0, $Files) * $SearchRowsPerFile / $SearchRowsPerSec
  if (-not $Progress.SearchSeen) { return $estimate }
  if ($Progress.Stage -ne 'search') { return 0.0 }
  if ($Progress.SearchDone -gt 0 -and $Progress.SearchSec -gt 0) {
    return [Math]::Max(0, $Progress.SearchTotal - $Progress.SearchDone) * $Progress.SearchSec / $Progress.SearchDone
  }
  return [Math]::Max(60, $estimate - $Progress.SearchSec)
}

# Rows in one DB's files table, read-only. Unknown (no file, engine error) is 0.
function Get-DbFileCount([string]$Db) {
  try {
    if (-not $Db) { return 0 }
    $json = (& $Engine sql --db $Db --query 'select count(*) from files' --json 2>$null) -join '' | ConvertFrom-Json
    return [int]$json.rows[0][0]    # sql --json rows are positional
  } catch { return 0 }
}

function Get-LibraryFileCount([string]$Platform) {
  # Read-only, before the run. Unknown stays 0 and the ETA says so.
  try {
    if ($Platform -eq 'd5') { $db = $D5Db } else {
    $paths = (& $Engine resolve-dbs --platform $Platform --json 2>$null) -join '' | ConvertFrom-Json
    $db = @($paths | Where-Object { $_ -match '\\library-[^\\]+\.sqlite$' }) | Select-Object -Last 1 }
    return Get-DbFileCount $db
  } catch { return 0 }
}

# 1.70 FIXACC: the old side of an acceptance compare. Every <WorkDir>\..\_D-RAG\*.sqlite (+ -wal,
# -shm) is copied to <OldCopyDir>\<path without the drive, '\' -> '~'>, the name the 1.69 / 1.70
# deploy starters used. -Force is the point: the engine marks a project's _D-RAG folder Hidden
# (GhostDir, v0.47, like the IDE's __history), and Get-ChildItem without -Force skips hidden
# folders -- 12 databases had no old copy in 1.69 and again in 1.70 (ACCEPT-170 "OLD SIDE GAP").
# An existing copy is never overwritten: a re-run with the same -OldCopyDir must not replace the
# old side with a database this run already re-parsed. Returns @(copied, kept).
function Copy-ProjectDbsOld([string]$Root, [string]$Dest) {
  [void][IO.Directory]::CreateDirectory($Dest)
  $copied = 0; $kept = 0
  $dbs = @(Get-ChildItem -LiteralPath $Root -Recurse -Depth 6 -Force -File -Filter *.sqlite -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match '\\_D-RAG\\[^\\]+\.sqlite$' })
  foreach ($f in $dbs) {
    $t = Join-Path $Dest ($f.FullName.Substring(3).Replace('\', '~'))
    if (Test-Path -LiteralPath $t) { $kept++; continue }
    foreach ($x in '-wal', '-shm') {
      if (Test-Path -LiteralPath "$($f.FullName)$x") { [IO.File]::Copy("$($f.FullName)$x", "$t$x", $false) }
    }
    [IO.File]::Copy($f.FullName, $t, $false)
    $copied++
  }
  return @($copied, $kept)
}

# Engines busy with a long verb. An IDE plugin's or an editor's LSP engine serves
# queries and is not load of this kind, so only the named verbs count.
function Get-BusyEngines {
  $long = 'index|lint-all|lint-project|document-all|cycles|convert-apply|reconcile-project'
  $me = $PID
  @(Get-CimInstance Win32_Process -Filter "Name='drag-lint.exe'" |
    Where-Object { $_.ProcessId -ne $me -and $_.CommandLine -match "\.exe`"?\s+($long)\b" } |
    ForEach-Object { '{0} {1}' -f $_.ProcessId, $_.CommandLine })
}

$Steps = New-Object System.Collections.Generic.List[object]
foreach ($plat in $Platforms) {
  if ($plat -eq 'd5') {
    # library-D5 is not a manifest section (the Library section excludes Delphi5): index the source root into its own DB.
    $Steps.Add([pscustomobject]@{ Name = 'library-d5'; Phase = 'libraries'; Platform = 'd5'
      Args = @('index', $D5Root, '--db', $D5Db, '--target-compiler', '5', '--library-db', 'none')
      Proc = $null; Exit = $null; Started = $null; Ended = $null; Total = 0; Jobs = 1 })
    continue
  }
  $Steps.Add([pscustomobject]@{ Name = "library-$plat"; Phase = 'libraries'; Platform = $plat
    Args = @('index', '--all', '--only', 'Library', '--platform', $plat, '--jobs', '1', '--rule-cache-warm', 'off')
    Proc = $null; Exit = $null; Started = $null; Ended = $null; Total = 0; Jobs = 1 })
}

if ($ProjectsCsv -eq '' -and -not (Test-Path $Engine)) { throw "engine not found: $Engine" }
if ($ProjectsCsv -eq '') {
  $manifest = Join-Path (Split-Path $Engine -Parent) 'drag-lint.json'
  $j = Get-Content $manifest -Raw | ConvertFrom-Json
  $ProjectsCsv = (@($j.indexes.sections | Where-Object { $_.name -ne 'Library' } | ForEach-Object { $_.name })) -join ','
}
$ProjectCount = @($ProjectsCsv -split ',').Count
# 1.71 A3: the jobs default follows the machine. 16 children + 2 libraries stayed far under 64 GB (v170 run 2).
if ($Cores -le 0) { $Cores = [Environment]::ProcessorCount }
if ($ProjectJobs -le 0) { $ProjectJobs = [Math]::Max(1, [Math]::Min($ProjectCount, $Cores - 2)) }
$Steps.Add([pscustomobject]@{ Name = 'projects'; Phase = 'projects'; Platform = ''
  Args = @('index', '--all', '--only', $ProjectsCsv, '--jobs', "$ProjectJobs", '--rule-cache-warm', 'off')
  Proc = $null; Exit = $null; Started = $null; Ended = $null; Total = $ProjectCount; Jobs = $ProjectJobs; Dep = @() })
$Steps.Add([pscustomobject]@{ Name = 'catchup'; Phase = 'catchup'; Platform = ''
  Args = @('index', '--all', '--jobs', "$ProjectJobs", '--rule-cache-warm', 'off')
  Proc = $null; Exit = $null; Started = $null; Ended = $null; Total = 0; Jobs = 1 })

# 1.71 A2: which platform's library does a section bind to? The engine takes --platform, then the
# project DB's own stamp, then the .dproj (index --help). The real manifest showed the .dproj is NOT
# a safe predictor: 12 of 32 existing project DBs are stamped with a platform other than their
# .dproj default, and the engine follows the stamp. So only a section whose project DB exists and
# carries `plat=win32|win64` in schema_meta indexer_fingerprint is grouped (by that stamp); the
# dry run's own `platform` counts too. Anything else ('' = no DB, no stamp, an engine error) waits
# for every library -- the old behaviour. Returns name -> @{Platform; How}.
function Get-SectionPlatforms([string]$Csv) {
  $map = @{}
  try {
    $raw = (& $Engine index --all --only $Csv --dry-run --json 2>$null) -join "`n"
    $dry = $raw.Substring($raw.IndexOf('{')) | ConvertFrom-Json
    foreach ($sec in @($dry.sections)) {
      $plat = ([string]$sec.platform).Trim().ToLowerInvariant(); $how = 'section platform'
      if ($plat -eq '') {
        $how = 'no stamp (no project DB, or no plat= in it)'
        $db = [string]$sec.db
        if ($db -ne '' -and (Test-Path -LiteralPath $db)) {
          try {
            $q = (& $Engine sql --db $db --query "select value from schema_meta where key='indexer_fingerprint'" --json 2>$null) -join '' | ConvertFrom-Json
            $m = [regex]::Match([string]$q.rows[0][0], '\bplat=(win32|win64)\b')    # sql --json rows are positional
            if ($m.Success) { $plat = $m.Groups[1].Value; $how = 'project DB stamp plat=' }
          } catch { $plat = '' }
        }
      }
      $map[[string]$sec.name] = [pscustomobject]@{ Platform = $plat; How = $how }
    }
  } catch { $map = @{} }
  return $map
}
if ($ShowSections) {
  $libs = @($Steps | Where-Object { $_.Phase -eq 'libraries' } | ForEach-Object { $_.Name })
  $map = Get-SectionPlatforms $ProjectsCsv
  foreach ($name in @($ProjectsCsv -split ',')) {
    $e = $map[$name]
    $plat = if ($e) { $e.Platform } else { '' }
    $group = if ($plat -ne '' -and ($libs -contains "library-$plat")) { "projects-$plat" } else { 'projects (remainder)' }
    '{0,-34} {1,-6} {2,-22} {3}' -f $name, $plat, $group, $(if ($e) { $e.How } else { 'not in the dry run' })
  }
  exit 0
}

if ($DryRun) {
  foreach ($s in $Steps) { '{0,-10} {1,-14} {2} {3}' -f $s.Phase, $s.Name, $Engine, (($s.Args | ForEach-Object { if ($_.Length -gt 60) { $_.Substring(0, 57) + '...' } else { $_ } }) -join ' ') }
  exit 0
}

if (-not (Test-Path $Engine)) { throw "engine not found: $Engine" }
[void][IO.Directory]::CreateDirectory($OutDir)

$Notes = New-Object System.Collections.Generic.List[string]
$busy = @(Get-BusyEngines)
if ($busy.Count -gt 0) {
  $msg = "$($busy.Count) other engine(s) busy at the start"
  if (-not $AllowBusy) {
    $text = @("REPARSE REFUSED $msg (-AllowBusy overrides)") + $busy
    [IO.File]::WriteAllLines($Summary, [string[]]$text)
    $text | ForEach-Object { Write-Host $_ }
    exit 3
  }
  $Notes.Add("NOT ALONE: $msg; timings are not comparable")
}

Set-Location $WorkDir   # the engine reads <WorkDir>\.drag-lint.json, as the phases below do
if ($OldCopyDir -ne '') {
  $oc = Copy-ProjectDbsOld $WorkDir $OldCopyDir
  $Notes.Add("OLD COPY: $($oc[0]) project database(s) copied to $OldCopyDir, $($oc[1]) already there kept (hidden _D-RAG folders included)")
}
foreach ($s in $Steps) {
  if ($s.Phase -eq 'libraries') { $s.Total = Get-LibraryFileCount $s.Platform }
}

if ($Fresh) {
  . (Join-Path $PSScriptRoot 'reparse-fresh-move.ps1')
  foreach ($plat in @($Platforms | Where-Object { $_ -ne 'd5' })) {
    $paths = (& $Engine resolve-dbs --platform $plat --json 2>$null) -join '' | ConvertFrom-Json
    $db = @($paths | Where-Object { $_ -match '\\library-[^\\]+\.sqlite$' }) | Select-Object -Last 1
    if (-not $db) { throw "-Fresh: no library DB path for $plat" }
    $aside = "$db.before-fresh"
    $state = Get-FreshAsideState $db $OutDir
    if ($state -eq 'leftover' -and $ResumeFresh) { Write-FreshMarker $db $OutDir; $state = 'resume' }
    if ($state -eq 'leftover') {
      # 1.69.1: a .before-fresh this -OutDir did not move belongs to an EARLIER re-parse; "resuming" it would re-parse over the live library in place.
      $text = "REPARSE REFUSED -Fresh: $aside is left over from an earlier re-parse (this -OutDir did not move it: no marker in $OutDir). Move or delete that file (it is the rollback of the earlier run), or pass -ResumeFresh if it IS this run's own and the run started before the marker existed"
      [IO.File]::WriteAllLines($Summary, [string[]]@($text))
      Write-Host $text
      exit 5
    }
    if ($state -eq 'resume') {
      # 1.70 FIXACC: the step's Total was counted on the PART-BUILT file (the files an earlier
      # start already built), but this run parses the REST -- SUMMARY said "parsed 4228/2782".
      # The rest is the old library's count less the part-built one.
      $step = $Steps | Where-Object { $_.Name -eq "library-$plat" } | Select-Object -First 1
      $asideFiles = Get-DbFileCount $aside
      if ($step -and $asideFiles -gt 0) {
        $built = $step.Total
        $step.Total = [Math]::Max(0, $asideFiles - $built)
        $Notes.Add("FRESH $plat`: resuming; the old library stays in $aside ($built of $asideFiles files already built, $($step.Total) left)")
      } else {
        $Notes.Add("FRESH $plat`: resuming; the old library stays in $aside")
      }
      continue
    }
    if (-not (Test-Path -LiteralPath $db)) { $Notes.Add("FRESH $plat`: no old library at $db (nothing to move)"); continue }
    # v158 RC-4: a held library is no longer a one-shot refusal -- Move-LibraryAside writes the
    # engine hold (obeyed by the IDE plugin and the VS Code extension), retries, then clears it.
    $mv = Move-LibraryAside -LibraryDb $db -Engine $Engine
    if ($mv.Held) { $Notes.Add("FRESH $plat`: $db was held open; the engine hold was set for the move and cleared after it") }
    if (-not $mv.Moved) {
      $text = "REPARSE REFUSED -Fresh: $db is still held open after the engine hold ($($mv.Error)). A holder that ignores ide-release (an older VS Code extension, a stray engine): drag-lint shutdown --all --wait 30, then re-run"
      [IO.File]::WriteAllLines($Summary, [string[]]@($text))
      Write-Host $text
      exit 4
    }
    Write-FreshMarker $db $OutDir
    $Notes.Add("FRESH $plat`: old library moved to $aside (kept; delete it once the new one is accepted)")
  }
}

$T0 = Get-Date

# 1.71 A3 (base P4): the projects ETA no longer assumes 4 jobs. v170 run 2 (16 jobs): the 41 sections
# summed 1183 s and the largest took 195 s, so wall = max(largest, work / jobs). -ProjectsMin wins when given.
$ProjectsMinGiven = $PSBoundParameters.ContainsKey('ProjectsMin')
$ProjectsWorkSec = 1183.0
$ProjectsLargestSec = 195.0

function Get-ProjectsEstimateSec($Step) {
  if ($ProjectsMinGiven) { return $ProjectsMin * 60 }
  $share = if ($ProjectCount -gt 0) { [Math]::Max(1, $Step.Total) / $ProjectCount } else { 1.0 }
  $jobs = [Math]::Max(1, $Step.Jobs)
  return [Math]::Max($ProjectsLargestSec, ($ProjectsWorkSec * $share) / $jobs)
}

function Start-Step($Step) {
  $log = Join-Path $OutDir "$($Step.Name).log"
  foreach ($f in @($log, "$log.err")) { if (Test-Path $f) { [IO.File]::Delete($f) } }
  $Step.Started = Get-Date
  $Step.Proc = Start-Process -FilePath $Engine -ArgumentList $Step.Args -WorkingDirectory $WorkDir -PassThru `
    -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err"
  [void]$Step.Proc.Handle   # keeps ExitCode readable after the process ended
}

# Seconds this step still needs, from its log. Finished steps need none.
function Get-StepLeft($Step) {
  if ($null -ne $Step.Exit) { return 0.0 }
  switch ($Step.Phase) {
    'libraries' {
      if ($null -eq $Step.Started) { return ($PostParseMin * 60) + ([Math]::Max(0, $Step.Total) * $SearchRowsPerFile / $SearchRowsPerSec) }
      $p = Read-LibraryProgress (Join-Path $OutDir "$($Step.Name).log")
      $el = ((Get-Date) - $Step.Started).TotalSeconds
      $files = if ($Step.Total -gt 0) { $Step.Total } else { $p.Parsed }
      $search = Get-SearchLeft $p $files
      if ($p.SearchSeen) { return [Math]::Max(60, $search) }   # only the short checkpoint follows search
      if ($p.Stage -ne '') { return [Math]::Max(60, ($PostParseMin * 60) - ($el - $Step.ParseSec)) + $search }
      if ($p.Parsed -le 0 -or $Step.Total -le 0) { return -1.0 }   # unknown yet
      return ([Math]::Max(0, $Step.Total - $p.Parsed) * $el / $p.Parsed) + ($PostParseMin * 60) + $search
    }
    'projects' {
      $est = Get-ProjectsEstimateSec $Step
      if ($null -eq $Step.Started) { return $est }
      return [Math]::Max(30, $est - ((Get-Date) - $Step.Started).TotalSeconds)
    }
    default {
      if ($null -eq $Step.Started) { return ($CatchUpMin * 60) }
      return [Math]::Max(30, ($CatchUpMin * 60) - ((Get-Date) - $Step.Started).TotalSeconds)
    }
  }
}

function Get-StepLine($Step) {
  if ($null -eq $Step.Started) { return '{0,-14} waiting' -f $Step.Name }
  $endAt = if ($null -ne $Step.Ended) { $Step.Ended } else { Get-Date }
  $el = Format-Span (($endAt - $Step.Started).TotalSeconds)
  $state = if ($null -ne $Step.Exit) { "exit=$($Step.Exit)" } else { 'running' }
  $log = Join-Path $OutDir "$($Step.Name).log"
  if ($Step.Phase -eq 'libraries') {
    $p = Read-LibraryProgress $log
    $tot = if ($Step.Total -gt 0) { "$($Step.Total)" } else { '?' }
    $parseSec = if ($Step.ParseSec -gt 0) { $Step.ParseSec } else { ($endAt - $Step.Started).TotalSeconds }
    $rate = if ($p.Parsed -gt 0) { '{0:N2} s/file' -f ($parseSec / $p.Parsed) } else { 'no rate yet' }
    $stage = if ($p.Stage -ne '') { " stage=$($p.Stage)" } else { '' }
    if ($p.Stage -eq 'search' -and $p.SearchTotal -gt 0) { $stage += " $($p.SearchDone)/$($p.SearchTotal) rows" }
    return '{0,-14} {1} {2} parsed {3}/{4} {5}{6}' -f $Step.Name, $state, $el, $p.Parsed, $tot, $rate, $stage
  }
  if ($Step.Phase -eq 'projects') {
    $done = @(Read-LogLines $log | Where-Object { $_ -match '^=== .* files=\d+' }).Count
    return '{0,-14} {1} {2} sections {3}/{4}' -f $Step.Name, $state, $el, $done, $Step.Total
  }
  return '{0,-14} {1} {2}' -f $Step.Name, $state, $el
}

function Write-Summary([string]$Phase, [string]$Tail) {
  $left = 0.0; $unknown = $false
  $libLeft = 0.0
  $libByName = @{}
  foreach ($s in $Steps) {
    if ($s.Phase -ne 'libraries') { continue }
    $l = Get-StepLeft $s
    if ($l -lt 0) { $unknown = $true; $l = 0.0 }
    $libByName[$s.Name] = $l
    $libLeft = [Math]::Max($libLeft, $l)
  }
  # A project group ends at (its library's remaining time) + (its own time); the groups run side by side.
  $projEnd = 0.0
  foreach ($s in $Steps) {
    if ($s.Phase -ne 'projects') { continue }
    $l = Get-StepLeft $s
    $dep = 0.0
    if ($null -eq $s.Started) {
      $dep = if ($s.Dep.Count -eq 0) { $libLeft } else { ($s.Dep | ForEach-Object { if ($libByName.ContainsKey($_)) { $libByName[$_] } else { 0.0 } } | Measure-Object -Maximum).Maximum }
    }
    $projEnd = [Math]::Max($projEnd, $dep + $l)
  }
  foreach ($s in $Steps) {
    if ($s.Phase -ne 'catchup') { continue }
    $l = Get-StepLeft $s
    if ($l -ge 0) { $left += $l }
  }
  $left += [Math]::Max($libLeft, $projEnd)
  $elapsed = Format-Span ((Get-Date) - $T0).TotalSeconds
  $eta = if ($unknown) { 'eta=unknown (no rate yet)' }
         elseif ($Phase -in 'done', 'failed') { 'eta=-' }
         else { 'eta={0:yyyy-MM-ddTHH:mm} (left {1})' -f (Get-Date).AddSeconds($left), (Format-Span $left) }
  $lines = New-Object System.Collections.Generic.List[string]
  $lines.Add("REPARSE phase=$Phase elapsed=$elapsed $eta | updated $(Get-Date -Format s)")
  $lines.Add("started $($T0.ToString('s'))  engine $Engine")
  foreach ($n in $Notes) { $lines.Add($n) }
  foreach ($s in $Steps) { $lines.Add((Get-StepLine $s)) }
  if ($Tail -ne '') { $lines.Add($Tail) }
  # Whole-file replace: a reader never sees half a summary.
  $tmp = "$Summary.tmp"
  [IO.File]::WriteAllLines($tmp, [string[]]$lines)
  # A reader that has SUMMARY.txt open blocks the copy. That must not end an hours-long re-parse: try again
  # (the closing summary for 30 s, any other for 1 s), then go on; the next rewrite replaces the old text.
  $tries = if ($Tail -ne '') { 300 } else { 10 }
  for ($i = 1; $i -le $tries; $i++) {
    try { [IO.File]::Copy($tmp, $Summary, $true); break }
    catch [IO.IOException] {
      if ($i -eq $tries) { Write-Host "NOTE: SUMMARY.txt is in use, not rewritten (phase=$Phase): $($_.Exception.Message)" }
      else { Start-Sleep -Milliseconds 100 }
    }
  }
  [IO.File]::Delete($tmp)
}

# Splits the single 'projects' step into one step per library platform plus a remainder
# ('projects') that waits for every library. Returns nothing; edits $Steps in place.
function Split-ProjectSteps {
  $proj = @($Steps | Where-Object { $_.Name -eq 'projects' })[0]
  $libNames = @($Steps | Where-Object { $_.Phase -eq 'libraries' } | ForEach-Object { $_.Name })
  $map = Get-SectionPlatforms $ProjectsCsv
  $groups = @{}; $rest = New-Object System.Collections.Generic.List[string]
  foreach ($name in @($ProjectsCsv -split ',')) {
    $plat = if ($map.ContainsKey($name)) { $map[$name].Platform } else { '' }
    if ($plat -ne '' -and ($libNames -contains "library-$plat")) {
      if (-not $groups.ContainsKey($plat)) { $groups[$plat] = New-Object System.Collections.Generic.List[string] }
      $groups[$plat].Add($name)
    } else { $rest.Add($name) }
  }
  if ($groups.Count -eq 0) {
    # Nothing says which library the projects need: they wait for every one (an empty Dep let them start after the first).
    if ($proj) { $proj.Dep = $libNames }
    return
  }
  foreach ($plat in @($groups.Keys | Sort-Object)) {
    $names = $groups[$plat]
    $jobs = [Math]::Max(1, [Math]::Min($names.Count, [int][Math]::Floor($ProjectJobs * $names.Count / $ProjectCount)))
    $Steps.Insert($Steps.IndexOf($proj), [pscustomobject]@{ Name = "projects-$plat"; Phase = 'projects'; Platform = $plat
      Args = @('index', '--all', '--only', ($names -join ','), '--jobs', "$jobs", '--rule-cache-warm', 'off')
      Proc = $null; Exit = $null; Started = $null; Ended = $null; Total = $names.Count; Jobs = $jobs; Dep = @("library-$plat") })
  }
  if ($rest.Count -eq 0) { [void]$Steps.Remove($proj) }
  else {
    $proj.Args = @('index', '--all', '--only', ($rest -join ','), '--jobs', "$([Math]::Max(1, [Math]::Min($rest.Count, $ProjectJobs)))", '--rule-cache-warm', 'off')
    $proj.Total = $rest.Count; $proj.Jobs = [Math]::Max(1, [Math]::Min($rest.Count, $ProjectJobs)); $proj.Dep = $libNames
  }
  $Notes.Add("PROJECTS by library: " + ((@($Steps | Where-Object { $_.Phase -eq 'projects' } | ForEach-Object { "$($_.Name)=$($_.Total)" })) -join ', ') + " (a group starts when its library closes)")
}

# One scheduler for the three phases. A step starts when every step it depends on has ended
# with exit 0 (libraries: none; project groups: their library; catch-up: everything). A failed
# step starts nothing further; steps already running finish. Returns the failed names.
function Invoke-Steps {
  $lastSummary = [datetime]::MinValue
  $failed = New-Object System.Collections.Generic.List[string]
  while ($true) {
    $changed = $false
    foreach ($s in $Steps) {
      if ($null -ne $s.Exit -or $null -eq $s.Started) { continue }
      if ($s.Proc.HasExited) {
        $s.Proc.WaitForExit()
        $s.Exit = $s.Proc.ExitCode
        $s.Ended = Get-Date
        $changed = $true
        if ($s.Exit -ne 0) { $failed.Add("$($s.Name)=$($s.Exit)") }
        continue
      }
      if ($s.Phase -eq 'libraries' -and $s.ParseSec -eq 0) {
        $p = Read-LibraryProgress (Join-Path $OutDir "$($s.Name).log")
        if ($p.Stage -ne '') { $s.ParseSec = ((Get-Date) - $s.Started).TotalSeconds }
      }
    }
    if ($failed.Count -eq 0) {
      foreach ($s in $Steps) {
        if ($null -ne $s.Started) { continue }
        $deps = switch ($s.Phase) {
          'libraries' { @() }
          'projects' { @($s.Dep) }
          default { @($Steps | Where-Object { $_.Name -ne $s.Name } | ForEach-Object { $_.Name }) }
        }
        $ready = $true
        foreach ($d in $deps) {
          $ds = @($Steps | Where-Object { $_.Name -eq $d })[0]
          if ($null -eq $ds -or $null -eq $ds.Exit) { $ready = $false; break }
        }
        if ($ready -and $s.Phase -eq 'libraries') { Start-Step $s; $changed = $true }
        elseif ($ready) {
          # The job budget (A3): every running child counts; start only while under the cap.
          $used = 0
          foreach ($r in $Steps) { if ($null -ne $r.Started -and $null -eq $r.Exit) { $used += $r.Jobs } }
          $cap = $ProjectJobs
          if ($used -ge $cap) { continue }
          $jobs = [Math]::Max(1, [Math]::Min([Math]::Max(1, $s.Total), $cap - $used))
          if ($s.Phase -eq 'catchup') { $jobs = [Math]::Max(1, $cap - $used) }
          $ji = [Array]::IndexOf($s.Args, '--jobs')
          if ($ji -ge 0) { $s.Args[$ji + 1] = "$jobs" }
          $s.Jobs = $jobs
          Start-Step $s; $changed = $true
        }
      }
    }
    $running = @($Steps | Where-Object { $null -ne $_.Started -and $null -eq $_.Exit }).Count
    $waiting = @($Steps | Where-Object { $null -eq $_.Started }).Count
    $phase = if (@($Steps | Where-Object { $_.Phase -eq 'libraries' -and $null -eq $_.Exit }).Count -gt 0) { 'libraries' }
             elseif (@($Steps | Where-Object { $_.Phase -eq 'projects' -and $null -eq $_.Exit }).Count -gt 0) { 'projects' }
             else { 'catchup' }
    if ($changed -or $running -eq 0 -or ((Get-Date) - $lastSummary).TotalSeconds -ge $SummarySec) {
      Write-Summary $phase ''
      $lastSummary = Get-Date
    }
    if ($running -eq 0 -and ($failed.Count -gt 0 -or $waiting -eq 0)) { break }
    Start-Sleep -Seconds $PollSec
  }
  return @($failed)
}

foreach ($s in $Steps) { $s | Add-Member -NotePropertyName ParseSec -NotePropertyValue 0.0 }
Split-ProjectSteps

$failed = @(Invoke-Steps)
if ($failed.Count -gt 0) {
  Write-Summary 'failed' "REPARSE FAILED: $($failed -join ', ') (per-file resume: fix, then re-run with the same -OutDir)"
  Write-Host "REPARSE FAILED: $($failed -join ', ')"
  exit 1
}
try {
  $old = (Get-LibraryBackupPlan (Get-LibraryDir)).Delete
  if ($old.Count -gt 0) { $Notes.Add(('BACKUPS {0} older library backup file(s), {1:N1} GB: after a green release check run -PruneBackups -ReleaseCheck <report>' -f $old.Count, (($old | Measure-Object Length -Sum).Sum / 1GB))) }
} catch { $Notes.Add("BACKUPS not looked at: $($_.Exception.Message)") }   # the re-parse is done, whatever this says
Write-Summary 'done' 'REPARSE DONE'
Write-Host 'REPARSE DONE'
exit 0