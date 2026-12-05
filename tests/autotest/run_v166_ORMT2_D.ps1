#Requires -Version 7.3
# dl:serial: compiles the fixture with dcc64 (twice) in the temp tree -- one dcc build at a time
<#
  run_v166_ORMT2_D.ps1 -- lane ORMT2-D (1.66, ORM redo tool T5): repo upgrade-orm-headers --fix-callers.
  The verb turns the generated AssignI of an i<T> / u<T> pair into the overloaded Assign; with --fix-callers and
  --db <index of the calling project> it also rewrites the CALLS of AssignI whose receiver is that table's class
  or interface (find-callers --receiver-type, T14), and nothing else.
    fixture: tests\fieldrepo\OrmGenTests.exe --emit-fixture (legacy\ = the pre-1.54 AssignI shape) + a hand unit
    uFixCallersHand.pas with three calls that MUST be rewritten (object receiver, interface receiver, the first of
    two calls on one line) and three that must NOT (a TOtherCopier.AssignI, the second call of that line, a call on
    TmcPLAINFIX whose pair the run does not convert because --table names ORMFIX only).
  Checks: argument errors; the dry run plans the caller unit and writes nothing; --apply rewrites exactly the three
  calls, byte for byte elsewhere, with a backup; the program COMPILES and RUNS after the apply (control: the same
  upgrade without --fix-callers does not compile); a second run changes nothing; a stale index rewrites nothing;
  REVFIX-166: the same hand unit with a cp1252 umlaut is REFUSED by the dry run and left byte for byte by --apply (exit 1).
  Run: pwsh -File tests\autotest\run_v166_ORMT2_D.ps1 [-Exe <drag-lint.exe>] [-SkipBuild] [-Work <dir>]
