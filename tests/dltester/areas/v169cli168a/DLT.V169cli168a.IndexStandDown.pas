unit DLT.V169cli168a.IndexStandDown;

/// <summary>L-CTRLPIPE (1.69 CLI168-A): an engine that is INDEXING serves its control pipe at ANY moment --
/// `status` and a stand-down (`shutdown`, what `stop-now` sends) are answered within 2 s even while one big
/// file is being analysed or the post-walk calls stage runs, and the database it leaves is consistent.</summary>
/// <remarks>Process route: the engine (TDLPaths.EngineExe, a copy -- never a deployed one in use) indexes a
/// copy of the tree's src\cli\DRagLint.CLI.pas (~50 s on 1.68.3) into a scratch DB. A sender thread finds the
/// control pipe whose status names that DB, waits for the phase under test (inside the file: 4 s in AND the beat still counts 0 files done; the calls stage: the beat names it), then times `status` and
/// `shutdown` with a 2000 ms deadline. Before the fix both phases answer `busy`: the stand-down was taken only
/// between files (DEC-13's file-transaction gate). Design: lane note CLI168-A\DESIGN.md. Category v169cli168a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Stand-down of an indexing engine inside a long file and inside the calls stage.</summary>
  [TestFixture]
  [Category('v169cli168a')]
  TDLTV169Cli168aIndexStandDownTest = class
  public
    /// <summary>T1: 4 s into the big file, while the beat still counts 0 files done, `status` and the stand-down are answered
    /// within 2 s, the run exits CONTROL_EXIT_STOOD_DOWN, integrity_check is ok and the file in flight left
    /// no row (no files row at all, no files row without symbols).</summary>
    [Test] procedure T1StandDownInsideALongFile;
    /// <summary>T2: while the beat names the calls stage, `status` and the stand-down are answered within 2 s,
    /// the run exits CONTROL_EXIT_STOOD_DOWN, integrity_check is ok, the walked file is kept and the resolver
    /// stamp is absent (the same command re-derives every edge).</summary>
    [Test] procedure T2StandDownInsideTheCallsStage;
    /// <summary>T3: 20 `status` requests sent back to back from two client threads (10 each, one connect
    /// attempt apiece, no retry) are ALL answered: the listener keeps a pipe instance available while it serves.</summary>
    [Test] procedure T3BackToBackRequestsAllAnswered;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Diagnostics,
  System.SyncObjs,
  DRagLint.Core.ControlChannel,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4fs1.Sqlite;

