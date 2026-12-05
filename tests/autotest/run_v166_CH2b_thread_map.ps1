# Acceptance runner for lane CH2b (1.66): `ask thread-map`, the routines that run on threads and what they touch.
#
# Usage: run_v166_CH2b_thread_map.ps1 -Exe <drag-lint.exe> [-ExpectRed] [-Scratch <dir>]
#   -ExpectRed : the engine is the BASE engine; the question must be refused as "unknown question".
#
# Fixture tests\fixtures\v166\CH2b\threads (TMShared: TMainForm, globals GCounter / GLastError / MainForm,
# ShowStatus, CountUp; TMConfig: ICache singleton, ILog singleton-per-thread; TMWorkers: TBaseWorker(TThread),
# TReportWorker(TBaseWorker), TQuietWorker(TThread), SafeStatus (TThread.Queue), StartBackground (TTask.Run),
# OnMainThread (no thread)). GREEN: the (entry, touch, target) table read from thread_map.csv equals:
#   TBaseWorker.Execute   global GCounter write (via CountUp, 1 hop); di ICache singleton (0)
#   TReportWorker.Execute global GLastError write (0); global GCounter write (via CountUp, 1);
#                         ui TMainForm (via ShowStatus, 1) -- NOT marshalled; Report (Synchronize) not walked
#   TQuietWorker.Execute  ui-marshalled SafeStatus (names Queue; not walked)
#   StartBackground       di ILog singleton-per-thread (lambda of TTask.Run); GLastError after the lambda NOT drawn
#   OnMainThread is no entry. Meta: Entries=4 ThreadClasses=3 TaskStarts=1 UiTouches=1 UiMarshalled=1
#   Globals=2 GlobalWrites=3 SharedGlobals=1 DiResolves=2 DiSingletons=1 DiPerThread=1 Hidden=0.
#   POSITIVE CONTROLS:
#     PC-1 the table comparer REJECTS the real table with one row removed;
#     PC-2 variant: ShowStatus wraps its body in TThread.Synchronize -> UiTouches=0, UiMarshalled=2;
#     PC-3 variant: the GLastError write moved INTO the TTask lambda -> StartBackground writes GLastError, SharedGlobals=2;
#     PC-4 --target TQuietWorker draws one entry; --target NoSuchThing is refused;
#     PC-5 --cap 1 draws one entry, Hidden=3, csv keeps every row;
#     PC-6 an index without thread code is refused ("NO thread code").
param(
  [Parameter(Mandatory)][string]$Exe,
  [switch]$ExpectRed,
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Scratch) { $Scratch = Join-Path $env:TEMP "ch2b-tm-$PID" }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$fail = 0; $pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS  $name" } else { $script:fail++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}
function Run-Engine([string[]]$a) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  [pscustomobject]@{ Code = $LASTEXITCODE; Text = $out }
}
function Index-Fixture([string]$dir, [string]$db) {
  if (Test-Path $db) { [IO.File]::Delete($db) }
  $r = Run-Engine @('index', $dir, '--db', $db)
  if ($r.Code -ne 0) { throw "index failed: $($r.Text)" }
}
function Ask([string]$db, [string]$out, [string]$target = 'project', [string[]]$extra = @()) {
  Run-Engine (@('ask', 'thread-map', '--target', $target, '--db', $db, '--plain', '--out-root', $out) + $extra)
}
function Newest([string]$out, [string]$filter) {
  Get-ChildItem $out -Recurse -Filter $filter -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
}
function Meta-Of([string]$out) {
  $m = Newest $out 'meta.json'
  if (-not $m) { return $null }
  (Get-Content $m.FullName -Raw | ConvertFrom-Json | ForEach-Object { $_ }).emitter
}
# sorted "entry|touch|target|mode|via|hops" lines from the csv
function Rows-Of([string]$out) {
  $c = Newest $out 'thread_map.csv'
  if (-not $c) { return @() }
  @(Import-Csv $c.FullName | ForEach-Object { "$($_.entry)|$($_.touch)|$($_.target)|$($_.mode)|$($_.via)|$($_.hops)" } | Sort-Object)
}
function Same([string[]]$a, [string[]]$b) { ($a -join "`n") -ceq ($b -join "`n") }