#>
[CmdletBinding()]
param([string]$Repo = '', [string]$Exe = '', [switch]$SkipBuild, [string]$Work = '')
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'third_party\dll-win64\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
if ($Work -eq '') { $Work = Join-Path $env:TEMP "drag-lint-ormt2d-$PID" }
[IO.Directory]::CreateDirectory($Work) | Out-Null
$stubs = Join-Path $Repo 'tests\fieldrepo\ormgen'
$script:fail = 0; $script:pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS $name" } else { $script:fail++; Write-Host "FAIL $name $detail" -ForegroundColor Red }
}
function Run([string[]]$argv) {
  $o = @(& { $ErrorActionPreference = 'Continue'; & $Exe @argv 2>&1 | ForEach-Object { "$_" } })
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = ($o -join "`n") }
}
function Hash([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash }
function DirHash([string]$d) { (@(Get-ChildItem -LiteralPath $d -File | Sort-Object Name | ForEach-Object { "$($_.Name)=$(Hash $_.FullName)" }) -join ';') }
function Compile([string]$dir, [string]$tag) {
  $out = Join-Path $Work "bin-$tag"
  [IO.Directory]::CreateDirectory($out) | Out-Null
  $cbat = Join-Path $Work "compile-$tag.bat"
  $clog = Join-Path $Work "compile-$tag.log"
  [IO.File]::WriteAllText($cbat, ("@echo off`r`ncall `"C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat`"`r`n" +
    "dcc64 -B -Q -NU`"$out`" -E`"$out`" -U`"$stubs;$dir`" -NSSystem;Winapi;System.Win;Data;Vcl `"$dir\FixCallersRun.dpr`"`r`necho BUILD_EXITCODE=%errorlevel%`r`n"), [Text.Encoding]::ASCII)
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + $cbat + '" > "' + $clog + '" 2>&1"') -Wait -NoNewWindow
  [pscustomobject]@{ Ok = ((Get-Content -LiteralPath $clog -Raw) -match 'BUILD_EXITCODE=0'); Log = (Get-Content -LiteralPath $clog -Raw); Exe = (Join-Path $out 'FixCallersRun.exe') }
}

if (-not $SkipBuild) {
  $blog = Join-Path $Work 'build.log'
  Start-Process -FilePath cmd.exe -ArgumentList ('/c ""' + (Join-Path $Repo 'build\_build_fieldrepo_ormgen_tests_local.bat') + '" > "' + $blog + '" 2>&1"') -Wait -NoNewWindow
  if ((Get-Content -LiteralPath $blog -Raw) -notmatch 'BUILD_EXITCODE=0') { Write-Host "ORMT2-D: FAIL -- OrmGenTests did not build (log: $blog)" -ForegroundColor Red; exit 1 }
}
$fx = Join-Path $Work 'fx'
& { $ErrorActionPreference = 'Continue'; & (Join-Path $Repo 'tests\fieldrepo\OrmGenTests.exe') --emit-fixture $fx *> (Join-Path $Work 'emit.log') }
Check 'F0 fixture emitted' ($LASTEXITCODE -eq 0) (Get-Content (Join-Path $Work 'emit.log') -Raw)
$repoFile = Join-Path $fx 'fixture.dlrepo'

$HandTemplate = @'
unit uFixCallersHand;

{ ORMT2-D fixture: hand code calling AssignI. FIX = must be rewritten by --fix-callers, KEEP = must stay. }

interface

function RunHandCalls: Integer;

implementation

uses
  iORMFIX,
  uORMFIX,
  iPLAINFIX,
  uPLAINFIX;

type
  TOtherCopier = class
  public
    Copied: Integer;
    procedure AssignI(const pValue: ImcORMFIX);
  end;

procedure TOtherCopier.AssignI(const pValue: ImcORMFIX);
begin
  if pValue <> nil then
    Inc(Copied);
end;

function RunHandCalls: Integer;
var
  vSrc, vDst: TmcORMFIX;
  vSrcI, vDstI: ImcORMFIX;
  vOther: TOtherCopier;
  vPlain: TmcPLAINFIX;
  vPlainI: ImcPLAINFIX;
begin
  Result := 0;
  vSrc := TmcORMFIX.Create(nil);
  vSrcI := vSrc;
  vDst := TmcORMFIX.Create(nil);
  vDstI := vDst;
  vPlain := TmcPLAINFIX.Create(nil);
  vPlainI := vPlain;
  vOther := TOtherCopier.Create;
  try
    vSrc.ID := 6;
    vDst.AssignI(vSrcI);
    if vDst.ID = 6 then Inc(Result);
    vDst.ID := 0;
    vDstI.AssignI(vSrcI);
    if vDst.ID = 6 then Inc(Result);
    vDst.ID := 0;
    if vDst.ID = 0 then vDst.AssignI(vSrcI) else vOther.AssignI(vSrcI);
    if vDst.ID = 6 then Inc(Result);
    vOther.AssignI(vSrcI);
    if vOther.Copied = 1 then Inc(Result);
    vPlain.AssignI(vPlainI);
    Inc(Result);
  finally
    vOther.Free;
    vPlainI := nil;
    vDstI := nil;
    vSrcI := nil;
  end;
end;

end.
'@
$ProgTemplate = @'
program FixCallersRun;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  uFixCallersHand;

begin
  Writeln('HAND ', RunHandCalls);
end.
'@
$FIXED = @{
  '    vDst.AssignI(vSrcI);' = '    vDst.Assign(vSrcI);'
  '    vDstI.AssignI(vSrcI);' = '    vDstI.Assign(vSrcI);'
  '    if vDst.ID = 0 then vDst.AssignI(vSrcI) else vOther.AssignI(vSrcI);' = '    if vDst.ID = 0 then vDst.Assign(vSrcI) else vOther.AssignI(vSrcI);'
}
function NewCodeDir([string]$name) {
  $d = Join-Path $Work $name
  [IO.Directory]::CreateDirectory($d) | Out-Null
  Copy-Item -Path (Join-Path $fx 'legacy\*') -Destination $d
  [IO.File]::WriteAllText((Join-Path $d 'uFixCallersHand.pas'), $HandTemplate.Replace("`r`n", "`n").Replace("`n", "`r`n"), [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $d 'FixCallersRun.dpr'), $ProgTemplate.Replace("`r`n", "`n").Replace("`n", "`r`n"), [Text.Encoding]::ASCII)
  $d
}
$code = NewCodeDir 'code'
$hand = Join-Path $code 'uFixCallersHand.pas'
$handText = [IO.File]::ReadAllText($hand)
$db = Join-Path $Work 'code.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $code 'FixCallersRun.dpr') --db $db *> (Join-Path $Work 'index.log') }
$fc = Run @('query', 'find-callers', '--name', 'AssignI', '--receiver-type', '*', '--db', $db)
Check 'F1 the index sees the typed AssignI calls of the hand unit (T14)' (([regex]::Matches($fc.Out, '(?m)uFixCallersHand\.pas:\d+:\d+')).Count -ge 5) $fc.Out

$base = @('repo', 'upgrade-orm-headers', '--repo', $repoFile, '--code-dir', $code, '--table', 'ORMFIX')
# ---- argument errors ----
$r = Run ($base + @('--fix-callers'))
Check 'A1 --fix-callers without --db: exit 1, names --db, nothing written' (($r.Code -eq 1) -and ($r.Out -match '--fix-callers') -and ($r.Out -match '--db') -and ([IO.File]::ReadAllText($hand) -eq $handText)) $r.Out
$r = Run @('repo', 'update-orm', '--repo', $repoFile, '--code-dir', $code, '--table', 'ORMFIX', '--fix-callers', '--db', $db)
Check 'A2 --fix-callers on another sub-verb (update-orm): exit 1, names upgrade-orm-headers' (($r.Code -eq 1) -and ($r.Out -match 'upgrade-orm-headers')) $r.Out
$r = Run ($base + @('--fix-callers', '--db', (Join-Path $Work 'missing.sqlite')))
Check 'A3 --fix-callers with a --db that does not exist: exit 1' ($r.Code -eq 1) $r.Out

# ---- without --fix-callers: the old behaviour (calls listed, never edited) ----
$before = DirHash $code
$r = Run $base
Check 'B1 without --fix-callers the hand unit is not planned; its five lines with an AssignI call are listed' (($r.Code -eq 0) -and ($r.Out -notmatch '(?m)^changed .*uFixCallersHand') -and
  (([regex]::Matches($r.Out, 'uFixCallersHand\.pas\(\d+\): a call of AssignI stays')).Count -eq 5)) $r.Out

# ---- dry run with --fix-callers ----
$r = Run ($base + @('--fix-callers', '--db', $db))
Check 'D1 dry run exit 0, the hand unit is planned as changed' (($r.Code -eq 0) -and ($r.Out -match '(?m)^changed .*uFixCallersHand\.pas')) $r.Out
Check 'D2 dry run diff: the three FIX calls become Assign' (($r.Out -match '(?m)^\+\s*vDst\.Assign\(vSrcI\);') -and ($r.Out -match '(?m)^\+\s*vDstI\.Assign\(vSrcI\);') -and
  ($r.Out -match '(?m)^\+\s*if vDst\.ID = 0 then vDst\.Assign\(vSrcI\) else vOther\.AssignI\(vSrcI\);')) $r.Out
Check 'D3 dry run names each rewritten call with its receiver type' (([regex]::Matches($r.Out, '(?m)^\s+caller \d+:\d+ AssignI -> Assign \((TmcORMFIX|ImcORMFIX)\)')).Count -eq 3) $r.Out
Check 'D4 dry run: the three KEEP calls are still listed as staying, the FIX ones are not' (([regex]::Matches($r.Out, 'uFixCallersHand\.pas\(\d+\): a call of AssignI stays')).Count -eq 3) $r.Out
Check 'D5 dry run writes nothing' ((DirHash $code) -eq $before)
$j = Run ($base + @('--fix-callers', '--db', $db, '--json'))
$jd = $null; try { $jd = $j.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
$ju = @($jd.units | Where-Object { $_.file -match 'uFixCallersHand' })
Check 'D6 --json: the hand unit carries caller_fixes (3)' (($j.Code -eq 0) -and ($ju.Count -eq 1) -and (@($ju[0].caller_fixes).Count -eq 3)) $j.Out

# ---- stale index: the file moved under the index -> nothing rewritten, listed ----
[IO.File]::WriteAllText($hand, "`r`n" + $handText, [Text.Encoding]::ASCII)
$r = Run ($base + @('--fix-callers', '--db', $db))
Check 'S1 stale index (a line inserted): the hand unit is not planned as changed, each site is listed as stale' (($r.Code -eq 0) -and ($r.Out -notmatch '(?m)^changed .*uFixCallersHand') -and
  (([regex]::Matches($r.Out, '(?m)^skipped .*uFixCallersHand\.pas\(\d+\): .*stale')).Count -eq 3)) $r.Out
[IO.File]::WriteAllText($hand, $handText, [Text.Encoding]::ASCII)

# ---- control: the upgrade WITHOUT --fix-callers leaves code that does not compile ----
$ctl = NewCodeDir 'control'
$r = Run @('repo', 'upgrade-orm-headers', '--repo', $repoFile, '--code-dir', $ctl, '--table', 'ORMFIX', '--apply', '--no-backup')
$c = Compile $ctl 'control'
Check 'C1 CONTROL: upgrade without --fix-callers -> the hand unit no longer compiles (AssignI undeclared)' (($r.Code -eq 0) -and (-not $c.Ok) -and ($c.Log -match 'uFixCallersHand\.pas\(\d+\).*AssignI')) (($c.Log -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 4) -join ' | ')

# ---- apply ----
$r = Run ($base + @('--fix-callers', '--db', $db, '--apply'))
$after = [IO.File]::ReadAllText($hand)
Check 'P1 apply exit 0, the hand unit written with a backup' (($r.Code -eq 0) -and ($after -ne $handText) -and (Test-Path -LiteralPath "$hand.BCK1")) $r.Out
$expect = $handText; foreach ($k in $FIXED.Keys) { $expect = $expect.Replace($k + "`r`n", $FIXED[$k] + "`r`n") }
Check 'P2 apply: exactly the three FIX calls rewritten, every other byte kept (KEEP calls and TOtherCopier.AssignI intact)' ($after -ceq $expect) $after
Check 'P3 apply: the pair converted (uORMFIX declares the overloaded Assign; uPLAINFIX keeps AssignI)' (([IO.File]::ReadAllText((Join-Path $code 'uORMFIX.PAS')) -match 'procedure Assign\(const Value: ImcORMFIX\); reintroduce; overload;') -and
  ([IO.File]::ReadAllText((Join-Path $code 'uPLAINFIX.PAS')) -match 'procedure AssignI\(const Value: ImcPLAINFIX\)'))
$c = Compile $code 'apply'
Check 'P4 the applied code compiles' $c.Ok (($c.Log -split "`n" | Select-String 'Error|Fatal' | Select-Object -First 6) -join ' | ')
if ($c.Ok -and (Test-Path -LiteralPath $c.Exe)) {
  $ro = @(& { $ErrorActionPreference = 'Continue'; & $c.Exe 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  Check 'P5 the applied program runs: all five hand checks pass (HAND 5)' ($ro -match '(?m)^HAND 5\s*$') $ro
} else { Check 'P5 the applied program runs' $false 'not built' }
$h2 = DirHash $code
$r = Run ($base + @('--fix-callers', '--db', $db, '--apply'))
Check 'P6 a second --fix-callers --apply (same, now older index) changes nothing and lists no stale site' (($r.Code -eq 0) -and ((DirHash $code) -eq $h2) -and ($r.Out -match '0 written') -and ($r.Out -notmatch '(?m)^skipped .*stale')) $r.Out

# ---- REVFIX-166 (REV-166 blocker): a hand unit with a byte above 127 is REFUSED, never written back with '?' ----
# The same hand unit with a cp1252 o-umlaut, eszett and e-acute in its header comment (same line numbers). P1-P5 above are the
# positive control: the ASCII unit IS rewritten.
$na = NewCodeDir 'nonascii'
$naHand = Join-Path $na 'uFixCallersHand.pas'
$umlaut = 'Gr' + [char]0xF6 + [char]0xDF + 'e -- caf' + [char]0xE9
[IO.File]::WriteAllText($naHand, [IO.File]::ReadAllText($naHand).Replace('{ ORMT2-D fixture:', "{ $umlaut -- ORMT2-D fixture:"), [Text.Encoding]::GetEncoding(28591))
$naBefore = Hash $naHand
$naDb = Join-Path $Work 'nonascii.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index --project (Join-Path $na 'FixCallersRun.dpr') --db $naDb *> (Join-Path $Work 'index-nonascii.log') }
$naBase = @('repo', 'upgrade-orm-headers', '--repo', $repoFile, '--code-dir', $na, '--table', 'ORMFIX', '--fix-callers', '--db', $naDb)
$r = Run $naBase
Check 'N1 dry run: exit 0, the non-ASCII hand unit is REFUSED (above 127) and not planned' (($r.Code -eq 0) -and
  ($r.Out -match '(?m)^skipped .*uFixCallersHand\.pas: REFUSED, .*above 127') -and ($r.Out -notmatch '(?m)^changed .*uFixCallersHand')) $r.Out
$r = Run ($naBase + @('--apply'))
Check 'N2 --apply: exit 1 (a refused unit fails the apply), the hand unit byte for byte (umlauts kept, no ?), no backup of it' (($r.Code -eq 1) -and
  ((Hash $naHand) -eq $naBefore) -and ([IO.File]::ReadAllText($naHand, [Text.Encoding]::GetEncoding(28591)).Contains($umlaut)) -and
  -not (Test-Path -LiteralPath "$naHand.BCK1")) $r.Out
} finally { Remove-WorkDir $Work -Keep:(($env:DL_KEEP_WORKDIR -eq '1') -or ($script:fail -gt 0)) }
Write-Host "ORMT2-D: pass=$($script:pass) fail=$($script:fail)"
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
