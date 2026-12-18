# Acceptance runner for lane CH2b (1.66): `ask findings-map`, a treemap of lint findings per unit.
#
# Usage: run_v166_CH2b_findings_map.ps1 -Exe <drag-lint.exe> [-ExpectRed] [-Scratch <dir>]
#   -ExpectRed : the engine is the BASE engine; the question must be refused as "unknown question".
#
# Fixture tests\fixtures\v166\CH2b\findings (FMBusy 27 lines, FMBig 43, FMClean 17) indexed under -Scratch;
# findings documents tests\fixtures\v166\CH2b\findings-json\now.json / old.json (lint-all --json shape, paths
# under C:\moved\ so the unit is matched by file name; one finding in Outside.pas, a file the index lacks).
# GREEN assertions:
#   density mode (--target now.json): FMBusy 6 findings (1 error, 3 warnings, 2 hints) red, FMBig 1 orange,
#     FMClean 0 green; meta Units=3 WithFindings=2 Findings=7 OutsideIndex=1 Mode=density Hidden=0;
#   severity mode (--mode severity): FMBusy red (error), FMBig yellow (info), FMClean green;
#   delta mode (--to old.json): FMBusy new 2 fixed 0 (red), FMClean new 0 fixed 1 (green), FMBig unchanged (grey);
#     meta NewFindings=2 FixedFindings=1 UnitsWithNew=1;
#   project mode (--target project): the engine runs lint-all itself; every unit's count equals the count of the
#     runner's own `lint-all --db <db> --json` run with the same engine.
#   POSITIVE CONTROLS:
#     PC-1 the table comparer REJECTS the real table with FMBig's count changed;
#     PC-2 --cap 1 draws FMBusy only, Hidden=2, the csv still lists 3;
#     PC-3 a findings file that does not exist is refused (exit non-zero, "cannot read");
#     PC-4 --mode bogus is refused (exit non-zero, "--mode");
#     PC-5 a findings document that is not a lint-all array is refused ("not a lint-all --json");
#     PC-6 the delta comparer REJECTS FMClean fixed=0.
param(
  [Parameter(Mandatory)][string]$Exe,
  [switch]$ExpectRed,
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Scratch) { $Scratch = Join-Path $env:TEMP "ch2b-fm-$PID" }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$fail = 0; $pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS  $name" } else { $script:fail++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}
function Run-Engine([string[]]$a) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  [pscustomobject]@{ Code = $LASTEXITCODE; Text = $out }
}
function Ask([string]$db, [string]$out, [string]$target, [string[]]$extra = @()) {
  Run-Engine (@('ask', 'findings-map', '--target', $target, '--db', $db, '--plain', '--out-root', $out) + $extra)
}
function Newest([string]$out, [string]$filter) {
  Get-ChildItem $out -Recurse -Filter $filter -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
}
function Meta-Of([string]$out) {
  $m = Newest $out 'meta.json'
  if (-not $m) { return $null }
  (Get-Content $m.FullName -Raw | ConvertFrom-Json | ForEach-Object { $_ }).emitter
}
function Read-Csv([string]$out) {
  $c = Newest $out 'findings_map.csv'
  if (-not $c) { return @() }
  @(Import-Csv $c.FullName)
}
# unit -> "<column>" for the named csv columns
function Table([object[]]$rows, [string[]]$cols) {
  $h = @{}
  foreach ($row in $rows) { $h[$row.unit] = (($cols | ForEach-Object { $row.$_ }) -join '/') }
  $h
}
function Same([hashtable]$got, [hashtable]$exp) {
  if ($got.Count -ne $exp.Count) { return $false }
  foreach ($k in $exp.Keys) { if (-not $got.ContainsKey($k) -or $got[$k] -ne $exp[$k]) { return $false } }
  $true
}
function Show($h) { (($h.Keys | Sort-Object | ForEach-Object { "$_=$($h[$_])" }) -join ' ') }

$fx = Join-Path $repo 'tests\fixtures\v166\CH2b\findings'
$js = Join-Path $repo 'tests\fixtures\v166\CH2b\findings-json'
$db = Join-Path $Scratch 'fm.sqlite'
if (Test-Path $db) { [IO.File]::Delete($db) }
$ix = Run-Engine @('index', $fx, '--db', $db)
if ($ix.Code -ne 0) { throw "index failed: $($ix.Text)" }
$now = Join-Path $js 'now.json'
$old = Join-Path $js 'old.json'

