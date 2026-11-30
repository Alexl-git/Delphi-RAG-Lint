<#
  run_doc_fact_line_length_guard.ps1 -- the doc engine never writes a fact line
  the compiler rejects, and a stored one that is too long is drift (1.20.5,
  Task 3).

  WHY. dcc 37.0 rejects a source line with F2069 "Line too long (more than 1023
  characters)". MEASURED 2026-09-30 (dcc64 37.0, comment and code lines alike):
  a 1020-character line compiled at every file offset sampled; longer lines
  compiled at SOME offsets and failed at others (a 4056-character line compiled
  near the start of a file, a 1021-character one failed elsewhere). The
  mechanism is not settled -- a "4 KB block, compiles to the block end" model
  was contradicted at offsets 4096 and 8192. So a line over 1020 characters is
  a build that can break when an edit ABOVE it moves it. The
  inbound lists of a reconciliation block are uncapped by design, so they grow
  past that. Owner ruling 2026-09-29: break such a line at entry boundaries,
  ONLY when it is over DOC_FACT_MAX_COLS (1000); a line within it is written
  byte-identical to before.

  ARMS
    E1  a `dl:shared ProjA, ProjB` Shared.pas with `procedure Target;` and a
        caller unit of 200 routines C001..C200, each calling Target, in one
        .dpr. index + document --apply -> every line of Shared.pas <= 1000,
        and the folded `Called from:` list holds 200 entries (POSITIVE
        CONTROL: a capped or empty render would pass the length check).
    E2  the fixture compiles with dcc64 into a private dir: BUILD_EXITCODE=0,
        no F2069, no Error/Fatal.
    E4  fixed point: after a reindex a second document --apply leaves the file
        hash unchanged. (Run before E3, which rewrites the file.)
    E3  REVIEW FOCUS 1 -- a stored line ALREADY over the limit (written by
        1.20.4 or earlier). E1's wrapped `Called from:` range is replaced by
        ONE physical line with the same content; drift compares
        whitespace-collapsed text, so without the length rule it would call
        the block current and never rewrite it. lint --rule doc-engine-refresh reports
        it; --fix --fix-rule doc-drift --apply rewrites it so every line
        <= 1000; a second lint reports 0.
    E3b the boundary, width only: line 1 padded with blanks (collapsed away by
        the content compare) to exactly 1000 is current, to 1001 is drift.
    E3c the width is measured at the renderer's indent: `type TC = class end;`
        (name at column 6, line indent 0) used by 200 routines, sized so a
        wrapped line lands in 996..1000. document --apply -> lint --rule
        doc-drift reports 0, and a second document --apply is a no-op.
    E5 every tracked *.pas / *.dpr / *.inc under src\ and tests\ has no line
        over 1020 characters (the measured position-independent limit).

  Explicit --db everywhere; nothing touches a real project database.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-fact-line-length-$PID",
  [string]$RsVars  = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ownWorkDir = -not $PSBoundParameters.ContainsKey('WorkDir')
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe  = (Resolve-Path $Exe).Path
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path

$dllSrc = "$repo\third_party\dll-win64"
if (Test-Path $dllSrc) {
  Get-ChildItem "$dllSrc\*.dll" | ForEach-Object {
    $dst = Join-Path (Split-Path $Exe) $_.Name
    if (-not (Test-Path $dst)) { Copy-Item $_.FullName $dst }
  }
}

# The limits this guard holds. FACT_MAX mirrors DOC_FACT_MAX_COLS in
# DRagLint.Doc.Regions; DCC_SAFE is the measured position-independent limit.
$FACT_MAX = 1000
$DCC_SAFE = 1020
$CALLERS  = 200

if (Test-Path $WorkDir) { Remove-Item -Recurse -Force -LiteralPath $WorkDir }
New-Item -ItemType Directory $WorkDir | Out-Null
$db     = Join-Path $WorkDir 'e.sqlite'
$shared = Join-Path $WorkDir 'Shared.pas'
$dpr    = Join-Path $WorkDir 'E.dpr'