const
  BIG_UNIT = 'src\cli\DRagLint.CLI.LintRun.pas';
  BIG_COPIES = 3;                     { its routines are written that often: 1.7 MB in one file, below the 2 MB limit of the index }
  CONNECT_MS = 200;
  POLL_MS = 100;
  RETRY_MS = 20;
  REPLY_TIMEOUT_MS = 8000;           { a hung reply fails the request well before the run's own timeout }
  ANSWER_LIMIT_MS = 2000;            { the brief's bound for both answers }
  STAND_DOWN_ARG = #9'2000';          { shutdown's graceful deadline, ms }
  INTO_FILE_MS = 4000;                { pipe seen -> well inside the big file. 1.70 FIXMISC: the whole file now takes ~8 s on a quiet machine
                                        (beat n 0 -> 1 at 8.1 s, 1.69.1 and 1.70 engines alike), so the old 11 s landed in the calls
                                        stage and kept the file; the sender also refuses to ask once the beat counts the file done }
  SENDER_GIVE_UP_MS = 240000;
  SPAWN_TIMEOUT_MS = 300000;
  BURST_THREADS = 2;
  BURST_PER_THREAD = 10;
  BEAT_STEP_PART = 2;                 { beat=<seq|action|step|n|total|age-ms> }
  BEAT_DONE_PART = 3;                 { n: files done during the walk }
  CALLS_STEP = 'calls';
  RESOLVER_STAMP_SQL = 'SELECT count(*) FROM schema_meta WHERE key = ''resolver_fingerprint'' AND value <> ''''';

type
  /// <summary>The phase the sender waits for before it asks.</summary>
  TSendAt = (saIntoFacts, saCallsStage, saBurst);

  /// <summary>Finds the control pipe whose status names the DB, waits for the phase, then times status + shutdown.</summary>
  TTimedStandDownSender = class(TThread)
  private
    FDb: string;
    FAt: TSendAt;
    FStatusMs: Int64;
    FStopMs: Int64;
    FStatusReply: string;
    FStopReply: string;
    FNote: string;
    FSent: Boolean;
    FBurstOk: Integer;
    FBurstErr: string;
    procedure Burst(const pPipe: string);
    procedure NoteBurstError(const pText: string);
    function FindPipe(out pPipe: string): Boolean;
    function BeatPart(const pPipe: string; pPart: Integer): string;
  protected
    procedure Execute; override;
  public
    constructor Create(const pDb: string; pAt: TSendAt);
    /// <summary>True once the stand-down was sent.</summary>
    property Sent: Boolean read FSent;
    /// <summary>Elapsed ms of the timed status request.</summary>
    property StatusMs: Int64 read FStatusMs;
    /// <summary>Elapsed ms of the stand-down request.</summary>
    property StopMs: Int64 read FStopMs;
    /// <summary>Reply line of the timed status request.</summary>
    property StatusReply: string read FStatusReply;
    /// <summary>Reply line of the stand-down request.</summary>
    property StopReply: string read FStopReply;
    /// <summary>saBurst: how many of the BURST_THREADS * BURST_PER_THREAD status requests were answered.</summary>
    property BurstOk: Integer read FBurstOk;
    /// <summary>saBurst: the first failure's error text.</summary>
    property BurstErr: string read FBurstErr;
    /// <summary>Why the sender gave up, '' when it sent.</summary>
    property Note: string read FNote;
  end;

constructor TTimedStandDownSender.Create(const pDb: string; pAt: TSendAt);
begin
  inherited Create(False);
  FDb:= pDb;
  FAt:= pAt;
end;

function TTimedStandDownSender.FindPipe(out pPipe: string): Boolean;
begin
  pPipe:= '';
  for var Pipe: string in ListControlPipesForThisUser do
  begin
    var Reply, Err: string;
    if ControlRequest(Pipe, CONTROL_MSG_STATUS, CONNECT_MS, Reply, Err) and ContainsText(Reply, FDb) then
    begin
      pPipe:= Pipe;
      Exit(True);
    end;
  end;
  Result:= False;
end;

function TTimedStandDownSender.BeatPart(const pPipe: string; pPart: Integer): string;
begin
  Result:= '';
  var Reply, Err: string;
  if not ControlRequest(pPipe, CONTROL_MSG_STATUS + #9 + CONTROL_STATUS_ARG_BEAT, CONNECT_MS, Reply, Err) then Exit;
  for var Field: string in Reply.Split([#9]) do
    if Field.StartsWith(CONTROL_BEAT_FIELD_PREFIX, True) then
    begin
      var Parts: TArray<string>:= Field.Substring(Length(CONTROL_BEAT_FIELD_PREFIX)).Split(['|']);
      if Length(Parts) > pPart then Result:= Parts[pPart];
    end;
end;

/// <summary>One request, retried while the pipe has no free instance (the listener re-creates its instance after
/// each connection, so a request right after another can find none for a moment); the clock covers every try.</summary>
function TimedRequest(const pPipe, pMessage: string; out pReply: string): Int64;
begin
  var T: TStopwatch:= TStopwatch.StartNew;
  var Err: string;
  repeat
    if ControlRequest(pPipe, pMessage, CONNECT_MS, pReply, Err, REPLY_TIMEOUT_MS) then Exit(T.ElapsedMilliseconds);
    Sleep(RETRY_MS);
  until T.ElapsedMilliseconds > ANSWER_LIMIT_MS;
  pReply:= 'FAILED: ' + Err;
  Result:= T.ElapsedMilliseconds;
end;

procedure TTimedStandDownSender.Burst(const pPipe: string);
begin
  var Workers: TArray<TThread>:= nil;
  for var K: Integer:= 1 to BURST_THREADS do
    Workers:= Workers + [TThread.CreateAnonymousThread(
      procedure
      begin
        try
          for var N: Integer:= 1 to BURST_PER_THREAD do
          begin
            var Reply, Err: string;
            if ControlRequest(pPipe, CONTROL_MSG_STATUS, CONNECT_MS, Reply, Err, REPLY_TIMEOUT_MS)
               and StartsText(CONTROL_REPLY_STATUS, Reply) then TInterlocked.Increment(FBurstOk)
            else NoteBurstError(Err + ' / ' + Reply);
          end;
        except
          on E: Exception do NoteBurstError('burst worker: ' + E.Message);
        end;
      end)];
  for var W: TThread in Workers do
  begin
    W.FreeOnTerminate:= False;
    W.Start;
  end;
  for var W: TThread in Workers do
  begin
    W.WaitFor;
    W.Free;
  end;
end;

procedure TTimedStandDownSender.NoteBurstError(const pText: string);
begin
  TMonitor.Enter(Self);
  try
    if FBurstErr = '' then FBurstErr:= pText;
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure TTimedStandDownSender.Execute;begin
  try
    var Clock: TStopwatch:= TStopwatch.StartNew;
    var Pipe: string;
    while not Terminated and not FindPipe(Pipe) do
    begin
      if Clock.ElapsedMilliseconds > SENDER_GIVE_UP_MS then
      begin
        FNote:= 'no pipe named the DB';
        Exit;
      end;
      Sleep(POLL_MS);
    end;
    if Terminated then Exit;
    var Seen: TStopwatch:= TStopwatch.StartNew;
    case FAt of
      saIntoFacts:
        begin
          while not Terminated and (Seen.ElapsedMilliseconds < INTO_FILE_MS) do Sleep(POLL_MS);
          if not Terminated and (BeatPart(Pipe, BEAT_DONE_PART) <> '0') then
          begin
            FNote:= 'the big file was done before the stand-down (beat n=' + BeatPart(Pipe, BEAT_DONE_PART) + '): the run is too fast for this test';
            Exit;
          end;
        end;
      saCallsStage:
        while not Terminated and not ContainsText(BeatPart(Pipe, BEAT_STEP_PART), CALLS_STEP) do
        begin
          if Clock.ElapsedMilliseconds > SENDER_GIVE_UP_MS then
          begin
            FNote:= 'the beat never named the calls stage';
            Exit;
          end;
          Sleep(POLL_MS);
        end;
      saBurst:
        begin
          Burst(Pipe);
          { then stop it inside the big file, where T1 shows the stand-down is taken at once }
          while not Terminated and (Seen.ElapsedMilliseconds < INTO_FILE_MS) do Sleep(POLL_MS);
        end;
    end;
    if Terminated then
    begin
      FNote:= 'the run ended before the phase under test';
      Exit;
    end;
    FStatusMs:= TimedRequest(Pipe, CONTROL_MSG_STATUS, FStatusReply);
    FStopMs:= TimedRequest(Pipe, CONTROL_MSG_SHUTDOWN + STAND_DOWN_ARG, FStopReply);
    FSent:= True;
  except  // dl:ok try-except-swallowed@3367 -- REVIEWED 2026-12-13 CLI168-A: a test thread must not die silently; Note reaches the Sent assertion message
    on E: Exception do FNote:= 'sender: ' + E.Message;
  end;
end;

{ The text of BIG_UNIT with its routines BIG_COPIES times. }
function BigUnit: string;
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo(BIG_UNIT));
  var First: Integer:= Text.IndexOf(#13#10'function ', Text.IndexOf(#13#10'implementation'#13#10));
  var Last: Integer:= Text.IndexOf(#13#10'initialization'#13#10);
  if (First < 0) or (Last < First) then raise EInvalidOpException.Create('no routines found in ' + BIG_UNIT);
  var Routines: string:= Text.Substring(First, Last - First);
  Result:= Text.Substring(0, First);
  for var I: Integer:= 1 to BIG_COPIES do Result:= Result + Routines;
  Result:= Result + Text.Substring(Last);
end;

/// <summary>Spawns `index` of the big-unit copy, with a sender aimed at pAt; returns the process result.</summary>
function RunWithSender(const pWork: string; pAt: TSendAt; out pSender: TTimedStandDownSender): TDLProcResult;
begin
  var Src: string:= TPath.Combine(pWork, 'src');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, ExtractFileName(BIG_UNIT)), BigUnit, TEncoding.ASCII);
  var Db: string:= TPath.Combine(pWork, 'sd.sqlite');
  pSender:= TTimedStandDownSender.Create(Db, pAt);
  Result:= TDLProcess.Run(TDLPaths.EngineExe, ['index', Src, '--db', Db], pWork, SPAWN_TIMEOUT_MS);
  pSender.Terminate;
  pSender.WaitFor;
end;

/// <summary>The four answer checks both tests share.</summary>
procedure CheckAnswers(const pSender: TTimedStandDownSender; const pR: TDLProcResult);
begin
  System.Writeln(ErrOutput, Format('v169cli168a: status %d ms, stand-down %d ms (%s)', [pSender.StatusMs, pSender.StopMs,
    Copy(pSender.StopReply, 1, Pos(#9, pSender.StopReply + #9) - 1)]));
  Assert.IsTrue(pSender.Sent, 'the sender reached the phase under test and asked: ' + pSender.Note + ' / ' + pR.Both);
  Assert.IsTrue(StartsText(CONTROL_REPLY_STATUS, pSender.StatusReply) and (pSender.StatusMs < ANSWER_LIMIT_MS),
    Format('status answered within %d ms: %d ms, %s', [ANSWER_LIMIT_MS, pSender.StatusMs, pSender.StatusReply]));
  Assert.IsTrue(StartsText(CONTROL_REPLY_EXITING, pSender.StopReply) and (pSender.StopMs < ANSWER_LIMIT_MS),
    Format('stand-down answered exiting within %d ms: %d ms, %s', [ANSWER_LIMIT_MS, pSender.StopMs, pSender.StopReply]));
  Assert.AreEqual(CONTROL_EXIT_STOOD_DOWN, pR.ExitCode, 'the index stood down: ' + pR.Both);
end;

procedure TDLTV169Cli168aIndexStandDownTest.T1StandDownInsideALongFile;
begin
  Assert.IsTrue(TDLPaths.EngineExe <> '', 'engine exe not found (set DLTESTER_ENGINE_EXE)');
  var Work: string:= TDLWorkDir.New('cli168a-t1');
  try
    var Sender: TTimedStandDownSender;
    var R: TDLProcResult:= RunWithSender(Work, saIntoFacts, Sender);
    try
      CheckAnswers(Sender, R);
      var Db: string:= TPath.Combine(Work, 'sd.sqlite');
      Assert.AreEqual('ok', TT4fSqlite.Scalar(Db, 'PRAGMA integrity_check'), 'integrity_check');
      Assert.AreEqual('0', TT4fSqlite.Scalar(Db, 'SELECT count(*) FROM files f WHERE NOT EXISTS ' +
        '(SELECT 1 FROM symbols s WHERE s.file_id = f.id)'), 'no files row without symbols');
      Assert.AreEqual('0', TT4fSqlite.Scalar(Db, 'SELECT count(*) FROM files'), 'the file in flight left no files row');
    finally
      Sender.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV169Cli168aIndexStandDownTest.T2StandDownInsideTheCallsStage;
begin
  Assert.IsTrue(TDLPaths.EngineExe <> '', 'engine exe not found (set DLTESTER_ENGINE_EXE)');
  var Work: string:= TDLWorkDir.New('cli168a-t2');
  try
    var Sender: TTimedStandDownSender;
    var R: TDLProcResult:= RunWithSender(Work, saCallsStage, Sender);
    try
      CheckAnswers(Sender, R);
      var Db: string:= TPath.Combine(Work, 'sd.sqlite');
      Assert.AreEqual('ok', TT4fSqlite.Scalar(Db, 'PRAGMA integrity_check'), 'integrity_check');
      Assert.AreEqual('1', TT4fSqlite.Scalar(Db, 'SELECT count(*) FROM files'), 'the walked file is kept');
      Assert.AreEqual('0', TT4fSqlite.Scalar(Db, RESOLVER_STAMP_SQL), 'the resolver stamp is absent: the next run re-resolves');
    finally
      Sender.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV169Cli168aIndexStandDownTest.T3BackToBackRequestsAllAnswered;
begin
  Assert.IsTrue(TDLPaths.EngineExe <> '', 'engine exe not found (set DLTESTER_ENGINE_EXE)');
  var Work: string:= TDLWorkDir.New('cli168a-t3');
  try
    var Sender: TTimedStandDownSender;
    var R: TDLProcResult:= RunWithSender(Work, saBurst, Sender);
    try
      Assert.IsTrue(Sender.Sent, 'the sender found the pipe and sent: ' + Sender.Note + ' / ' + R.Both);
      Assert.AreEqual(BURST_THREADS * BURST_PER_THREAD, Sender.BurstOk,
        'every back-to-back status request was answered; first failure: ' + Sender.BurstErr);
      Assert.AreEqual(CONTROL_EXIT_STOOD_DOWN, R.ExitCode, 'the run then stood down: ' + R.Both);
    finally
      Sender.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization  TDUnitX.RegisterTestFixture(TDLTV169Cli168aIndexStandDownTest);

end.
