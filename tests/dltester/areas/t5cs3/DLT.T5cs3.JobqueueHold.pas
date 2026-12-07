unit DLT.T5cs3.JobqueueHold;

/// <summary>Twin of tests\plugin\run_jobqueue_hold.ps1 (JobQueueHoldTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.JobQueue.pas): while the engine is held (ide-release) the plugin queue defers its jobs -- deferred, not dropped, coalesced and FIFO, shut down promptly, reported once.</summary>
/// <remarks>12 tests = the program's 12 checks (1, 2a-b, 3, 3b, 4a-b, 5, 7a-b, 6a-b). SAFETY: LOCALAPPDATA points at the fixture's DLT.Temp folder while the program runs, so every HoldEngine / ReleaseEngineHold writes this run's own sentinel, never the user's per-user hold (the runner holds the real one, then runs ide-release --resume). The program frees the shared JobQueue (ShutdownJobQueue, last case). Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_jobqueue_hold.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3JobqueueHoldTest = class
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
    procedure T5cs3JobqueueHoldCheck(const pId: string);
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
  DLT.Temp;

const
  CHECKS = 12;


var
  GWork       : string ;
  GRan        : string ;   { the marker file every job appends to }
  GHookCalls  : Integer;
  GHookText   : string ;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ACond then '' else ' ' + ADetail), ACond);
end;

{ ---- helpers -------------------------------------------------------------- }

procedure ResetMarker;
begin
  if TFile.Exists(GRan) then TFile.Delete(GRan);  // dl:ok stat-gated-destructive@ea12 -- REVIEWED 2026-12-07 DTEST5C: scratch marker file in a DLT.Temp folder; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

{ Lines the marker file holds, in order. Absent file = no lines, which is the
  normal "nothing ran" state and must not raise. }
function MarkerLines: TArray<string>;
var
  L: TStringList;
begin
  SetLength(Result, 0);
  if not TFile.Exists(GRan) then Exit;
  L:= TStringList.Create;
  try
    { A job may be mid-write; a share-denied read here would look like a test
      failure rather than a timing artefact. }
    try L.LoadFromFile(GRan); except Exit; end;  // dl:ok bare-except@8b58, default-encoding-io@8b58, try-except-swallowed@8b58 -- REVIEWED 2026-12-07 DTEST5C: marker-file read racing the job that appends to it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: ASCII marker lines written by cmd echo; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Result:= L.ToStringArray;
  finally
    L.Free;
  end;
end;

function MarkerCount: Integer;
begin
  Result:= Length(MarkerLines);
end;

{ A job whose only effect is to append ATag to the marker file. cmd.exe, not the
  engine: this test is about WHETHER a job starts, never about what it does. }
function MakeMarkerJob(const ATag, AKey: string): TDragLintJob;
begin
  Result:= TDragLintJob.Create;
  Result.Title      := 'marker ' + ATag;
  Result.CoalesceKey:= AKey;
  Result.CmdLine    := Format('cmd.exe /c echo %s>> "%s"', [ATag, GRan]);
  Result.TimeoutMs  := 20000;
end;

{ Poll for a condition instead of sleeping a fixed time: a fixed sleep either
  makes the suite slow or makes it flaky, and on a loaded box it does both. }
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

procedure Hold(ASeconds: Integer);
var
  Err: string;
begin
  if not HoldEngine(ASeconds, Err) then
    raise EInvalidOpException.Create('could not write the engine hold: ' + Err);
end;

procedure Release;
var
  Err: string;
begin
  ReleaseEngineHold(Err);
end;

{ ---- the tests ------------------------------------------------------------ }

{ 1 -- POSITIVE CONTROL. Without this, every "the file did not appear" below is
  equally true of a harness that cannot run a job at all. }