function Write-Ascii([string]$Path, [string]$Text) {
  $norm = $Text -replace "`r`n", "`n" -replace "`n", "`r`n"
  [System.IO.File]::WriteAllText($Path, $norm, [System.Text.Encoding]::ASCII)
}
function Run([string[]]$xs) { $o = & { $ErrorActionPreference = 'Continue'; & $Exe @xs 2>&1 | ForEach-Object { "$_" } } | Out-String; [pscustomobject]@{ Out = $o; Code = $LASTEXITCODE } }
# stdout only: lint --json is a bare JSON array there, and its notes go to stderr.
function RunJson([string[]]$xs) { (& { $ErrorActionPreference = 'Continue'; & $Exe @xs 2>$null } | Out-String) }
function LastLine([string]$s) { ($s.Trim() -split "`n" | Select-Object -Last 1) }
function MaxLineLen([string]$Path) {
  $m = 0; foreach ($l in [IO.File]::ReadAllLines($Path)) { if ($l.Length -gt $m) { $m = $l.Length } }; return $m
}
# The physical range [first, last] of the `Called from:` fact in $Lines.
function CalledFromRange([string[]]$Lines) {
  $f = -1
  for ($i = 0; $i -lt $Lines.Count; $i++) { if ($Lines[$i] -match '<para>Called from:') { $f = $i; break } }
  if ($f -lt 0) { return @(-1, -1) }
  for ($j = $f; $j -lt $Lines.Count; $j++) { if ($Lines[$j] -match '</para>') { return @($f, $j) } }
  return @($f, -1)
}
# The LOGICAL `Called from:` fact: its physical lines, prefix stripped, joined by one blank.
function CalledFromLogical([string[]]$Lines) {
  $r = @(CalledFromRange $Lines)
  if ($r[1] -lt 0) { return '' }
  $parts = @($Lines[$r[0]])
  for ($k = $r[0] + 1; $k -le $r[1]; $k++) { $parts += ($Lines[$k] -replace '^\s*///\s?', '') }
  return ($parts -join ' ')
}
function EntryCount([string]$Logical) {
  if ($Logical -notmatch 'Called from: (.*?)</para>') { return 0 }
  return @($Matches[1] -split ', ' | Where-Object { $_.Trim() -ne '' }).Count
}
# 1.61 DOCDRIFT: a stale managed facts block is reported as doc-engine-refresh (split out of doc-drift).
function DriftFindings([string]$Json) {
  try { return ,@(ConvertFrom-Json $Json | ForEach-Object { $_ } | Where-Object { $_.rule -eq 'doc-engine-refresh' }) } catch { return $null }
}

# --- fixture ------------------------------------------------------------------
Write-Ascii $shared @'
unit Shared;   // dl:shared ProjA, ProjB

interface

procedure Target;

implementation

procedure Target;
begin
end;

end.
'@
$decls = (1..$CALLERS | ForEach-Object { 'procedure C{0:D3};' -f $_ }) -join "`n"
$impls = (1..$CALLERS | ForEach-Object { 'procedure C{0:D3}; begin Target; end;' -f $_ }) -join "`n"
Write-Ascii (Join-Path $WorkDir 'Caller.pas') "unit Caller;`n`ninterface`n`n$decls`n`nimplementation`n`nuses Shared;`n`n$impls`n`nend.`n"
Write-Ascii $dpr "program E;`n`n{`$APPTYPE CONSOLE}`n`nuses Shared in 'Shared.pas', Caller in 'Caller.pas';`n`nbegin`nend.`n"

Write-Host 'fact line length' -ForegroundColor Cyan