if ($ExpectRed) {
  $r = Ask $db (Join-Path $Scratch 'red') $now
  Check 'RED findings-map refused as unknown question' (($r.Code -ne 0) -and ($r.Text -match 'unknown question')) "exit=$($r.Code) $($r.Text)"
  Write-Host "RED: $pass pass, $fail fail"; exit $(if ($fail) { 1 } else { 0 })
}

# density
$o1 = Join-Path $Scratch 'd1'
$r = Ask $db $o1 $now
Check 'findings-map (density) exits 0' ($r.Code -eq 0) $r.Text
$rows = Read-Csv $o1
$want = @{ FMBusy = '6/1/3/0/2/red'; FMBig = '1/0/0/1/0/orange'; FMClean = '0/0/0/0/0/green' }
$got = Table $rows @('findings', 'errors', 'warnings', 'infos', 'hints', 'band')
Check 'density table pinned (count/errors/warnings/infos/hints/band)' (Same $got $want) (Show $got)
$e = Meta-Of $o1
Check 'density meta: Units=3 WithFindings=2 Findings=7 OutsideIndex=1 Mode=density Hidden=0' ($e -and $e.Units -eq 3 -and
  $e.WithFindings -eq 2 -and $e.Findings -eq 7 -and $e.OutsideIndex -eq 1 -and $e.Mode -eq 'density' -and $e.Hidden -eq 0) ($e | ConvertTo-Json -Compress)
$dotFile = Newest $o1 '*.dot'
$dot = if ($dotFile) { Get-Content $dotFile.FullName -Raw } else { '' }
Check 'dot: FMBusy tile red (#F4B6BC), FMBig orange (#FBD9B5), FMClean green (#E2F1EF)' (
  ($dot -match 'label="FMBusy\\n[^"]*", fillcolor="#F4B6BC"') -and ($dot -match 'label="FMBig\\n[^"]*", fillcolor="#FBD9B5"') -and
  ($dot -match 'label="FMClean\\n[^"]*", fillcolor="#E2F1EF"'))
Check 'dot: tooltip names the top rule of FMBusy (empty-except x2)' ($dot -match 'empty-except x2')
Check 'dot: the note names the finding outside the index' ($dot -match '1 finding\(s\) in files this index does not hold')
Check 'every tile is clickable' ($e -and $e.AllClickable -eq $true) ($e | ConvertTo-Json -Compress)
# PC-1
$bad = @{} + $want; $bad.FMBig = '2/0/0/2/0/orange'
Check 'PC-1 the table comparer rejects FMBig changed' (-not (Same $got $bad))

# severity
$o2 = Join-Path $Scratch 'd2'
$r = Ask $db $o2 $now @('--mode', 'severity')
$got2 = Table (Read-Csv $o2) @('worst', 'band')
$want2 = @{ FMBusy = 'error/red'; FMBig = 'info/yellow'; FMClean = '/green' }
Check 'severity mode: FMBusy error red, FMBig info yellow, FMClean green' (($r.Code -eq 0) -and (Same $got2 $want2)) (Show $got2)

# delta
$o3 = Join-Path $Scratch 'd3'
$r = Ask $db $o3 $now @('--to', $old)
$got3 = Table (Read-Csv $o3) @('new', 'fixed', 'band')
$want3 = @{ FMBusy = '2/0/red'; FMBig = '0/0/grey'; FMClean = '0/1/green' }
Check 'delta mode: FMBusy +2 red, FMClean fixed 1 green, FMBig unchanged grey' (($r.Code -eq 0) -and (Same $got3 $want3)) (Show $got3)
$e3 = Meta-Of $o3
Check 'delta meta: Mode=delta NewFindings=2 FixedFindings=1 UnitsWithNew=1' ($e3 -and $e3.Mode -eq 'delta' -and $e3.NewFindings -eq 2 -and
  $e3.FixedFindings -eq 1 -and $e3.UnitsWithNew -eq 1) ($e3 | ConvertTo-Json -Compress)
$bad3 = @{} + $want3; $bad3.FMClean = '0/0/grey'
Check 'PC-6 the delta comparer rejects FMClean fixed=0' (-not (Same $got3 $bad3))

