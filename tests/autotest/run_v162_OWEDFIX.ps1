<#
  run_v162_OWEDFIX.ps1 -- lane OWED-FIX (1.62), PLAN-162 row 7: the fixer rows owed since 1.44 (INBOX 144 owed rows,
  GATE 1.61 "Left").

  R  unwith refuses a `with` inside a generated region ({$REGION 'DB-RAD n'} / 'DLFR n'): update-orm regenerates it, so
     a rewrite there is undone. R1 the with inside DB-RAD, R2 inside DLFR, R3 a DB-RAD region inside the with's body:
     refusal `generated-region`. POSITIVE CONTROLS: R4 a with in a region of another name and R5 a plain with stay
     candidates. R6 the `lint --fix --fix-rule with-statement` route (it IS unwith) refuses R1 too.
  N  find-unit / safe-delete --apply write through the compile gate BY DEFAULT (as extract-method, 1.52 GATE2):
     N1 / N3 no project anywhere -> REFUSED (no-project), exit 2, file unchanged; N2 / N4 --no-compile-gate writes
     unbuilt (positive control).
  G  (dcc) G1 find-unit --apply on a project that does NOT build before (the missing unit is the reason to call it):
     the write is kept because the project builds AFTER it; G2 the same with the gate's break seam: refused,
     rolled back, file byte-identical. G3 safe-delete --apply kept (builds); G4 safe-delete with the break seam:
     refused, file byte-identical.
  P  (dcc) stand-down: `drag-lint shutdown --db` reaches the after-build of P1 unwith --apply, P2 find-unit --apply,
     P3 safe-delete --apply: exit 1, tree byte-identical (as extract-method B21 / lint --fix GATE 1.61).
  M  (dcc) MCP rename_symbol dry_run=false goes through the compile gate: M1 a project that does not build BEFORE
     -> refused [dirty-baseline], file unchanged; M2 break seam -> refused [compile-error], unchanged; M3 positive
     control: applied=true and the file holds the new name; M4 the guard can fail: with the ungated test seam the
     same M2 request writes (so M2's refusal is the gate's, not an accident).

  Needs dcc (rsvars.bat) for G / P / M: skipped when rsvars.bat is missing. M reads the platform library (a write
  proves the new name against it): skipped without it.
#>
param(
  [string]$Exe    = '',
  [string]$Rsvars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat',
  [string]$LibraryDb = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite',
  [switch]$NoCompiler
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "  ok   $Name" } else { $script:Failed = $true; Write-Host "  FAIL $Name $Detail" -ForegroundColor Red }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
$Fx  = (Resolve-Path "$PSScriptRoot\..\fixtures\refactor").Path
$Tmp = Join-Path $env:TEMP ('v162owed_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[IO.Directory]::CreateDirectory($Tmp) | Out-Null
Push-Location $Tmp
$PingHost = '127.{0}.{1}.{2}' -f (Get-Random -Min 2 -Max 250), (Get-Random -Min 2 -Max 250), (Get-Random -Min 2 -Max 250)
function Parked { return @(Get-CimInstance Win32_Process -Filter "Name = 'PING.EXE' OR Name = 'ping.exe'" | Where-Object { "$($_.CommandLine)" -match [regex]::Escape($PingHost) }) }
function Stop-Parked { foreach ($p in (@(Parked))) { try { [Diagnostics.Process]::GetProcessById([int]$p.ProcessId).Kill() } catch { } } }
function Tree-Hash([string]$Dir) {
  return (Get-ChildItem $Dir -Recurse -File | Where-Object { $_.Name -ne 'nul' -and $_.Extension -notin '.sqlite', '.dcu', '.exe', '.rsm', '.map', '.drc', '.sqlite-wal', '.sqlite-shm', '.res', '.identcache', '.local', '.flag', '.log', '.err', '.out', '.jsonl', '.txt' -and $_.FullName -notmatch '\\Win64\\|\\Win32\\|\\__history\\|\\__recovery\\' } |
      Sort-Object FullName | ForEach-Object { "$($_.Name)|$((Get-FileHash $_.FullName -Algorithm SHA1).Hash)" }) -join "`n"
}
function Wait-For([scriptblock]$Cond, [int]$Seconds) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.Elapsed.TotalSeconds -lt $Seconds) { if (& $Cond) { return $true }; Start-Sleep -Milliseconds 250 }
  return (& $Cond)
}
function Write-Ascii([string]$Path, [string]$Body) {
  [IO.File]::WriteAllText($Path, ($Body -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
}
function Run([string[]]$A) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @A 2>&1 | ForEach-Object { "$_" } }
  return @{ Code = $LASTEXITCODE; Out = ($o -join "`n") }
}

