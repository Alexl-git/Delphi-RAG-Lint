unit DLT.T5cs3.JobqueueDbHold;

/// <summary>Twin of tests\plugin\run_jobqueue_db_hold.ps1 (JobQueueDbHoldTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.JobQueue.pas): while the conversion editor lives, the plugin queue holds the reindex / lint-all jobs on the launched project DB and runs every other job.</summary>
/// <remarks>12 tests = the program's 12 checks (1a-d, 2a-d, 3, 4a-c). The marker folder is a DLT.Temp folder; LOCALAPPDATA points at it while the program runs, so the queue's engine-hold gate reads this run's own (empty) sentinel. The program frees the shared JobQueue at the end (ShutdownJobQueue); the next user re-creates it. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_jobqueue_db_hold.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3JobqueueDbHoldTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the ported program once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the program.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3JobqueueDbHoldCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  Winapi.Windows,
  DRagLint.Core.EngineHold,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.JobQueue,
  DLT.Temp,
  DLT.WorkDir;

const
  CHECKS = 12;
  DB_X = 'C:\NoSuch\P1Hold\ProjectX.sqlite';  // dl:ok hardcoded-absolute-path@2323 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  DB_Y = 'C:\NoSuch\P1Hold\ProjectY.sqlite';  // dl:ok hardcoded-absolute-path@8468 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  RUN_WAIT_MS = 9000;
  SETTLE_MS = 1500;

var
  GWork       : string ;
  GRan        : string ;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ACond then '' else ' ' + ADetail), ACond);
end;

function MarkerText: string;
begin
  Result:= '';
  if not TFile.Exists(GRan) then Exit;
  try
    Result:= TDLWorkDir.ReadShared(GRan); { ReadAllText would keep the job's echo out while it reads: the line is then lost for ever }
  except  // dl:ok bare-except@86a2 -- REVIEWED 2026-12-07 DTEST5C: marker-file read racing the job that appends to it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Result:= '';
  end;
end;

function Ran(const ATag: string): Boolean;
begin
  Result:= Pos(ATag, MarkerText) > 0;  // dl:ok pos-for-contains@d03e -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

{ Appends ATag to the marker file. The trailing `rem` carries the --db argument the
  hold reads, exactly where a real engine command line has it. }
function MakeJob(AKind: TJobKind; const ATag, ADb: string): TDragLintJob;
begin
  Result:= TDragLintJob.Create;
  Result.Kind     := AKind;
  Result.Title    := 'marker ' + ATag;
  Result.CmdLine  := Format('cmd.exe /c echo %s>> "%s" & rem --db "%s"', [ATag, GRan, ADb]);
  Result.TimeoutMs:= 20000;
end;

function WaitFor(AMaxMs: Integer; ACond: TFunc<Boolean>): Boolean;
var
  SW: TStopwatch;
begin
  SW:= TStopwatch.StartNew;
  while SW.ElapsedMilliseconds < AMaxMs do
  begin
    if ACond() then Exit(True);
    Sleep(50);  // dl:ok magic-literal@900a -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  end;
  Result:= ACond();
end;

{ 1 -- the parser the predicate keys on. }
procedure TestJobDbArg;
begin
  Check('1a quoted --db', SameText(JobDbArg('"e.exe" index --project "a.dproj" --db "C:\a b\x.sqlite" --platform Win64'), 'C:\a b\x.sqlite'));  // dl:ok hardcoded-absolute-path@1ed1 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('1b bare --db', SameText(JobDbArg('e.exe lint-all --db C:\x.sqlite --out r.txt'), 'C:\x.sqlite'));  // dl:ok hardcoded-absolute-path@80d6 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('1c the FIRST --db wins (lint-all passes the library second)', SameText(JobDbArg('e lint-all --db "C:\p.sqlite" --db "C:\lib.sqlite"'), 'C:\p.sqlite'));  // dl:ok hardcoded-absolute-path@fa09 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('1d no --db', JobDbArg('e.exe info --json') = '');
end;

{ 2 + 3 + 4 -- hold X, queue a reindex on X, then a reindex on Y and a generic job on X. }
procedure TestHoldThenRelease;
var
  St: TQueueState;
begin
  JobQueue.HoldDb(DB_X);
  JobQueue.Enqueue(MakeJob(jkReindex, 'xreindex', DB_X));
  JobQueue.Enqueue(MakeJob(jkLintAll, 'xlintall', LowerCase(DB_X)));
  JobQueue.Enqueue(MakeJob(jkReindex, 'yreindex', DB_Y));
  JobQueue.Enqueue(MakeJob(jkGeneric, 'xgeneric', DB_X));
  Check('2b positive control: a reindex on ANOTHER db runs during the hold',
        WaitFor(RUN_WAIT_MS, function: Boolean begin Result:= Ran('yreindex') end),
        'marker: ' + MarkerText);
  Check('3 a generic job on the held db is not held',
        WaitFor(RUN_WAIT_MS, function: Boolean begin Result:= Ran('xgeneric') end),
        'marker: ' + MarkerText);
  Sleep(SETTLE_MS);
  Check('2a the reindex on the held db did NOT run', not Ran('xreindex'), 'marker: ' + MarkerText);
  Check('2c the lint-all on the held db (other case) did NOT run', not Ran('xlintall'), 'marker: ' + MarkerText);
  St:= JobQueue.GetState;
  Check('2d both held jobs are still pending', St.QueueDepth = 2, Format('depth %d', [St.QueueDepth]));

  JobQueue.ReleaseDb(DB_X);
  Check('4a the held reindex runs once the hold is released',
        WaitFor(RUN_WAIT_MS, function: Boolean begin Result:= Ran('xreindex') end),
        'marker: ' + MarkerText);
  Check('4b and the held lint-all',
        WaitFor(RUN_WAIT_MS, function: Boolean begin Result:= Ran('xlintall') end),
        'marker: ' + MarkerText);
  Check('4c in FIFO order', Pos('xreindex', MarkerText) < Pos('xlintall', MarkerText), 'marker: ' + MarkerText);
end;


/// <summary>The main block of JobQueueDbHoldTests.dpr.</summary>
procedure RunProgram;
begin
  GWork:= TPath.Combine(GS3Temp, 'drag-lint-jobqueue-dbhold-' + IntToStr(GetCurrentProcessId));
  GRan := TPath.Combine(GWork, 'ran.txt');
  TDirectory.CreateDirectory(GWork);
  try
    TestJobDbArg;
    TestHoldThenRelease;
  finally
    ShutdownJobQueue;
  end;
end;

procedure TDLT5cs3JobqueueDbHoldTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Temp:= TDLTemp.NewTestDir('TDLT5cs3JobqueueDbHoldTest', 'program');
  GS3Rec:= FRec;
  try
    var SavedLad: string:= GetEnvironmentVariable('LOCALAPPDATA');
    SetEnvironmentVariable('LOCALAPPDATA', PChar(GS3Temp));
    try
      RunProgram;
    finally
      SetEnvironmentVariable('LOCALAPPDATA', PChar(SavedLad));
    end;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3JobqueueDbHoldTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3JobqueueDbHoldTest.T5cs3JobqueueDbHoldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3JobqueueDbHoldCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3JobqueueDbHoldTest);

end.