# PC-2 cap
$o4 = Join-Path $Scratch 'd4'
$r = Ask $db $o4 $now @('--cap', '1')
$e4 = Meta-Of $o4
$f4 = Newest $o4 '*.dot'; $dot4 = if ($f4) { Get-Content $f4.FullName -Raw } else { '' }
Check 'PC-2 --cap 1 draws FMBusy only, Hidden=2, csv keeps 3' (($r.Code -eq 0) -and $e4.Hidden -eq 2 -and ($dot4 -match 'label="FMBusy\\n') -and
  ($dot4 -notmatch 'label="FMBig\\n') -and (Read-Csv $o4).Count -eq 3) ($e4 | ConvertTo-Json -Compress)

# PC-3 / PC-4 / PC-5 refusals
$r = Ask $db (Join-Path $Scratch 'd5') (Join-Path $Scratch 'missing.json')
Check 'PC-3 a missing findings file is refused (cannot read)' (($r.Code -ne 0) -and ($r.Text -match 'cannot read')) "exit=$($r.Code) $($r.Text)"
$r = Ask $db (Join-Path $Scratch 'd6') $now @('--mode', 'bogus')
Check 'PC-4 --mode bogus is refused' (($r.Code -ne 0) -and ($r.Text -match '--mode')) "exit=$($r.Code) $($r.Text)"
$notArr = Join-Path $Scratch 'obj.json'; [IO.File]::WriteAllText($notArr, '{"version":1,"fingerprints":[]}', [Text.Encoding]::ASCII)
$r = Ask $db (Join-Path $Scratch 'd7') $notArr
Check 'PC-5 a document that is not a findings array is refused' (($r.Code -ne 0) -and ($r.Text -match 'not a lint-all --json')) "exit=$($r.Code) $($r.Text)"

# project mode: the engine runs lint-all itself
$own = & { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --json 2>$null } | Out-String
$ownArr = @($own | ConvertFrom-Json | ForEach-Object { $_ })
$ownCount = @{}
foreach ($f in $ownArr) { if ($f.rule -eq 'library-rules-not-run') { continue }  # 1.70 LIBWARN: a run-level note row, not a finding
  $u = [IO.Path]::GetFileNameWithoutExtension($f.file_path); $ownCount[$u] = 1 + [int]$ownCount[$u] }
$o8 = Join-Path $Scratch 'd8'
$r = Ask $db $o8 'project'
$got8 = @{}; foreach ($row in (Read-Csv $o8)) { if ([int]$row.findings -gt 0) { $got8[$row.unit] = [int]$row.findings } }
Check 'project mode: per-unit counts equal a direct lint-all --json run (and FMBusy has findings)' (($r.Code -eq 0) -and
  ($ownCount.Count -gt 0) -and ($got8['FMBusy'] -gt 0) -and (Same $got8 $ownCount)) ("ask: " + (Show $got8) + " | lint-all: " + (Show $ownCount))

# 1.71 LIBWARN2: the lint-all --json note row library-rules-not-run (rule id, empty file_path) is a run-level note, not a
# finding: it must not count as "a finding in a file this index does not hold" (OutsideIndex) or as a finding (Findings).
$e8 = Meta-Of $o8
Check 'project mode: the library-rules-not-run note row is not counted outside the index' ($e8 -and $e8.OutsideIndex -eq 0) ($e8 | ConvertTo-Json -Compress)
$withNote = Join-Path $Scratch 'now-with-note.json'
$noteRow = '{"rule":"library-rules-not-run","severity":"info","file_path":"","start_line":0,"start_col":0,"end_line":0,"end_col":0,"message":"lint-all: note: no platform library","reason":"no-platform-library","rules":{"datamodule-form-global":"degraded"}}'
$nowText = [IO.File]::ReadAllText($now).TrimEnd()
[IO.File]::WriteAllText($withNote, $nowText.Substring(0, $nowText.Length - 1).TrimEnd() + ",`n" + $noteRow + "`n]`n", [Text.Encoding]::ASCII)
$o9 = Join-Path $Scratch 'd9'
$r = Ask $db $o9 $withNote
$e9 = Meta-Of $o9
Check 'a findings document with the note row: Findings=7 OutsideIndex=1 (the note row is skipped by its rule id)' (($r.Code -eq 0) -and $e9 -and
  $e9.Findings -eq 7 -and $e9.OutsideIndex -eq 1) ($e9 | ConvertTo-Json -Compress)

Write-Host "CH2b findings-map: $pass pass, $fail fail"
exit $(if ($fail) { 1 } else { 0 })