$OwLib = @'
unit OwLib;

interface

type
  TWidget = record
    X: Integer;
    Y: Integer;
  end;

procedure DeadProc;
procedure LiveProc;
procedure GenProc;
procedure DlfrProc;
procedure BodyProc;
procedure NotesProc;

implementation

procedure DeadProc;
begin
  Writeln('dead');
end;

procedure LiveProc;
var
  R: TWidget;
begin
  R.X:= 0;
  // OW-LIVE
  with R do
  begin
    X:= 1;
    Y:= X + 1;
  end;
  Writeln(R.X, R.Y);
end;

procedure GenProc;
var
  R: TWidget;
begin
  R.X:= 0;
  {$REGION 'DB-RAD 7'}
  // OW-GEN
  with R do
    Y:= X + 1;
  {$ENDREGION 'DB-RAD 7'}
  Writeln(R.Y);
end;

procedure DlfrProc;
var
  R: TWidget;
begin
  R.X:= 0;
  {$REGION 'DLFR 8'}
  // OW-DLFR
  with R do
    Y:= X + 2;
  {$ENDREGION}
  Writeln(R.Y);
end;

procedure BodyProc;
var
  R: TWidget;
begin
  R.X:= 0;
  // OW-BODY
  with R do
  begin
    {$REGION 'DB-RAD 9'}
    Y:= X + 3;
    {$ENDREGION 'DB-RAD 9'}
  end;
  Writeln(R.Y);
end;

procedure NotesProc;
var
  R: TWidget;
begin
  R.X:= 0;
  {$REGION 'notes'}
  // OW-NOTES
  with R do
    Y:= X + 4;
  {$ENDREGION}
  Writeln(R.Y);
end;

end.
'@
$OwNeed = @'
unit OwNeed;

interface

procedure NeedIt;

implementation

procedure NeedIt;
var
  W: TWidget;
begin
  W.X:= 2;
  Writeln(W.X);
end;