procedure TestRunsWithoutHold;
begin
  Release;
  ResetMarker;
  JobQueue.Enqueue(MakeMarkerJob('one', ''));
  Check('1 positive control: a job runs when nothing is held',
        WaitFor(8000, function: Boolean begin Result:= MarkerCount >= 1 end),  // dl:ok large-magic-number@051b, magic-literal@051b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'the queue never ran a job, so nothing below measures the gate');
end;

{ 2 -- THE FIX. RED before the gate: the file appears in about 0.1 s. }
procedure TestDeferredWhileHeld;
var
  St: TQueueState;
begin
  ResetMarker;
  Hold(6);  // dl:ok magic-literal@6669 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  try
    JobQueue.Enqueue(MakeMarkerJob('held', ''));
    Sleep(2000);  // dl:ok large-magic-number@8843, magic-literal@8843 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('2a the job did NOT run while the engine was held', MarkerCount = 0,
          Format('marker has %d line(s) -- the queue started a job inside a build window', [MarkerCount]));
    St:= JobQueue.GetState;
    { STILL QUEUED, not running and not dropped. Depth is the half that
      distinguishes "deferred" from "silently discarded". }
    Check('2b the job is still pending, and nothing is running',
          (St.QueueDepth = 1) and (not St.Running),
          Format('QueueDepth=%d Running=%s', [St.QueueDepth, BoolToStr(St.Running, True)]));
  finally
    Release;
  end;
end;

{ 3 -- DEFERRED, NOT DROPPED. Continues from 2's queued job: releasing the hold
  must let it run, exactly once. }
procedure TestRunsAfterRelease;
begin
  Release;
  Check('3 the deferred job runs once the hold is released',
        WaitFor(9000, function: Boolean begin Result:= MarkerCount >= 1 end),  // dl:ok large-magic-number@7bec, magic-literal@7bec -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'the job was dropped rather than deferred -- worse than not gating at all');
  Sleep(500);  // dl:ok large-magic-number@b199, magic-literal@b199 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('3b it ran exactly once', MarkerCount = 1,
        Format('marker has %d line(s)', [MarkerCount]));
end;

{ 4 -- COALESCING SURVIVES THE WAIT. Green before the gate; it fences the PEEK
  design. Extract-and-re-queue would run the first job and then the last. }
procedure TestCoalesceUnderHold;
begin
  ResetMarker;
  Hold(4);  // dl:ok magic-literal@d681 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  try
    JobQueue.Enqueue(MakeMarkerJob('c1', 'samekey'));
    JobQueue.Enqueue(MakeMarkerJob('c2', 'samekey'));
    JobQueue.Enqueue(MakeMarkerJob('c3', 'samekey'));
    Sleep(300);  // dl:ok large-magic-number@2f1c, magic-literal@2f1c -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('4a three jobs with one key collapse to one while held',
          JobQueue.GetState.QueueDepth = 1,
          Format('QueueDepth=%d', [JobQueue.GetState.QueueDepth]));
  finally
    Release;
  end;
  WaitFor(9000, function: Boolean begin Result:= MarkerCount >= 1 end);  // dl:ok large-magic-number@bb13, magic-literal@bb13 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Sleep(500);  // dl:ok large-magic-number@b199, magic-literal@b199 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('4b exactly one of them ran, and it is the LAST enqueued',
        (MarkerCount = 1) and (Length(MarkerLines) = 1) and (Trim(MarkerLines[0]) = 'c3'),
        Format('marker: [%s]', [string.Join('|', MarkerLines)]));
end;

{ 5 -- FIFO SURVIVES THE WAIT. Green before the gate; fences a re-queue-at-tail
  design, which would emit B then A. }
procedure TestFifoUnderHold;
var
  Lines: TArray<string>;
begin
  ResetMarker;
  Hold(4);  // dl:ok magic-literal@d681 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  try
    JobQueue.Enqueue(MakeMarkerJob('aaa', 'k-a'));
    JobQueue.Enqueue(MakeMarkerJob('bbb', 'k-b'));
  finally
    Release;
  end;
  WaitFor(12000, function: Boolean begin Result:= MarkerCount >= 2 end);  // dl:ok large-magic-number@5562, magic-literal@5562 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Sleep(500);  // dl:ok large-magic-number@b199, magic-literal@b199 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Lines:= MarkerLines;
  Check('5 deferred jobs keep their order',
        (Length(Lines) = 2) and (Trim(Lines[0]) = 'aaa') and (Trim(Lines[1]) = 'bbb'),
        Format('marker: [%s]', [string.Join('|', Lines)]));