$fx = Join-Path $repo 'tests\fixtures\v166\CH2b\threads'
$db = Join-Path $Scratch 'tm.sqlite'
Index-Fixture $fx $db

if ($ExpectRed) {
  $r = Ask $db (Join-Path $Scratch 'red')
  Check 'RED thread-map refused as unknown question' (($r.Code -ne 0) -and ($r.Text -match 'unknown question')) "exit=$($r.Code) $($r.Text)"
  Write-Host "RED: $pass pass, $fail fail"; exit $(if ($fail) { 1 } else { 0 })
}

$want = @(
  'StartBackground|di|ILog|singleton-per-thread||0',
  'TBaseWorker.Execute|di|ICache|singleton||0',
  'TBaseWorker.Execute|global|GCounter|write|CountUp|1',
  'TQuietWorker.Execute|ui-marshalled|SafeStatus|Queue|SafeStatus|1',
  'TReportWorker.Execute|global|GCounter|write|CountUp|1',
  'TReportWorker.Execute|global|GLastError|write||0',
  'TReportWorker.Execute|ui|TMainForm|write|ShowStatus|1'
) | Sort-Object
$o1 = Join-Path $Scratch 't1'
$r = Ask $db $o1
Check 'thread-map exits 0' ($r.Code -eq 0) $r.Text
$got = Rows-Of $o1
Check 'the (entry, touch, target, mode, via, hops) table equals the pinned one' (Same $got $want) ("`n  " + ($got -join "`n  "))
$e = Meta-Of $o1
Check 'meta pinned (4 entries: 3 classes + 1 task; 1 UI, 1 marshalled; 2 globals, 3 writes, 1 shared; DI 2 = 1 singleton + 1 per-thread)' ($e -and
  $e.Entries -eq 4 -and $e.ThreadClasses -eq 3 -and $e.TaskStarts -eq 1 -and $e.UiTouches -eq 1 -and $e.UiMarshalled -eq 1 -and
  $e.Globals -eq 2 -and $e.GlobalWrites -eq 3 -and $e.SharedGlobals -eq 1 -and $e.DiResolves -eq 2 -and $e.DiSingletons -eq 1 -and
  $e.DiPerThread -eq 1 -and $e.Hidden -eq 0) ($e | ConvertTo-Json -Compress)
$dotFile = Newest $o1 '*.dot'
$dot = if ($dotFile) { Get-Content $dotFile.FullName -Raw } else { '' }
Check 'dot: TMainForm node red, GCounter shared (2 threads), ILog per-thread green, ICache singleton orange' (
  ($dot -match 'fillcolor="#F4B6BC"[^\]]*label="TMainForm\\n') -and ($dot -match 'label="GCounter\\n[^"]*2 threads') -and
  ($dot -match 'fillcolor="#E2F1EF"[^\]]*label="ILog\\n') -and ($dot -match 'fillcolor="#FBD9B5"[^\]]*label="ICache\\n'))
Check 'dot: no OnMainThread, no TReportWorker.Report entry' (($dot -notmatch 'OnMainThread') -and ($dot -notmatch 'TReportWorker\.Report'))
Check 'every drawn entry and touch is clickable' ($e -and $e.AllClickable -eq $true) ($e | ConvertTo-Json -Compress)
Check 'PC-1 the comparer rejects the table with a row removed' (-not (Same ($got | Select-Object -Skip 1) $want))