end.
'@
function LineOf([string]$Path, [string]$Tag) {
  $ls = [IO.File]::ReadAllLines($Path)
  return ([Array]::FindIndex($ls, [Predicate[string]] { param($l) $l.Contains($Tag) })) + 2  # the with is on the line after its tag comment
}
# narrowparam project + OwLib (+ OwNeed when $Dirty: TWidget used without OwLib in uses -> the project does not build)
function New-Fx([string]$Tag, [switch]$Dirty, [switch]$NoProject) {
  $d = Join-Path $Tmp $Tag
  if ($NoProject) { [IO.Directory]::CreateDirectory($d) | Out-Null }
  else { Copy-Item (Join-Path $Fx 'narrowparam') $d -Recurse }
  Write-Ascii (Join-Path $d 'OwLib.pas') $OwLib
  Write-Ascii (Join-Path $d 'OwNeed.pas') $OwNeed
  $db = Join-Path $d 'p.sqlite'
  $proj = ''
  if ($NoProject) {
    & { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $db --library-db none *> (Join-Path $Tmp "$Tag.index.log") }
  } else {
    $dpr = Join-Path $d 'NarrowParam.dpr'
    $add = "NpUse in 'NpUse.pas',`r`n  OwLib in 'OwLib.pas'" + $(if ($Dirty) { ",`r`n  OwNeed in 'OwNeed.pas'" } else { '' }) + ';'
    [IO.File]::WriteAllText($dpr, [IO.File]::ReadAllText($dpr).Replace("NpUse in 'NpUse.pas';", $add), [Text.Encoding]::ASCII)
    $proj = Join-Path $d 'NarrowParam.dproj'
    & { $ErrorActionPreference = 'Continue'; & $Exe index --project $proj --db $db --library-db none *> (Join-Path $Tmp "$Tag.index.log") }
  }
  if ($LASTEXITCODE -ne 0) { throw "index $Tag exit $LASTEXITCODE" }
  return @{ Dir = $d; Db = $db; Proj = $proj; Lib = (Join-Path $d 'OwLib.pas'); Need = (Join-Path $d 'OwNeed.pas') }
}
# Starts the verb with an rsvars stub that parks the AFTER-build (a .BCK backup exists = the write happened),
# then sends `shutdown --db`; returns whether it parked, the exit code ($null = had to be killed), tree restored.
function Invoke-ParkedShutdown([string]$Tag, [hashtable]$P, [string[]]$VerbArgs) {
  $before = Tree-Hash $P.Dir
  $flag = Join-Path $Tmp "$Tag-parked.flag"
  $bat  = Join-Path $Tmp "$Tag-rsvars.bat"
  $lines = @('@echo off', "call `"$Rsvars`"", "if not exist `"$($P.Dir)\*.BCK*`" goto :eof", "echo.> `"$flag`"", "ping -n 300 $PingHost > nul")
  [IO.File]::WriteAllText($bat, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  $a = $VerbArgs + @('--rsvars', $bat, '--build-timeout', '600')
  $q = ($a | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
  $run = Start-Process -FilePath $Exe -ArgumentList $q -RedirectStandardOutput (Join-Path $Tmp "$Tag.out") -RedirectStandardError (Join-Path $Tmp "$Tag.err") -WorkingDirectory $Tmp -NoNewWindow -PassThru; $null = $run.Handle
  $parked = Wait-For { (Test-Path $flag) -or $run.HasExited } 300
  $isParked = $parked -and (Test-Path $flag) -and -not $run.HasExited
  $res = @{ Parked = $isParked; Code = $null; Same = $false }
  if ($isParked) {
    $null = & { $ErrorActionPreference = 'Continue'; & $Exe shutdown --db $P.Db --wait 60 2>&1 | ForEach-Object { "$_" } }
    $ended = Wait-For { $run.HasExited } 60
    $res.Code = if ($ended) { $run.ExitCode } else { try { $run.Kill() } catch { }; $null }
    Stop-Parked
    if (-not $ended) { $null = Wait-For { $run.HasExited } 30 }
    $res.Same = ((Tree-Hash $P.Dir) -ceq $before)
  } else { try { $run.Kill() } catch { } }
  Stop-Parked
  return $res
}
# One `serve` session, one rename_symbol call; returns the tool payload (or $null).
function Invoke-McpRename([hashtable]$P, [string]$To) {
  $args1 = '{"qname":"OwLib.LiveProc","to":"' + $To + '","dry_run":"false","project":"' + $P.Proj.Replace('\', '\\') + '","library_db":"' + $LibraryDb.Replace('\', '\\') + '"}'
  $lines = @('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"guard","version":"1"}}}',
             '{"jsonrpc":"2.0","method":"notifications/initialized"}',
             ('{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rename_symbol","arguments":' + $args1 + '}}'))
  $req = Join-Path $P.Dir 'req.jsonl'
  [IO.File]::WriteAllText($req, ($lines -join "`n") + "`n", [Text.Encoding]::ASCII)
  $so = Join-Path $P.Dir 'mcp-out.txt'; $se = Join-Path $P.Dir 'mcp-err.txt'
  Start-Process $Exe -ArgumentList 'serve', '--db', $P.Db -WorkingDirectory $P.Dir `
    -RedirectStandardInput $req -RedirectStandardOutput $so -RedirectStandardError $se -NoNewWindow -Wait | Out-Null
  foreach ($ln in (Get-Content $so)) {
    try { $o = $ln | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($o.id -eq 2 -and $o.result) { return ($o.result.content[0].text | ConvertFrom-Json | ForEach-Object { $_ }) }
  }
  return $null
}

try {
  # ---------------------------------------------------------------- R: generated regions (no compiler)
  Write-Host 'R: unwith refuses a with inside a generated region'
  $R = New-Fx 'r' -NoProject
  $plan = Run @('unwith', '--db', $R.Db, '--plan', '--json', '--in', $R.Lib, '--library-db', 'none')
  $j = ($plan.Out -split "`n" | Where-Object { $_ -like '{*' } | Select-Object -Last 1) | ConvertFrom-Json | ForEach-Object { $_ }
  function SiteAt([string]$Tag) { $l = LineOf $R.Lib $Tag; return @($j.sites | Where-Object { $_.line -eq $l })[0] }
  $s = SiteAt 'OW-GEN';   Check 'R1 with inside DB-RAD: refused generated-region' ($s.refusal -eq 'generated-region') "refusal='$($s.refusal)' $($s.detail)"
  $s = SiteAt 'OW-DLFR';  Check 'R2 with inside DLFR: refused generated-region' ($s.refusal -eq 'generated-region') "refusal='$($s.refusal)'"
  $s = SiteAt 'OW-BODY';  Check 'R3 DB-RAD region inside the with body: refused generated-region' ($s.refusal -eq 'generated-region') "refusal='$($s.refusal)'"
  $s = SiteAt 'OW-NOTES'; Check 'R4 control: with in a region of another name stays a candidate' (($null -ne $s) -and ($s.refusal -eq '')) "refusal='$($s.refusal)' $($s.detail)"
  $s = SiteAt 'OW-LIVE';  Check 'R5 control: a plain with stays a candidate' (($null -ne $s) -and ($s.refusal -eq '')) "refusal='$($s.refusal)' $($s.detail)"
  $lf = Run @('lint', '--file', $R.Lib, '--db', $R.Db, '--library-db', 'none', '--fix', '--fix-rule', 'with-statement', '--fix-line', "$(LineOf $R.Lib 'OW-GEN')")
  Check 'R6 lint --fix --fix-rule with-statement (the unwith route) refuses it too' ($lf.Out -match 'refused generated-region') ($lf.Out)

  # ---------------------------------------------------------------- N: no project -> refused; --no-compile-gate writes
  Write-Host 'N: find-unit / safe-delete --apply gate by default'
  $N = New-Fx 'n' -NoProject
  $before = [IO.File]::ReadAllText($N.Need)
  $r = Run @('find-unit', '--name', 'TWidget', '--in', $N.Need, '--db', $N.Db, '--apply')
  Check 'N1 find-unit --apply, no project: exit 2' ($r.Code -eq 2) "exit $($r.Code): $($r.Out)"
  Check 'N1 ... says REFUSED (no-project)' ($r.Out -match 'REFUSED \(no-project\)')
  Check 'N1 ... file unchanged' ([IO.File]::ReadAllText($N.Need) -ceq $before)
  $r = Run @('find-unit', '--name', 'TWidget', '--in', $N.Need, '--db', $N.Db, '--apply', '--no-compile-gate', '--no-backup')
  Check 'N2 control: --no-compile-gate writes the uses clause' (($r.Code -eq 0) -and ([IO.File]::ReadAllText($N.Need) -match 'uses\s+OwLib;')) "exit $($r.Code): $($r.Out)"
  $before = [IO.File]::ReadAllText($N.Lib)
  $r = Run @('safe-delete', '--name', 'OwLib.DeadProc', '--db', $N.Db, '--apply')
  Check 'N3 safe-delete --apply, no project: exit 2, REFUSED (no-project)' (($r.Code -eq 2) -and ($r.Out -match 'REFUSED \(no-project\)')) "exit $($r.Code): $($r.Out)"
  Check 'N3 ... file unchanged' ([IO.File]::ReadAllText($N.Lib) -ceq $before)
  $r = Run @('safe-delete', '--name', 'OwLib.DeadProc', '--db', $N.Db, '--apply', '--no-compile-gate', '--no-backup')
  Check 'N4 control: --no-compile-gate deletes' (($r.Code -eq 0) -and ([IO.File]::ReadAllText($N.Lib) -notmatch "Writeln\('dead'\)")) "exit $($r.Code): $($r.Out)"

  if ($NoCompiler -or -not (Test-Path $Rsvars)) { Write-Host 'SKIP G/P/M: no compiler' -ForegroundColor Yellow }
  else {
    # ---------------------------------------------------------------- G: gated writes
    Write-Host 'G: find-unit / safe-delete --apply through the compile gate'
    $G = New-Fx 'g1' -Dirty
    $r = Run @('find-unit', '--name', 'TWidget', '--in', $G.Need, '--db', $G.Db, '--apply', '--no-backup')
    Check 'G1 find-unit on a project that does not build before: kept (exit 0)' ($r.Code -eq 0) "exit $($r.Code): $($r.Out)"
    Check 'G1 ... through the compile gate (note on stderr)' ($r.Out -match 'find-unit: note: --apply writes through the compile gate') ($r.Out)
    Check 'G1 ... OwLib is in the uses clause' ([IO.File]::ReadAllText($G.Need) -match 'uses\s+OwLib;')
    $G = New-Fx 'g2' -Dirty
    $before = Tree-Hash $G.Dir
    $env:DRAGLINT_GATE_TEST_BREAK = '1'
    try { $r = Run @('find-unit', '--name', 'TWidget', '--in', $G.Need, '--db', $G.Db, '--apply') } finally { $env:DRAGLINT_GATE_TEST_BREAK = '' }
    Check 'G2 find-unit, after-build broken (seam): exit 1, REFUSED (compile-error)' (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(compile-error\)')) "exit $($r.Code): $($r.Out)"
    Check 'G2 ... tree byte-identical' ((Tree-Hash $G.Dir) -ceq $before)
    $G = New-Fx 'g3'
    $r = Run @('safe-delete', '--name', 'OwLib.DeadProc', '--db', $G.Db, '--apply', '--no-backup')
    Check 'G3 safe-delete through the gate: kept (exit 0), deleted' (($r.Code -eq 0) -and ([IO.File]::ReadAllText($G.Lib) -notmatch "Writeln\('dead'\)") -and ($r.Out -match 'safe-delete: note: --apply writes through the compile gate')) "exit $($r.Code): $($r.Out)"
    $G = New-Fx 'g4'
    $before = Tree-Hash $G.Dir
    $env:DRAGLINT_GATE_TEST_BREAK = '1'
    try { $r = Run @('safe-delete', '--name', 'OwLib.DeadProc', '--db', $G.Db, '--apply') } finally { $env:DRAGLINT_GATE_TEST_BREAK = '' }
    Check 'G4 safe-delete, after-build broken (seam): exit 1, REFUSED (compile-error)' (($r.Code -eq 1) -and ($r.Out -match 'REFUSED \(compile-error\)')) "exit $($r.Code): $($r.Out)"
    Check 'G4 ... tree byte-identical' ((Tree-Hash $G.Dir) -ceq $before)

    # ---------------------------------------------------------------- P: stand-down channel
    Write-Host 'P: shutdown --db reaches the gated after-build'
    $P = New-Fx 'p1'
    $res = Invoke-ParkedShutdown 'p1' $P @('unwith', '--db', $P.Db, '--apply', '--project', $P.Proj, '--in', $P.Lib, '--line', "$(LineOf $P.Lib 'OW-LIVE')", '--library-db', 'none')
    Check 'P1a unwith: the after-build parked' $res.Parked ([IO.File]::ReadAllText((Join-Path $Tmp 'p1.out')) + [IO.File]::ReadAllText((Join-Path $Tmp 'p1.err')))
    Check 'P1b unwith: shutdown stops it, exit 1 (rolled back), not killed' ($res.Code -eq 1) "exit $($res.Code)"
    Check 'P1c unwith: tree byte-identical' $res.Same
    $P = New-Fx 'p2' -Dirty
    $res = Invoke-ParkedShutdown 'p2' $P @('find-unit', '--name', 'TWidget', '--in', $P.Need, '--db', $P.Db, '--apply')
    Check 'P2a find-unit: the after-build parked' $res.Parked ([IO.File]::ReadAllText((Join-Path $Tmp 'p2.out')) + [IO.File]::ReadAllText((Join-Path $Tmp 'p2.err')))
    Check 'P2b find-unit: exit 1, not killed' ($res.Code -eq 1) "exit $($res.Code)"
    Check 'P2c find-unit: tree byte-identical' $res.Same
    $P = New-Fx 'p3'
    $res = Invoke-ParkedShutdown 'p3' $P @('safe-delete', '--name', 'OwLib.DeadProc', '--db', $P.Db, '--apply')
    Check 'P3a safe-delete: the after-build parked' $res.Parked ([IO.File]::ReadAllText((Join-Path $Tmp 'p3.out')) + [IO.File]::ReadAllText((Join-Path $Tmp 'p3.err')))
    Check 'P3b safe-delete: exit 1, not killed' ($res.Code -eq 1) "exit $($res.Code)"
    Check 'P3c safe-delete: tree byte-identical' $res.Same

    # ---------------------------------------------------------------- M: MCP rename_symbol apply path
    if (-not (Test-Path $LibraryDb)) { Write-Host "SKIP M: no platform library ($LibraryDb)" -ForegroundColor Yellow } else {
    Write-Host 'M: MCP rename_symbol dry_run=false goes through the compile gate'
    $M = New-Fx 'm1' -Dirty
    $before = Tree-Hash $M.Dir
    $o = Invoke-McpRename $M 'LiveProc2'
    Check 'M1 dirty project: applied=false, refused [dirty-baseline]' (($null -ne $o) -and ($o.applied -eq $false) -and ("$($o.error)" -match 'dirty-baseline')) "error=$($o.error)"
    Check 'M1 ... tree byte-identical' ((Tree-Hash $M.Dir) -ceq $before)
    $M = New-Fx 'm2'
    $before = Tree-Hash $M.Dir
    $env:DRAGLINT_GATE_TEST_BREAK = '1'
    try { $o = Invoke-McpRename $M 'LiveProc2' } finally { $env:DRAGLINT_GATE_TEST_BREAK = '' }
    Check 'M2 after-build broken (seam): applied=false, refused [compile-error]' (($null -ne $o) -and ($o.applied -eq $false) -and ("$($o.error)" -match 'compile-error')) "error=$($o.error)"
    Check 'M2 ... tree byte-identical' ((Tree-Hash $M.Dir) -ceq $before)
    $M = New-Fx 'm3'
    $o = Invoke-McpRename $M 'LiveProc2'
    Check 'M3 control: a clean project: applied=true, the file holds LiveProc2' (($null -ne $o) -and ($o.applied -eq $true) -and ([IO.File]::ReadAllText($M.Lib) -match 'procedure LiveProc2;')) "error=$($o.error)"
    $M = New-Fx 'm4'
    $env:DRAGLINT_GATE_TEST_BREAK = '1'; $env:DRAGLINT_RENAME_TEST_UNGATED = '1'
    try { $o = Invoke-McpRename $M 'LiveProc2' } finally { $env:DRAGLINT_GATE_TEST_BREAK = ''; $env:DRAGLINT_RENAME_TEST_UNGATED = '' }
    Check 'M4 the guard can fail: the ungated seam writes the M2 request' (($null -ne $o) -and ($o.applied -eq $true)) "error=$($o.error)"
    }
  }
}
finally {
  Stop-Parked
  Pop-Location
  $env:DRAGLINT_GATE_TEST_BREAK = ''; $env:DRAGLINT_RENAME_TEST_UNGATED = ''
  Write-Host "scratch: $Tmp"
}
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS'