end;

{ 6 -- PROMPT SHUTDOWN. RED before the gate for a different reason: the job runs
  during the destructor's WaitFor because the worker is already inside RunOne.
  After the gate it must ALSO not hang for a whole recheck interval. }
procedure TestPromptShutdown;
var
  SW   : TStopwatch;
  Elaps: Int64     ;
begin
  ResetMarker;
  Hold(30);  // dl:ok magic-literal@9459 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  try
    JobQueue.Enqueue(MakeMarkerJob('shutdown', ''));
    Sleep(400);  // dl:ok large-magic-number@42f6, magic-literal@42f6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    SW:= TStopwatch.StartNew;
    ShutdownJobQueue;
    Elaps:= SW.ElapsedMilliseconds;
    Check('6a shutdown returns promptly even with a job deferred',
          Elaps < 2000,  // dl:ok large-magic-number@6a2b, magic-literal@6a2b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
          Format('took %d ms -- a live hold must not pin IDE unload', [Elaps]));
    Sleep(600);  // dl:ok large-magic-number@b071, magic-literal@b071 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('6b the deferred job never ran', MarkerCount = 0,
          Format('marker has %d line(s)', [MarkerCount]));
  finally
    Release;
  end;
end;

{ 7 -- THE HOOK FIRES ONCE PER EPISODE. A per-wait log would write 24 identical
  lines for one 120 s hold. RED before the gate: the hook does not exist, and a
  compile error counts as RED. }
procedure TestHookOnce;
begin
  ResetMarker;
  GHookCalls:= 0;
  GHookText := '';
  GJobQueueDeferredHook:=
    procedure (AText: string)
    begin
      Inc(GHookCalls);
      if GHookText = '' then GHookText:= AText;
    end;
  try
    Hold(8);  // dl:ok magic-literal@6c9e -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    try
      JobQueue.Enqueue(MakeMarkerJob('hook', 'hookkey'));
      { Longer than one recheck interval (5 s), so a per-wait log would show up
        as two or more calls rather than one. }
      Sleep(7000);  // dl:ok large-magic-number@5dba, magic-literal@5dba -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      Check('7a the deferral was reported exactly once', GHookCalls = 1,
            Format('hook called %d time(s)', [GHookCalls]));
      Check('7b the message names the job and its key',
            (Pos('marker hook', GHookText) > 0) and (Pos('hookkey', GHookText) > 0),  // dl:ok pos-for-contains@4eff -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
            'got: ' + GHookText);
    finally
      Release;
    end;
    WaitFor(9000, function: Boolean begin Result:= MarkerCount >= 1 end);  // dl:ok large-magic-number@bb13, magic-literal@bb13 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  finally
    GJobQueueDeferredHook:= nil;
  end;
end;


/// <summary>The main block of JobQueueHoldTests.dpr.</summary>
procedure RunProgram;
begin
  GWork:= TPath.Combine(GS3Temp, 'drag-lint-jobqueue-hold');
  GRan := TPath.Combine(GWork, 'ran.txt');
  TDirectory.CreateDirectory(GWork);
  try
    TestRunsWithoutHold;
    TestDeferredWhileHeld;
    TestRunsAfterRelease;
    TestCoalesceUnderHold;
    TestFifoUnderHold;
    TestHookOnce;
    { LAST: it destroys the singleton, so nothing may enqueue after it. }
    TestPromptShutdown;
  finally
    { THE SENTINEL IS ONE FILE PER USER (here: this run's own LOCALAPPDATA). }
    Release;
  end;
end;

procedure TDLT5cs3JobqueueHoldTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Temp:= TDLTemp.NewTestDir('TDLT5cs3JobqueueHoldTest', 'program');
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

procedure TDLT5cs3JobqueueHoldTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3JobqueueHoldTest.T5cs3JobqueueHoldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3JobqueueHoldCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3JobqueueHoldTest);

end.