# ------------------------------------------------------------------ E1 --------
$r = Run @('index', '--project', $dpr, '--db', $db)
Check 'setup: fixture indexed' (($r.Code -eq 0) -and (Test-Path $db)) (LastLine $r.Out)
$r = Run @('document', '--unit', $shared, '--db', $db, '--apply', '--no-backup')
Check 'E1: document --apply ran' ($r.Code -eq 0) (LastLine $r.Out)
$lines = [IO.File]::ReadAllLines($shared)
$logical = CalledFromLogical $lines
$n = EntryCount $logical
Check "E1: POSITIVE CONTROL -- the folded Called from list holds $CALLERS entries" ($n -eq $CALLERS) "$n entries"
Check "E1: POSITIVE CONTROL -- the logical list is longer than $DCC_SAFE characters" ($logical.Length -gt $DCC_SAFE) "$($logical.Length) chars"
Check "E1: every line of Shared.pas is <= $FACT_MAX characters" ((MaxLineLen $shared) -le $FACT_MAX) "max $(MaxLineLen $shared)"
$rg = @(CalledFromRange $lines)
Check 'E1: the list is written over more than one line' (($rg[1] -gt $rg[0]) -and ($rg[0] -ge 0)) "lines $($rg[0])..$($rg[1])"

# ------------------------------------------------------------------ E2 --------
$bat = Join-Path $WorkDir 'compile.bat'
$log = Join-Path $WorkDir 'compile.log'
New-Item -ItemType Directory (Join-Path $WorkDir 'bin'), (Join-Path $WorkDir 'dcu') | Out-Null
$batLines = @(
  '@echo off'
  "call `"$RsVars`""
  "cd /d `"$WorkDir`""
  "dcc64 -Q -E`"$WorkDir\bin`" -NU`"$WorkDir\dcu`" E.dpr"
  'echo BUILD_EXITCODE=%ERRORLEVEL%'
)
[IO.File]::WriteAllText($bat, ($batLines -join "`r`n"), [Text.Encoding]::ASCII)
Start-Process cmd.exe -ArgumentList '/c', "`"$bat`"" -RedirectStandardOutput $log -RedirectStandardError "$log.err" -NoNewWindow -Wait | Out-Null
$cl = Get-Content $log -Raw -ErrorAction SilentlyContinue
$errLines = @(($cl -split "`r?`n") | Where-Object { $_ -match 'F2069|Error|Fatal' })
Check 'E2: the documented fixture compiles (dcc64)' (($cl -match 'BUILD_EXITCODE=0') -and ($errLines.Count -eq 0)) ($errLines -join ' | ')

# ------------------------------------------------------------------ E4 --------
$null = Run @('index', '--project', $dpr, '--db', $db)
$h = (Get-FileHash $shared).Hash
$r = Run @('document', '--unit', $shared, '--db', $db, '--apply', '--no-backup')
Check 'E4: a second document --apply is a no-op' ((Get-FileHash $shared).Hash -eq $h) (LastLine $r.Out)

# ------------------------------------------------------------------ E3 --------
# The shape 1.20.4 wrote: the same content, one physical line.
$lines = [IO.File]::ReadAllLines($shared)
$rg = @(CalledFromRange $lines)
if ($rg[1] -gt $rg[0]) {
  $one  = CalledFromLogical $lines
  $long = @()
  if ($rg[0] -gt 0) { $long += $lines[0..($rg[0] - 1)] }
  $long += $one
  if ($rg[1] -lt $lines.Count - 1) { $long += $lines[($rg[1] + 1)..($lines.Count - 1)] }
  Write-Ascii $shared (($long -join "`n") + "`n")
}
Check "E3: setup -- the stored list is ONE line over $DCC_SAFE characters" ((MaxLineLen $shared) -gt $DCC_SAFE) "max $(MaxLineLen $shared)"
$null = Run @('index', '--project', $dpr, '--db', $db)
$fs = DriftFindings (RunJson @('lint', $shared, '--db', $db, '--rule', 'doc-engine-refresh', '--project-rules', '--json'))
Check 'E3: lint --rule doc-engine-refresh reports the over-long stored line' (($null -ne $fs) -and ($fs.Count -ge 1)) ("{0} finding(s): {1}" -f @($fs).Count, ((@($fs) | ForEach-Object { $_.message }) -join ' | '))
# 1.52 BK-GATE B23 (owner ruling 2026-11-18): lint/lint-all --fix --apply --db on a unit no project builds is REFUSED (no-project); this fixture is a loose dir index, so it opts out with --no-compile-gate.
$r = Run @('lint', '--file', $shared, '--db', $db, '--project-rules', '--fix', '--fix-rule', 'doc-engine-refresh', '--apply', '--no-compile-gate', '--no-backup')
Check "E3: --fix rewrites it so every line is <= $FACT_MAX" ((MaxLineLen $shared) -le $FACT_MAX) "max $(MaxLineLen $shared); $(LastLine $r.Out)"
Check "E3: the rewritten list still holds $CALLERS entries" ((EntryCount (CalledFromLogical ([IO.File]::ReadAllLines($shared)))) -eq $CALLERS) ''
$null = Run @('index', '--project', $dpr, '--db', $db)
$fs = DriftFindings (RunJson @('lint', $shared, '--db', $db, '--rule', 'doc-engine-refresh', '--project-rules', '--json'))
Check 'E3: a second lint --rule doc-engine-refresh reports 0' (($null -ne $fs) -and ($fs.Count -eq 0)) ("{0} finding(s)" -f @($fs).Count)

# ----------------------------------------------------------------- E3b -------
# The boundary, width only: blanks padded after the first ', ' of line 1 are
# collapsed away by the content compare, so only the physical width differs.
# Exactly DOC_FACT_MAX_COLS is current; one more character is drift.
function PadLine1([int]$Width) {
  $ls = [IO.File]::ReadAllLines($shared)
  $rg = @(CalledFromRange $ls)
  $l1 = $ls[$rg[0]] -replace ',\s+', ', '
  $at = $l1.IndexOf(', ') + 2
  $ls[$rg[0]] = $l1.Substring(0, $at) + (' ' * ($Width - $l1.Length)) + $l1.Substring($at)
  Write-Ascii $shared (($ls -join "`n") + "`n")
  $null = Run @('index', '--project', $dpr, '--db', $db)
  return $ls[$rg[0]].Length
}
$w  = PadLine1 $FACT_MAX
$fs = DriftFindings (RunJson @('lint', $shared, '--db', $db, '--rule', 'doc-engine-refresh', '--project-rules', '--json'))
Check "E3b: a stored line of exactly $FACT_MAX characters is current" (($w -eq $FACT_MAX) -and ($null -ne $fs) -and ($fs.Count -eq 0)) "width $w, $(@($fs).Count) finding(s)"
$w  = PadLine1 ($FACT_MAX + 1)
$fs = DriftFindings (RunJson @('lint', $shared, '--db', $db, '--rule', 'doc-engine-refresh', '--project-rules', '--json'))
Check "E3b: a stored line of $($FACT_MAX + 1) characters is drift" (($w -eq $FACT_MAX + 1) -and ($null -ne $fs) -and ($fs.Count -eq 1)) "width $w, $(@($fs).Count) finding(s)"

# ----------------------------------------------------------------- E3c -------
# The width check measures at the RENDERER's indent (the declaration LINE's
# leading whitespace), not at the symbol's column. `type TC = class end;` has
# its name at column 6 and an indent of 0; measuring at the column over-counts
# by 5, so a wrapped line of 996..1000 read as drift that nothing could clear.
# Entry names are sized so line 1 of the `Used by:` list lands at 998.
$db3c     = Join-Path $WorkDir 'e3c.sqlite'
$shared3c = Join-Path $WorkDir 'S2.pas'
$dpr3c    = Join-Path $WorkDir 'E2.dpr'
Write-Ascii $shared3c "unit S2;   // dl:shared ProjA, ProjB`n`ninterface`n`ntype TC = class end;`n`nimplementation`n`nend.`n"
$decls = (1..$CALLERS | ForEach-Object { 'procedure Pqqqqqqq{0:D3};' -f $_ }) -join "`n"
$impls = (1..$CALLERS | ForEach-Object { 'procedure Pqqqqqqq{0:D3}; var L: TC; begin L:= nil; L.Free; end;' -f $_ }) -join "`n"
Write-Ascii (Join-Path $WorkDir 'Caller2.pas') "unit Caller2;`n`ninterface`n`n$decls`n`nimplementation`n`nuses S2;`n`n$impls`n`nend.`n"
Write-Ascii $dpr3c "program E2;`n`n{`$APPTYPE CONSOLE}`n`nuses S2 in 'S2.pas', Caller2 in 'Caller2.pas';`n`nbegin`nend.`n"
$null = Run @('index', '--project', $dpr3c, '--db', $db3c)
$r = Run @('document', '--unit', $shared3c, '--db', $db3c, '--apply', '--no-backup')
$m3c = MaxLineLen $shared3c
Check 'E3c: POSITIVE CONTROL -- a wrapped line lands in 996..1000' (($m3c -ge ($FACT_MAX - 4)) -and ($m3c -le $FACT_MAX)) "max $m3c; $(LastLine $r.Out)"
$null = Run @('index', '--project', $dpr3c, '--db', $db3c)
$fs = DriftFindings (RunJson @('lint', $shared3c, '--db', $db3c, '--rule', 'doc-engine-refresh', '--project-rules', '--json'))
Check 'E3c: a line within the limit under an unindented one-line type is not drift' (($null -ne $fs) -and ($fs.Count -eq 0)) ("{0} finding(s): {1}" -f @($fs).Count, ((@($fs) | ForEach-Object { $_.message }) -join ' | '))
$h = (Get-FileHash $shared3c).Hash
$r = Run @('document', '--unit', $shared3c, '--db', $db3c, '--apply', '--no-backup')
Check 'E3c: a second document --apply is a no-op' ((Get-FileHash $shared3c).Hash -eq $h) (LastLine $r.Out)
# ------------------------------------------------------------------ E5 --------
# Tracked sources only (git ls-files): scratch and build output are not the
# product. A fixture that is long ON PURPOSE is excluded BY NAME here, with its reason.
# line-too-long/doc_lines*.pas (B-DOC, 1.37.0): the `///` line-too-long fixer's input and
# expected output -- over-long doc lines are the point, and the fixtures are only lint --fix
# inputs, never compiled.
$exclude = @('tests/autofix/fixtures/line-too-long/doc_lines.pas',
  'tests/autofix/fixtures/line-too-long/doc_lines.fixed.pas')
$tracked = @(git -C $repo ls-files -- 'src/*.pas' 'src/*.dpr' 'src/*.inc' 'tests/*.pas' 'tests/*.dpr' 'tests/*.inc')
$over = @()
foreach ($f in $tracked) {
  if ($exclude -contains $f) { continue }
  $i = 0
  foreach ($l in [IO.File]::ReadAllLines((Join-Path $repo $f))) {
    $i++
    if ($l.Length -gt $DCC_SAFE) { $over += ('{0}:{1} ({2} chars)' -f $f, $i, $l.Length) }
  }
}
Check "E5: POSITIVE CONTROL -- the tree scan saw the tracked sources" ($tracked.Count -gt 100) "$($tracked.Count) files"
Check "E5: no tracked source line is over $DCC_SAFE characters" ($over.Count -eq 0) ($over -join ' | ')

Write-Host ''
if ($script:Failed) { Write-Host 'run_doc_fact_line_length_guard: FAILED' -ForegroundColor Red; exit 1 }
Write-Host 'run_doc_fact_line_length_guard: OK' -ForegroundColor Green
exit 0
} finally {
  if ($ownWorkDir -and (Test-Path -LiteralPath $WorkDir)) { Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue }
}