function New-Variant([string]$name, [scriptblock]$edit) {
  $d = Join-Path $Scratch $name; [IO.Directory]::CreateDirectory($d) | Out-Null
  Get-ChildItem $fx -Filter *.pas | ForEach-Object { Copy-Item $_.FullName (Join-Path $d $_.Name) -Force }
  & $edit $d
  $d
}
function Edit-File([string]$path, [string]$from, [string]$to) {
  $t = [IO.File]::ReadAllText($path)
  if (-not $t.Contains($from)) { throw "variant edit: '$from' not in $path" }
  [IO.File]::WriteAllText($path, $t.Replace($from, $to), [Text.Encoding]::ASCII)
}
# PC-2: ShowStatus marshals itself
$v2 = New-Variant 'tv2' { param($d) Edit-File (Join-Path $d 'TMShared.pas') "begin`r`n  MainForm.StatusLabel.Caption:= pText;`r`nend;" "begin`r`n  TThread.Synchronize(nil, procedure begin MainForm.StatusLabel.Caption:= pText; end);`r`nend;" }
$dbv2 = Join-Path $Scratch 'tv2.sqlite'; Index-Fixture $v2 $dbv2
$o2 = Join-Path $Scratch 't2'; $null = Ask $dbv2 $o2; $e2 = Meta-Of $o2
Check 'PC-2 ShowStatus wraps Synchronize: UiTouches=0, UiMarshalled=2' ($e2 -and $e2.UiTouches -eq 0 -and $e2.UiMarshalled -eq 2) ($e2 | ConvertTo-Json -Compress)
# PC-3: the write after the lambda moved into it
$v3 = New-Variant 'tv3' { param($d) Edit-File (Join-Path $d 'TMWorkers.pas') "Write('x');`r`n    end);`r`n  GLastError:= 'started';" "Write('x');`r`n      GLastError:= 'started';`r`n    end);" }
$dbv3 = Join-Path $Scratch 'tv3.sqlite'; Index-Fixture $v3 $dbv3
$o3 = Join-Path $Scratch 't3'; $null = Ask $dbv3 $o3; $e3 = Meta-Of $o3
Check 'PC-3 GLastError written inside the TTask lambda: StartBackground writes it, SharedGlobals=2' (($e3 -and $e3.SharedGlobals -eq 2) -and
  ((Rows-Of $o3) -contains 'StartBackground|global|GLastError|write||0')) ($e3 | ConvertTo-Json -Compress)
# PC-4: target filter
$o4 = Join-Path $Scratch 't4'; $r = Ask $db $o4 'TQuietWorker'; $e4 = Meta-Of $o4
Check 'PC-4a --target TQuietWorker draws one entry' (($r.Code -eq 0) -and $e4 -and $e4.Entries -eq 1) ($e4 | ConvertTo-Json -Compress)
$r = Ask $db (Join-Path $Scratch 't4b') 'NoSuchThing'
Check 'PC-4b --target NoSuchThing is refused' (($r.Code -ne 0) -and ($r.Text -match 'no thread entry')) "exit=$($r.Code) $($r.Text)"
# PC-5: cap
$o5 = Join-Path $Scratch 't5'; $r = Ask $db $o5 'project' @('--cap', '1'); $e5 = Meta-Of $o5
Check 'PC-5 --cap 1: one entry drawn, Hidden=3, csv keeps all 7 rows' (($r.Code -eq 0) -and $e5 -and $e5.Hidden -eq 3 -and (Rows-Of $o5).Count -eq 7) ($e5 | ConvertTo-Json -Compress)
# PC-6: no thread code
$dbn = Join-Path $Scratch 'nothread.sqlite'; Index-Fixture (Join-Path $repo 'tests\fixtures\v166\CH2b\findings') $dbn
$r = Ask $dbn (Join-Path $Scratch 't6')
Check 'PC-6 an index without thread code is refused (NO thread code)' (($r.Code -ne 0) -and ($r.Text -match 'NO thread code')) "exit=$($r.Code) $($r.Text)"

Write-Host "CH2b thread-map: $pass pass, $fail fail"
exit $(if ($fail) { 1 } else { 0 })