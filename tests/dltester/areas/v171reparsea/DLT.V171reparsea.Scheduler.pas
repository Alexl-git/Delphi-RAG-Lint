unit DLT.V171reparsea.Scheduler;

/// <summary>1.71 lane REPARSEA: tools\reparse-libraries.ps1 against a STUB engine (no real re-parse):
/// a failed step starts nothing further, a failed project group is named, and the running children
/// never exceed the job budget (cores - 2).</summary>
/// <remarks>New test (no PowerShell runner). Category v171reparsea. The stub engine is a .cmd that runs
/// stub.ps1 beside it: it answers resolve-dbs / sql / `index --dry-run`, and for a real `index` it
/// logs START and END lines (epoch ms, its --jobs, the full arguments) to stub.log, sleeps, and exits 1
/// when a line of fail.txt occurs in its arguments. Five sections: two Win32 and two Win64 (project DB
/// stamp plat= in the stub's sql answer, the stub's own .db file present) and one without a DB, which
/// stays in the remainder step. Controls: the same timeline without a failure starts every step; the
/// same budget test with a large -Cores exceeds the small cap, so the cap assertion can fail.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Failure path and job budget of reparse-libraries.ps1.</summary>
  [TestFixture]
  [Category('v171reparsea')]
  TDLTV171ReparseaSchedulerTest = class
  strict private
    FWork: string;
    FLibFailExit: Integer;
    FLibFailLog: string;
    FLibFailSummary: string;
    FOkExit: Integer;
    FOkLog: string;
    FGrpFailExit: Integer;
    FGrpFailLog: string;
    FGrpFailSummary: string;
    FCappedLog: string;
    FWideLog: string;
    FUnstampedLog: string;
    FHeldExit: Integer;
    FHeldSummary: string;
    FHeldMs: Integer;
  public
    /// <summary>Writes the stub engine and runs the script seven times (library fails, no failure, group fails, small cap, large cap, no stamped project, SUMMARY.txt held by a reader).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A failed library: exit 1, SUMMARY names it, no project group and no catch-up started.</summary>
    [Test] procedure LibraryFailureStartsNothingFurther;
    /// <summary>CONTROL: the same run without the failure exits 0 and starts both groups, the remainder and the catch-up.</summary>
    [Test] procedure ControlWithoutFailureStartsEverything;
    /// <summary>A failed project group: exit 1, SUMMARY names it, no catch-up; the other group had run.</summary>
    [Test] procedure ProjectGroupFailureIsNamedAndStopsCatchUp;
    /// <summary>Libraries, groups and the remainder together never run more than cores - 2 jobs.</summary>
    [Test] procedure RunningJobsStayWithinCoresMinusTwo;
    /// <summary>CONTROL: with a large -Cores the same timeline does exceed the small cap (the measure can fail).</summary>
    [Test] procedure ControlLargeCoresExceedsSmallCap;
    /// <summary>When no project has a platform stamp, the projects still wait until every library has ended (nothing says which library they need).</summary>
    [Test] procedure UnstampedProjectsWaitForEveryLibrary;
    /// <summary>A reader that holds SUMMARY.txt open for longer than one rewrite interval does not end the run: exit 0, last line REPARSE DONE.</summary>
    [Test] procedure ReaderOfTheSummaryDoesNotEndTheRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  RUN_TIMEOUT_MS = 240000;
  HOLD_MS = 5000;   // longer than -SummarySec 2 plus one poll, so at least one rewrite meets the open file
  HOLD_STEP_MS = 50;
  SMALL_CORES = 6;
  LARGE_CORES = 100;
  SMALL_CAP = SMALL_CORES - 2;
  SECTIONS = 'ORM-a32,ORM-b32,ORM-c64,ORM-d64,ORM-unk';
  STUB_PS1 =
    '$a = $args    # not a param() block: --db would bind to the common parameter -Debug' + #13#10 +
    '$d = $PSScriptRoot; $all = $a -join '' ''' + #13#10 +
    'if ($a[0] -eq ''resolve-dbs'') { ''[]''; exit 0 }' + #13#10 +
    'if ($a[0] -eq ''sql'') { $db = Split-Path -Leaf $a[$a.IndexOf(''--db'') + 1]; $pl = if ($db -match ''64'') { ''win64'' } else { ''win32'' }' + #13#10 +
    '  ''{"columns":[{"name":"value"}],"rows":[["v=1;plat='' + $pl + '';cfg=debug"]]}''; exit 0 }' + #13#10 +
    'if ($all -match ''--dry-run'') {' + #13#10 +
    '  $secs = ($a[$a.IndexOf(''--only'') + 1] -split '','') | ForEach-Object { @{ name = $_; platform = ''''; db = (Join-Path $d "$_.db"); roots = @() } }' + #13#10 +
    '  @{ sections = @($secs) } | ConvertTo-Json -Depth 4; exit 0 }' + #13#10 +
    '$jobs = if ($a.IndexOf(''--jobs'') -ge 0) { $a[$a.IndexOf(''--jobs'') + 1] } else { ''1'' }' + #13#10 +
    'function Log($k) { $l = "$k $([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) $jobs $all"; for ($i = 0; $i -lt 20; $i++) { try { [IO.File]::AppendAllText("$d\stub.log", $l + "`n"); break } catch { Start-Sleep -Milliseconds 50 } } }' + #13#10 +
    'Log ''START''' + #13#10 +
    '$isLib = $all -match ''--only Library''' + #13#10 +
    '$sec = if ($isLib) { if ($all -match ''win64'') { 6 } else { 3 } } elseif ($all -match ''--only'') { 5 } else { 2 }' + #13#10 +
    '1..2 | ForEach-Object { if ($isLib) { "x.pas -> 1 symbols, 2 refs, 0 errors" } }' + #13#10 +
    'if ($isLib) { "  stage: search -- started"; Start-Sleep $sec; "=== Library x files=2" } else { Start-Sleep $sec; "=== Section files=1" }' + #13#10 +
    'Log ''END''' + #13#10 +
    '$fail = if (Test-Path "$d\fail.txt") { @(Get-Content "$d\fail.txt") } else { @() }' + #13#10 +
    'foreach ($f in $fail) { if ($f -ne '''' -and $all.Contains($f)) { exit 1 } }' + #13#10 +
    'exit 0' + #13#10;

type
  TEvent = record
    Start: Boolean;
    Ms: Int64;
    Jobs: Integer;
    Text: string;
  end;

{ Parses stub.log lines "START|END <ms> <jobs> <args>". }
function ReadEvents(const pLog: string): TArray<TEvent>;
var
  Lines: TStringList;
  L: string;
  P: TArray<string>;
  E: TEvent;
  Acc: TList<TEvent>;
begin
  Acc:= TList<TEvent>.Create;
  Lines:= TStringList.Create;
  try
    if TFile.Exists(pLog) then Lines.LoadFromFile(pLog);
    for L in Lines do
    begin
      P:= L.Split([' ']);   // Split(.., Count) drops the rest of the line, so split fully and re-join the arguments
      if Length(P) < 4 then Continue;
      E.Start:= P[0] = 'START';
      E.Ms:= StrToInt64(P[1]);
      E.Jobs:= StrToInt(P[2]);
      E.Text:= string.Join(' ', P, 3, Length(P) - 3);
      Acc.Add(E);
    end;
    Result:= Acc.ToArray;
  finally
    Lines.Free;
    Acc.Free;
  end;
end;

{ True when some START line has pText in its arguments. }
function Started(const pLog, pText: string): Boolean;
var
  E: TEvent;
begin
  Result:= False;
  for E in ReadEvents(pLog) do
    if E.Start and E.Text.Contains(pText) then Exit(True);
end;

{ Largest sum of --jobs over children that run at the same time (an END at the same ms as a START is processed first). }
function MaxRunningJobs(const pLog: string): Integer;
var
  Ev: TArray<TEvent>;
  I, Cur: Integer;
begin
  Ev:= ReadEvents(pLog);
  TArray.Sort<TEvent>(Ev, TComparer<TEvent>.Construct(
    function(const A, B: TEvent): Integer
    begin
      Result:= (if A.Ms < B.Ms then -1 else if A.Ms > B.Ms then 1 else 0);
      if Result = 0 then Result:= (if A.Start = B.Start then 0 else if A.Start then 1 else -1);
    end));
  Cur:= 0;
  Result:= 0;
  for I:= 0 to High(Ev) do
  begin
    if Ev[I].Start then Inc(Cur, Ev[I].Jobs) else Dec(Cur, Ev[I].Jobs);
    if Cur > Result then Result:= Cur;
  end;
end;

{ One script run against the stub in pDir; returns the exit code and fills pLog / pSummary. }
function RunScript(const pDir, pFail: string; pCores: Integer; out pLog, pSummary: string; const pSections: string = SECTIONS): Integer;  // dl:ok primitive-obsession@1461 -- REVIEWED 2026-12-24 SELFLZ26: parts of one run, named at the parameter
var
  Out_, Script, Sec: string;
  Res: TDLProcResult;
begin
  TDirectory.CreateDirectory(pDir);
  TFile.WriteAllText(TPath.Combine(pDir, 'stub.ps1'), STUB_PS1, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pDir, 'stub.cmd'), '@echo off'#13#10'pwsh -NoProfile -File "%~dp0stub.ps1" %*'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pDir, 'fail.txt'), pFail + #13#10, TEncoding.ASCII);
  for Sec in ['ORM-a32', 'ORM-b32', 'ORM-c64', 'ORM-d64'] do
    TFile.WriteAllText(TPath.Combine(pDir, Sec + '.db'), '', TEncoding.ASCII);   // present = "has a project DB"; ORM-unk has none
  Out_:= TPath.Combine(pDir, 'out');
  Script:= TDLPaths.Repo('tools\reparse-libraries.ps1');
  Res:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', Script,
    '-Engine', TPath.Combine(pDir, 'stub.cmd'), '-OutDir', Out_, '-WorkDir', pDir, '-Platforms', 'win32,win64',
    '-ProjectsCsv', pSections, '-AllowBusy', '-PollSec', '1', '-SummarySec', '2', '-Cores', IntToStr(pCores)], pDir, RUN_TIMEOUT_MS);
  Result:= Res.ExitCode;
  pLog:= TPath.Combine(pDir, 'stub.log');
  pSummary:= '';
  if TFile.Exists(TPath.Combine(Out_, 'SUMMARY.txt')) then pSummary:= TFile.ReadAllText(TPath.Combine(Out_, 'SUMMARY.txt'));
end;

{ Waits for the summary pFile, then keeps it open the way a plain reader does (others may read, not write) for HOLD_MS; pHeldMs = how long it was held. }
function HoldSummary(const pFile: string; const pHeldMs: PInteger): TThread;
begin
  Result:= TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-24 EARLYBAT26: file handles and Sleep only, each returns a code and raises nothing
    begin
      for var I: Integer:= 1 to RUN_TIMEOUT_MS div HOLD_STEP_MS do  // dl:ok unused-loop-variable@afb7 -- REVIEWED 2026-12-24 SELFLZ26: a bounded wait: the count is the time-out
      begin
        // FileOpen, not a stream: while the script writes the file it answers "invalid" and the loop tries again
        var Reader: THandle:= FileOpen(pFile, fmOpenRead or fmShareDenyWrite);
        if Reader <> INVALID_HANDLE_VALUE then
        begin
          Sleep(HOLD_MS);
          FileClose(Reader);
          pHeldMs^:= HOLD_MS;
          Exit;
        end;
        Sleep(HOLD_STEP_MS);
      end;
    end);
  Result.FreeOnTerminate:= False;
end;

procedure TDLTV171ReparseaSchedulerTest.SetupFixture;
var
  Dummy: string;
begin
  FWork:= TDLWorkDir.New('v171reparsea');
  FLibFailExit:= RunScript(TPath.Combine(FWork, 'libfail'), '--platform win32', SMALL_CORES, FLibFailLog, FLibFailSummary);
  FOkExit:= RunScript(TPath.Combine(FWork, 'ok'), '', SMALL_CORES, FOkLog, Dummy);
  FGrpFailExit:= RunScript(TPath.Combine(FWork, 'grpfail'), 'ORM-c64', SMALL_CORES, FGrpFailLog, FGrpFailSummary);
  RunScript(TPath.Combine(FWork, 'capped'), '', SMALL_CORES, FCappedLog, Dummy);
  RunScript(TPath.Combine(FWork, 'wide'), '', LARGE_CORES, FWideLog, Dummy);
  RunScript(TPath.Combine(FWork, 'unstamped'), '', LARGE_CORES, FUnstampedLog, Dummy, 'ORM-unk,ORM-unk2');   // two sections = a budget of two, so one ended library leaves room
  FHeldMs:= 0;
  var Holder: TThread:= HoldSummary(TPath.Combine(FWork, 'held\out\SUMMARY.txt'), @FHeldMs);
  try
    Holder.Start;
    FHeldExit:= RunScript(TPath.Combine(FWork, 'held'), '', SMALL_CORES, Dummy, FHeldSummary);
    Holder.WaitFor;
  finally
    Holder.Free;
  end;
end;

procedure TDLTV171ReparseaSchedulerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV171ReparseaSchedulerTest.LibraryFailureStartsNothingFurther;
begin
  Assert.AreEqual(1, FLibFailExit, 'a failed library ends the run with exit 1');
  Assert.IsTrue(FLibFailSummary.Contains('REPARSE FAILED: library-win32=1'), 'SUMMARY must name the failed step: ' + FLibFailSummary);
  Assert.IsFalse(Started(FLibFailLog, '--only ORM-'), 'no project group and no remainder may start after a failed library');
  Assert.IsFalse(Started(FLibFailLog, 'index --all --jobs'), 'no catch-up after a failure');
  Assert.IsTrue(Started(FLibFailLog, '--platform win64'), 'the other library had started (it is allowed to finish)');
end;

procedure TDLTV171ReparseaSchedulerTest.ControlWithoutFailureStartsEverything;
begin
  Assert.AreEqual(0, FOkExit, 'no failure: exit 0');
  Assert.IsTrue(Started(FOkLog, '--only ORM-a32,ORM-b32'), 'the win32 group starts');
  Assert.IsTrue(Started(FOkLog, '--only ORM-c64,ORM-d64'), 'the win64 group starts');
  Assert.IsTrue(Started(FOkLog, '--only ORM-unk'), 'the remainder starts');
  Assert.IsTrue(Started(FOkLog, 'index --all --jobs'), 'the catch-up starts');
end;

procedure TDLTV171ReparseaSchedulerTest.ProjectGroupFailureIsNamedAndStopsCatchUp;
begin
  Assert.AreEqual(1, FGrpFailExit, 'a failed project group ends the run with exit 1');
  Assert.IsTrue(FGrpFailSummary.Contains('REPARSE FAILED: projects-win64=1'), 'SUMMARY must name the failed group: ' + FGrpFailSummary);
  Assert.IsTrue(Started(FGrpFailLog, '--only ORM-a32,ORM-b32'), 'the win32 group had run');
  Assert.IsFalse(Started(FGrpFailLog, 'index --all --jobs'), 'no catch-up after a failed group');
end;

procedure TDLTV171ReparseaSchedulerTest.RunningJobsStayWithinCoresMinusTwo;
var
  Peak: Integer;
begin
  Peak:= MaxRunningJobs(FCappedLog);
  Assert.IsTrue(Peak <= SMALL_CAP, Format('running jobs peaked at %d, the cap is cores - 2 = %d', [Peak, SMALL_CAP]));
  Assert.IsTrue(Started(FCappedLog, '--only ORM-unk'), 'the remainder still ran (it waited for budget, it was not dropped)');
end;

procedure TDLTV171ReparseaSchedulerTest.ControlLargeCoresExceedsSmallCap;
var
  Peak: Integer;
begin
  Peak:= MaxRunningJobs(FWideLog);
  Assert.IsTrue(Peak > SMALL_CAP, Format('with -Cores %d the peak %d must exceed %d, else the cap test measures nothing', [LARGE_CORES, Peak, SMALL_CAP]));
end;

procedure TDLTV171ReparseaSchedulerTest.UnstampedProjectsWaitForEveryLibrary;
var
  E: TEvent;
  LibEnds: Integer;
  AtStart: Integer;
begin
  LibEnds:= 0;
  AtStart:= -1;   // libraries that had ended when the project step started; -1 = it never started
  for E in ReadEvents(FUnstampedLog) do
    if E.Text.Contains('--only Library') and not E.Start then Inc(LibEnds)
    else if E.Start and E.Text.Contains('--only ORM-unk') then AtStart:= LibEnds;
  Assert.AreEqual(2, AtStart, 'both libraries must have ended before the unstamped project starts: ' + TFile.ReadAllText(FUnstampedLog, TEncoding.ASCII));
end;

procedure TDLTV171ReparseaSchedulerTest.ReaderOfTheSummaryDoesNotEndTheRun;
begin
  Assert.AreEqual(HOLD_MS, FHeldMs, 'control: the reader did hold SUMMARY.txt');
  Assert.AreEqual(0, FHeldExit, 'a reader of SUMMARY.txt must not end the run');
  Assert.IsTrue(FHeldSummary.TrimRight.EndsWith('REPARSE DONE'), 'the last summary is written after the reader let go: ' + FHeldSummary);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV171ReparseaSchedulerTest);

end.