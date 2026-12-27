unit DLT.T5cs3.LspNonblocking;

/// <summary>Twin of tests\plugin\run_lsp_nonblocking.ps1: whatever gets stuck in the engine must not make the IDE stuck. LspNonBlockingTests.dpr linked in-process over the plugin LSP client, write queue, hover gate, code-lens / structure caches, CLI async runner and refactor form, plus the runner's 23 W source pins of the IDE wiring.</summary>
/// <remarks>The fake engine is DLTester1.exe itself: this unit's initialization answers the verbs surface / query / outline / rename / hang (the program's FakeEngineMain) and ends the process before DUnitX starts. DRAGLINT_PLUGIN_LOG_DIR points at the fixture's DLT.Temp folder while the program runs (the runner's H06 rule). Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_lsp_nonblocking.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3LspNonblockingTest = class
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
    procedure T5cs3LspNonblockingCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.SyncObjs,
  System.Generics.Collections,
  System.Types,
  Winapi.Windows,
  DragLint.Plugin.LspWriteQueue,
  DragLint.Plugin.LspClient,
  DragLint.Plugin.HoverGate,
  DragLint.Plugin.CodeLensCache,
  DragLint.Plugin.StructureCache,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.CliAsync,
  DragLint.Plugin.RefactorRun,
  DragLint.Plugin.RefactorForm,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Temp;

const
  CHECKS = 117;
  FAKE_SLOW_ENV = 'DLT_T5CS3_FAKE_SLOW_MS';
  BIG_FRAME   = 64 * 1024;
  PIPE_BUFFER = 4096;
  BLOCK_LIMIT_MS = 500;   { "never blocks" = returns well inside this }
  JOIN_LIMIT_MS  = 3000;  { a worker that is not back by now is blocked }
  LATE_REPLY_MS  = 700;   { the fake engine's delay before answering 'late' }
  FAKE_SLOW_MS   = 1500;  { the fake drag-lint's think time per spawned run }
  LATE_WAIT_MS   = 15000; { how long H / K / R pump for the late answer }
  FAKE_HANG_MS   = 60000; { the fake 'hang' verb's silence }
  HANG_STALL_MS  = 1500;  { R3's stall budget }

var
  { Set when the write queue BLOCKED (W1). Every later pipe test would then
    hang the harness on its first write, so they are reported, not run. }
  GQueueBlocked: Boolean;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ACond then '' else ' ' + ADetail), ACond);
end;

function Frame(ASize: Integer): TBytes;
begin
  SetLength(Result, ASize);
  FillChar(Result[0], ASize, Ord('x'));
end;

{ Runs AProc on a worker; True when it returned within ALimitMs. A worker that
  did not is abandoned (it is blocked -- that IS the failure being reported). }
function RunsWithin(ALimitMs: Cardinal; const AProc: TProc; out AElapsedMs: UInt64): Boolean;
var
  T : TThread;
  T0: UInt64 ;
begin
  T0:= GetTickCount64;
  T:= TThread.CreateAnonymousThread(AProc);
  T.FreeOnTerminate:= False;
  T.Start;
  Result:= WaitForSingleObject(T.Handle, ALimitMs) = WAIT_OBJECT_0;
  AElapsedMs:= GetTickCount64 - T0;
  if Result then T.Free;  // dl:ok unprotected-object-free@cdfe -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

{ What the message loop of RAD Studio does in one turn: the calls of the threads, then the window messages. }
procedure PumpOnce(AMs: Integer);
var
  Msg: TMsg;
begin
  CheckSynchronize(AMs);
  while PeekMessage(Msg, 0, 0, 0, PM_REMOVE) do
  begin
    TranslateMessage(Msg);
    DispatchMessage(Msg);
  end;
end;

procedure Pump(AMs: Cardinal);
var
  T0: UInt64;
begin
  T0:= GetTickCount64;
  repeat
    PumpOnce(10);  // dl:ok magic-literal@0b14 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  until GetTickCount64 - T0 >= AMs;
end;

{ ---- W: write queue ---- }

procedure TestQueueNeverBlocks;
var
  R, W   : THandle;
  Q      : TDLLspWriteQueue;
  Ms     : UInt64;
  Ok     : Boolean;
  Queued : Integer;
begin
  Win32Check(CreatePipe(R, W, nil, PIPE_BUFFER));
  Q:= TDLLspWriteQueue.Create(W, 8, nil);  // dl:ok magic-literal@c247, object-leak@c247 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts (on success the object lives until the child process ends, by design)
  Queued:= 0;
  { 50 x 64 KB into a 4 KB pipe NOBODY reads: the old blocking write froze on
    the first frame. }
  Ok:= RunsWithin(JOIN_LIMIT_MS,
    procedure
    begin
      for var I:= 1 to 50 do  // dl:ok magic-literal@288a -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        if Q.Enqueue(Frame(BIG_FRAME)) then Inc(Queued);
    end, Ms);
  Check('W1 50 Enqueue calls into an unread pipe return (no block)', Ok and (Ms < BLOCK_LIMIT_MS), Format('ok=%s ms=%d', [BoolToStr(Ok, True), Ms]));
  if not Ok then
  begin
    GQueueBlocked:= True;
    Exit; { blocked: nothing below is meaningful, and Q is in use }
  end;
  Check('W2 the queue is bounded: frames beyond capacity are dropped, not waited for', (Q.Dropped > 0) and (Q.PendingCount <= 8),  // dl:ok magic-literal@5325 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Format('dropped=%d pending=%d queued=%d', [Q.Dropped, Q.PendingCount, Queued]));
  Sleep(300);  // dl:ok large-magic-number@2f1c, magic-literal@2f1c -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('W3 WriteStalledMs reports the writer blocked in the full pipe', Q.WriteStalledMs >= 200, Format('stalled=%d', [Q.WriteStalledMs]));  // dl:ok large-magic-number@3db7, magic-literal@3db7 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Ok:= RunsWithin(JOIN_LIMIT_MS, procedure begin Q.Free; end, Ms);  // dl:ok unprotected-object-free@8bcc -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('W4 Destroy returns while the writer is blocked in WriteFile', Ok, Format('ms=%d', [Ms]));
  CloseHandle(R);
  CloseHandle(W);
end;

procedure TestQueueCoalesces;
var
  R, W: THandle;
  Q   : TDLLspWriteQueue;
  Ms  : UInt64;
begin
  Win32Check(CreatePipe(R, W, nil, PIPE_BUFFER));
  Q:= TDLLspWriteQueue.Create(W, 16, nil);  // dl:ok magic-literal@f5a7 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Q.Enqueue(Frame(BIG_FRAME));      { the writer takes this one and blocks on it }
  Sleep(200);  // dl:ok large-magic-number@6bbf, magic-literal@6bbf -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Q.Enqueue(Frame(10), 'didChange|file:///a.pas');  // dl:ok magic-literal@ab40 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Q.Enqueue(Frame(20), 'didChange|file:///a.pas');  // dl:ok magic-literal@7483 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Q.Enqueue(Frame(30), 'didChange|file:///a.pas');  // dl:ok magic-literal@5358 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('W5 three didChange for one document coalesce into one waiting frame', Q.PendingCount = 1, Format('pending=%d', [Q.PendingCount]));
  Q.Enqueue(Frame(10), 'didChange|file:///b.pas');  // dl:ok magic-literal@9f92 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Q.Enqueue(Frame(10));  // dl:ok magic-literal@a53c -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('W6 a different key and an unkeyed frame queue separately', Q.PendingCount = 3, Format('pending=%d', [Q.PendingCount]));  // dl:ok magic-literal@c14a -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  RunsWithin(JOIN_LIMIT_MS, procedure begin Q.Free; end, Ms);  // dl:ok unprotected-object-free@dba5 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  CloseHandle(R);
  CloseHandle(W);
end;

{ ---- C: client over pipes with a fake engine ---- }

type
  TFakeEngine = class(TThread)
    private
      FIn       : THandle;           { reads what the client writes }
      FOut      : THandle;           { writes what the client reads }
      FLock     : TCriticalSection;
      FSeen     : TStringList;       { "method|id|cancelId" per frame }
      FReadGate : TEvent;            { reset = stop reading stdin }
      FDie      : Boolean;
      function ReadFrame(out AJson: string): Boolean;
      procedure Reply(AId: Integer; const AMethod: string);
    protected
      procedure Execute; override;
    public
      constructor Create(AIn, AOut: THandle);
      destructor Destroy; override;
      function Seen: string;
      { Ends the engine thread: the 'engine died' half of the teardown test. }
      procedure Kill;
      property ReadGate: TEvent read FReadGate;
  end;

constructor TFakeEngine.Create(AIn, AOut: THandle);
begin
  FIn:= AIn;
  FOut:= AOut;
  FLock:= TCriticalSection.Create;
  FSeen:= TStringList.Create;
  FReadGate:= TEvent.Create(nil, True, True, '');
  FreeOnTerminate:= False;
  inherited Create(False);
end;

destructor TFakeEngine.Destroy;
begin
  inherited;
  FReadGate.Free;
  FSeen.Free;
  FLock.Free;
end;

procedure TFakeEngine.Kill;
begin
  FDie:= True;
  FReadGate.SetEvent;
  repeat
    CancelSynchronousIo(Handle);   { a read already blocked returns }
  until WaitForSingleObject(Handle, 20) = WAIT_OBJECT_0;  // dl:ok magic-literal@0662 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

function TFakeEngine.Seen: string;
begin
  FLock.Enter;
  try
    Result:= FSeen.CommaText;
  finally
    FLock.Leave;
  end;
end;

function TFakeEngine.ReadFrame(out AJson: string): Boolean;  // dl:ok out-param-not-set@2f0a -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
var
  Ch : Byte;
  N  : DWORD;
  Hdr: AnsiString;
  Len: Integer;
  B  : TBytes;
  Got: Integer;
begin
  Result:= False;
  Hdr:= '';
  repeat
    if not ReadFile(FIn, Ch, 1, N, nil) or (N = 0) then Exit;
    Hdr:= Hdr + AnsiChar(Ch);  // dl:ok concat-in-loop@2eb7 -- REVIEWED 2026-12-07 DTEST5C: a handful of frames; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  until (Length(Hdr) >= 4) and (Copy(Hdr, Length(Hdr) - 3, 4) = #13#10#13#10);  // dl:ok magic-literal@c772 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Len:= StrToIntDef(Trim(Copy(string(Hdr), Pos(':', string(Hdr)) + 1, Pos(#13, string(Hdr)) - Pos(':', string(Hdr)) - 1)), 0);
  SetLength(B, Len);
  Got:= 0;
  while Got < Len do
  begin
    if not ReadFile(FIn, B[Got], Len - Got, N, nil) or (N = 0) then Exit;
    Inc(Got, N);
  end;
  AJson:= TEncoding.UTF8.GetString(B);
  Result:= True;
end;

procedure TFakeEngine.Reply(AId: Integer; const AMethod: string);
var
  Body: TBytes;
  All : TBytes;
  N   : DWORD;
begin
  Body:= TEncoding.UTF8.GetBytes(Format('{"jsonrpc":"2.0","id":%d,"result":{"echo":"%s"}}', [AId, AMethod]));
  All:= TEncoding.ASCII.GetBytes(Format('Content-Length: %d'#13#10#13#10, [Length(Body)])) + Body;
  WriteFile(FOut, All[0], Length(All), N, nil);  // dl:ok ignored-must-use-result@1858 -- REVIEWED 2026-12-07 DTEST5C: test setup call ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; a failure shows as the failed check that follows
end;

procedure TFakeEngine.Execute;
var
  Js : string;
  V  : TJSONValue;
  M  : string;
  Id : Integer;
  CId: Integer;
begin
  try
    while True do
    begin
      FReadGate.WaitFor(INFINITE);
      if FDie then Exit;
      if not ReadFrame(Js) then Exit;
      V:= TJSONObject.ParseJSONValue(Js);
      try
        if not (V is TJSONObject) then Continue;  // dl:ok is-not-operator@0d1b -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        M := TJSONObject(V).GetValue<string>('method', '');
        Id:= TJSONObject(V).GetValue<Integer>('id', 0);
        CId:= 0;
        if M = '$/cancelRequest' then CId:= TJSONObject(V).GetValue<Integer>('params.id', 0);
        FLock.Enter;
        try
          FSeen.Add(Format('%s|%d|%d', [M, Id, CId]));
        finally
          FLock.Leave;
        end;
        { 'slow' and 'draglint/callerCounts' are never answered: the engine is
          "still working on it" (a foreground and a background request).
          'late' is answered LATE_REPLY_MS after it arrived -- past its budget. }
        if (Id > 0) and (M = 'late') then Sleep(LATE_REPLY_MS);
        if (Id > 0) and (M <> 'slow') and (M <> 'draglint/callerCounts') then Reply(Id, M);
      finally
        V.Free;
      end;
    end;
  except
    on E: Exception do OutputDebugString(PChar('fake engine: ' + E.Message));  // dl:ok outputdebugstring@d863 -- REVIEWED 2026-12-07 DTEST5C: the fake engine thread's last-resort report (the program wrote it to the console, which this thread may not own)
  end;
end;

type
  TRig = record
    Client: TDragLintLspClient;
    Engine: TFakeEngine;
    InR, InW, OutR, OutW: THandle;
  end;

function OpenRig: TRig;
begin
  Win32Check(CreatePipe(Result.InR , Result.InW , nil, PIPE_BUFFER));
  Win32Check(CreatePipe(Result.OutR, Result.OutW, nil, PIPE_BUFFER));
  Result.Engine:= TFakeEngine.Create(Result.InR, Result.OutW);
  Result.Client:= TDragLintLspClient.Create;
  Result.Client.AttachPipes(Result.InW, Result.OutR);
end;

procedure CloseRig(var ARig: TRig);
var
  Ms: UInt64;
  C : TDragLintLspClient;
begin
  ARig.Engine.ReadGate.SetEvent;
  CloseHandle(ARig.OutW);             { client reader sees EOF }
  C:= ARig.Client;
  { Stop closes InW / OutR; the engine then reads EOF and exits. }
  if not RunsWithin(JOIN_LIMIT_MS, procedure begin C.Free; end, Ms) then
    Check('C-teardown client Free returned', False, Format('ms=%d', [Ms]));
  ARig.Engine.WaitFor;
  ARig.Engine.Free;
  CloseHandle(ARig.InR);
end;

procedure TestAsyncReply;
var
  Rig   : TRig;
  Got   : Integer;
  GotSt : TDLLspReplyStatus;
  Echo  : string;
  Id    : Integer;
  Thread: TThreadID;
begin
  Rig:= OpenRig;
  try
    Got:= 0;
    Thread:= 0;
    Id:= Rig.Client.RequestAsync('draglint/hoverBundle', nil, 5000,  // dl:ok large-magic-number@e169 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
      begin
        Got  := AId;
        GotSt:= AStatus;
        Thread:= GetCurrentThreadId;
        if AReply <> nil then Echo:= AReply.GetValue<string>('result.echo', '');
      end);
    Check('C1 RequestAsync returns an id at once', Id > 0);
    Pump(1000);  // dl:ok magic-literal@9491 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('C2 the answer is delivered to the callback with its id and lrsResult', (Got = Id) and (GotSt = lrsResult) and (Echo = 'draglint/hoverBundle'),
      Format('got=%d echo=%s', [Got, Echo]));
    Check('C3 ... on the main thread', Thread = MainThreadID);
  finally
    CloseRig(Rig);
  end;
end;

procedure TestSupersededDropped;
var
  Rig       : TRig;
  RanA, RanB: Boolean;
  IdA, IdB  : Integer;  // dl:ok write-only-local@60b1 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  IdC       : Integer;
  RanC      : Boolean;
begin
  Rig:= OpenRig;
  try
    RanA:= False;
    RanB:= False;
    RanC:= False;
    IdA:= Rig.Client.RequestAsync('draglint/hoverBundle', nil, 5000,  // dl:ok large-magic-number@b222 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue) begin RanA:= True; end);
    { The mouse moved on: hover A is superseded by hover B. }
    Rig.Client.CancelRequest(IdA);
    IdB:= Rig.Client.RequestAsync('draglint/hoverBundle', nil, 5000,  // dl:ok large-magic-number@719c -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue) begin RanB:= True; end);
    Pump(1000);  // dl:ok magic-literal@9491 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('C4 a superseded (cancelled) hover never reaches its callback, though the engine answered it', not RanA);
    Check('C5 the request that superseded it does', RanB);
    Check('C6 the engine was sent $/cancelRequest for the superseded id', Pos(Format('$/cancelRequest|0|%d', [IdA]), Rig.Engine.Seen) > 0, Rig.Engine.Seen);  // dl:ok pos-for-contains@4442 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

    { Cancelled AFTER its answer arrived but BEFORE the main thread ran it. }
    IdC:= Rig.Client.RequestAsync('draglint/hoverBundle', nil, 5000,  // dl:ok large-magic-number@d795 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue) begin RanC:= True; end);
    var T0: UInt64:= GetTickCount64;
    while (Rig.Client.OutstandingCount > 0) and (GetTickCount64 - T0 < JOIN_LIMIT_MS) do Sleep(10); { answer dispatched, not yet run }  // dl:ok magic-literal@51cd -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Rig.Client.CancelRequest(IdC);
    Pump(500);  // dl:ok large-magic-number@050b, magic-literal@050b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('C7 a request cancelled while its answer is already queued is still dropped', (IdC > 0) and not RanC);
  finally
    CloseRig(Rig);
  end;
end;

procedure TestTimeoutBusyStuck;
var
  Rig  : TRig;
  St   : TDLLspReplyStatus;
  Ran  : Boolean;
  Id   : Integer;
begin
  Rig:= OpenRig;
  try
    Rig.Client.BusyAfterMs := 200;
    Rig.Client.StuckAfterMs:= 600;
    Check('C8 an idle client is neither busy nor stuck', (not Rig.Client.IsBusy) and (not Rig.Client.IsStuck));
    Ran:= False;
    Id:= Rig.Client.RequestAsync('slow', nil, 300,  // dl:ok large-magic-number@6390 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
      begin
        Ran:= True;
        St:= AStatus;
      end);
    Pump(800);  // dl:ok large-magic-number@3f02, magic-literal@3f02 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('C9 an unanswered request times out to lrsTimeout', Ran and (St = lrsTimeout));
    { owner ruling 2026-11-01: a request past its budget is LATE, not dead --
      the engine keeps working on it and nothing tells it to stop. }
    Check('C10 ... and the engine is NOT sent $/cancelRequest for it', Pos(Format('$/cancelRequest|0|%d', [Id]), Rig.Engine.Seen) = 0, Rig.Engine.Seen);  // dl:ok pos-for-contains@fdd7 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('C11 IsBusy while the engine still owes that answer', Rig.Client.IsBusy);
    Check('C12 IsStuck once the engine has been silent past StuckAfterMs', Rig.Client.IsStuck);
  finally
    CloseRig(Rig);
  end;
end;

{ 1.40 heartbeat (owner design 2026-11-01): once the engine answers a heartbeat,
  its STATUS changing is progress and nothing else is. An engine silent on stdio
  whose status keeps moving is slow, not stuck; one that keeps answering with a
  frozen status is stuck. NoteEngineBeat is what the ticker calls with each
  answer of the heartbeat pipe; a bare-pipe rig has no pid, so the test calls it. }
procedure TestHeartbeatStuck;
var
  Rig: TRig;
  Seq: Int64;
  T0 : UInt64;
begin
  Rig:= OpenRig;
  try
    Rig.Client.StuckAfterMs:= 600;
    Rig.Client.RequestAsync('slow', nil, 60000,  // dl:ok large-magic-number@75d0 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue) begin end);
    Seq:= 0;
    T0:= GetTickCount64;
    while GetTickCount64 - T0 < 1500 do  // dl:ok large-magic-number@7a29, magic-literal@7a29 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    begin
      Inc(Seq);
      Rig.Client.NoteEngineBeat(Seq, 'index: parse ' + IntToStr(Seq));
      Sleep(150);  // dl:ok large-magic-number@d585, magic-literal@d585 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    end;
    Check('HB1 an engine silent on stdio for 2.5x StuckAfterMs whose status ADVANCES is not stuck', not Rig.Client.IsStuck);
    Check('HB2 EngineBeatText shows its last status', Rig.Client.EngineBeatText = 'index: parse ' + IntToStr(Seq), Rig.Client.EngineBeatText);
    T0:= GetTickCount64;
    while GetTickCount64 - T0 < 1000 do  // dl:ok magic-literal@d53b -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    begin
      Rig.Client.NoteEngineBeat(Seq, 'index: parse ' + IntToStr(Seq)); { answers, but the status is frozen }
      Sleep(150);  // dl:ok large-magic-number@d585, magic-literal@d585 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    end;
    Check('HB3 an engine that keeps answering with a FROZEN status is stuck after StuckAfterMs', Rig.Client.IsStuck);
  finally
    CloseRig(Rig);
  end;
end;

{ fix/late-results (owner ruling 2026-11-01): an answer that arrives after the
  budget is DELIVERED, after the lrsTimeout notice -- never dropped. A request
  superseded (CancelRequest) after its notice still never sees its answer. }
procedure TestLateResultDelivered;
var
  Rig      : TRig;
  Statuses : string;
  Echo     : string;
  Id, IdS  : Integer;
  RanS     : Integer;
begin
  Rig:= OpenRig;
  try
    Statuses:= '';
    Echo:= '';
    Id:= Rig.Client.RequestAsync('late', nil, 200,  // dl:ok large-magic-number@aab8 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue)
      begin
        Statuses:= Statuses + IntToStr(Ord(AStatus));
        if AReply <> nil then Echo:= AReply.GetValue<string>('result.echo', '');
      end);
    Pump(LATE_REPLY_MS + 800);  // dl:ok large-magic-number@2049, magic-literal@2049 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('L1 a late answer reaches the callback after the lrsTimeout notice (timeout, then result)',
      Statuses = IntToStr(Ord(lrsTimeout)) + IntToStr(Ord(lrsResult)), 'statuses=' + Statuses);
    Check('L2 ... carrying the engine''s answer', Echo = 'late', 'echo=' + Echo);
    Check('L3 ... and the engine was never told to cancel it', Pos(Format('$/cancelRequest|0|%d', [Id]), Rig.Engine.Seen) = 0, Rig.Engine.Seen);  // dl:ok pos-for-contains@0b95 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('L4 nothing is owed once it answered', Rig.Client.OutstandingCount = 0, IntToStr(Rig.Client.OutstandingCount));

    RanS:= 0;
    IdS:= Rig.Client.RequestAsync('late', nil, 200,  // dl:ok large-magic-number@d5fc -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      procedure(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue) begin Inc(RanS); end);
    Pump(400);                          { the notice has run }  // dl:ok large-magic-number@dde8, magic-literal@dde8 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Rig.Client.CancelRequest(IdS);      { superseded by a newer request }
    Pump(LATE_REPLY_MS + 400);  // dl:ok large-magic-number@db74, magic-literal@db74 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('L5 a request superseded after its notice never sees its late answer', RanS = 1, 'calls=' + IntToStr(RanS));
  finally
    CloseRig(Rig);
  end;
end;

procedure TestNotifyWhenEngineStopsReading;
var
  Rig: TRig;
  Ms : UInt64;
  Ok : Boolean;
  C  : TDragLintLspClient;
  Big: TJSONObject;
begin
  Rig:= OpenRig;
  try
    Rig.Client.BusyAfterMs:= 200;
    Rig.Engine.ReadGate.ResetEvent;   { the engine stops reading stdin }
    Sleep(50);  // dl:ok magic-literal@900a -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    C:= Rig.Client;
    Big:= TJSONObject.Create;
    try
      Big.AddPair('text', StringOfChar('x', BIG_FRAME));
      { The didChange path: a full buffer per call, the shape that used to freeze
        the IDE once the pipe filled. Run on the MAIN thread, like the IDE. }
      var B: TJSONObject:= Big;
      Ok:= RunsWithin(JOIN_LIMIT_MS,
        procedure
        begin
          for var I:= 1 to 40 do C.Notify('textDocument/didChange', B, 'didChange|x');  // dl:ok large-magic-number@1e66, magic-literal@1e66 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
          for var I:= 1 to 40 do C.Notify('textDocument/didSave', B);  // dl:ok large-magic-number@c291, magic-literal@c291 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        end, Ms);
      Check('C13 80 x 64 KB notifications return while the engine reads nothing', Ok and (Ms < BLOCK_LIMIT_MS), Format('ok=%s ms=%d', [BoolToStr(Ok, True), Ms]));
    finally
      Big.Free;
    end;
    Sleep(400);  // dl:ok large-magic-number@42f6, magic-literal@42f6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('C14 IsBusy sees the stdin writer stalled', Rig.Client.IsBusy);
    Ok:= RunsWithin(JOIN_LIMIT_MS, procedure begin C.Stop; end, Ms);
    Check('C15 Stop returns while the writer is blocked on the full pipe', Ok, Format('ms=%d', [Ms]));
  finally
    CloseRig(Rig);
  end;
end;

{ ---- B: busy accounting (whole-branch review 2026-10-29) ---- }

procedure TestSendFailureNotOutstanding;
var
  C : TDragLintLspClient;
  R : TJSONValue;
begin
  { No pipes attached: SendRequestFrame fails. The id must not stay
    "outstanding", or IsBusy / IsStuck latch and the watchdog restarts an
    engine that was never asked anything. }
  C:= TDragLintLspClient.Create;
  try
    C.BusyAfterMs := 50;
    C.StuckAfterMs:= 100;
    R:= C.Request('textDocument/hover', nil, 50);
    Check('B1 a sync Request whose frame could not be sent returns nil', R = nil);
    R.Free;
    Check('B2 ... and leaves nothing outstanding', C.OutstandingCount = 0, Format('outstanding=%d', [C.OutstandingCount]));
    Sleep(200);  // dl:ok large-magic-number@6bbf, magic-literal@6bbf -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('B3 ... so the client is neither busy nor stuck afterwards', (not C.IsBusy) and (not C.IsStuck));
  finally
    C.Free;
  end;
end;

procedure TestBackgroundNotBusy;
var
  Rig: TRig;
begin
  Rig:= OpenRig;
  try
    Rig.Client.BusyAfterMs := 200;
    Rig.Client.StuckAfterMs:= 60000;
    Rig.Client.RequestAsync('draglint/callerCounts', nil, 60000, nil);  // dl:ok large-magic-number@8a87 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Pump(400);  // dl:ok large-magic-number@dde8, magic-literal@dde8 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('B7 PREMISE the background request is still outstanding', Rig.Client.OutstandingCount = 1, Format('outstanding=%d', [Rig.Client.OutstandingCount]));
    Check('B8 an old outstanding BACKGROUND request does not make the client busy (hover still asks)', not Rig.Client.IsBusy);
    Rig.Client.RequestAsync('slow', nil, 60000, nil);  // dl:ok large-magic-number@84e0 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Pump(400);  // dl:ok large-magic-number@dde8, magic-literal@dde8 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('B9 CONTROL an old outstanding foreground request does', Rig.Client.IsBusy);
  finally
    CloseRig(Rig);
  end;
end;

{ ---- T: teardown is bounded (coordinator addition, 2026-10-29) ----  After an engine death RAD Studio took minutes to exit. Free must finish
  inside the 2 s stop budget (+ slack) whether the engine is deaf (alive, not
  reading stdin, never writing stdout: writer AND reader both blocked) or dead
  (both pipe ends gone). }

procedure TestTeardownBudget;
const
  TEARDOWN_LIMIT_MS = 2500;
var
  Rig : TRig;
  C   : TDragLintLspClient;
  Ms  : UInt64;
  Ok  : Boolean;
  Big : TJSONObject;
begin
  { Deaf engine: reads nothing, answers nothing, keeps both pipes open. }
  Rig:= OpenRig;
  Rig.Engine.ReadGate.ResetEvent;
  Sleep(50);  // dl:ok magic-literal@900a -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  C:= Rig.Client;
  Big:= TJSONObject.Create;
  try
    Big.AddPair('text', StringOfChar('x', BIG_FRAME));
    C.Notify('textDocument/didChange', Big);
    C.RequestAsync('slow', nil, 60000, nil);  // dl:ok large-magic-number@2d21 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  finally
    Big.Free;
  end;
  Sleep(200);  // dl:ok large-magic-number@6bbf, magic-literal@6bbf -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Ok:= RunsWithin(JOIN_LIMIT_MS + JOIN_LIMIT_MS, procedure begin C.Free; end, Ms);
  Check('T1 Free of a client whose engine is deaf returns inside the stop budget', Ok and (Ms < TEARDOWN_LIMIT_MS), Format('ms=%d', [Ms]));
  Rig.Engine.ReadGate.SetEvent;
  CloseHandle(Rig.OutW);
  Rig.Engine.WaitFor;
  Rig.Engine.Free;
  CloseHandle(Rig.InR);

  { Dead engine: both of its pipe ends are gone, the next write fails. }
  Rig:= OpenRig;
  C:= Rig.Client;
  { The engine thread ends (its blocked read is cancelled), then both of its
    pipe ends close: reader sees EOF -- the ERROR_BROKEN_PIPE 109 of the
    report -- and the writer's next WriteFile fails. }
  Rig.Engine.Kill;
  CloseHandle(Rig.OutW);
  CloseHandle(Rig.InR);
  C.Notify('textDocument/didSave', nil);
  Sleep(200);  // dl:ok large-magic-number@6bbf, magic-literal@6bbf -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Ok:= RunsWithin(JOIN_LIMIT_MS + JOIN_LIMIT_MS, procedure begin C.Free; end, Ms);
  Check('T2 Free of a client whose engine is dead returns inside the stop budget', Ok and (Ms < TEARDOWN_LIMIT_MS), Format('ms=%d', [Ms]));
  Rig.Engine.Free;
end;

{ ---- G: gate geometry ---- }

procedure TestGate;
const
  H  = 16;      { line height }
  CW = 8;       { char width  }
  TL = 40;      { text left   }
  TOP = 160;    { top of the hovered line }
  ED: HWND = HWND($1234);
  OTHER: HWND = HWND($5678);
  ROW = 7;      { 0-based buffer row of the token }
var
  A: TDLHoverAnchor;
begin
  { Token at columns [4, 10): X span [72, 120). Line band centre 168, +-9.6. }
  A:= DLHoverAnchorFor(ED, TL, CW, TOP, H, 4, 10);  // dl:ok magic-literal@45b4 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  A.Row0:= ROW;
  Check('G1 anchor X span = text left + column * char width', (A.TokenLeftX = 72) and (A.TokenRightX = 120), Format('%d..%d', [A.TokenLeftX, A.TokenRightX]));  // dl:ok large-magic-number@880e, magic-literal@880e -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G2 same window, inside the token, on the line -> show', DLHoverGate(A, ED, Point(90, 168), ROW, 5) = hgvShow);  // dl:ok magic-literal@b5bc -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G3 the first pixel of the token shows', DLHoverGate(A, ED, Point(72, 168), ROW, 5) = hgvShow);  // dl:ok magic-literal@3bfc -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G4 the first pixel AFTER the token does not', DLHoverGate(A, ED, Point(120, 168), ROW, 5) = hgvOffToken);  // dl:ok magic-literal@80aa -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G5 one pixel before the token does not', DLHoverGate(A, ED, Point(71, 168), ROW, 5) = hgvOffToken);  // dl:ok magic-literal@10f6 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G6 another window (Project Manager) -> discard', DLHoverGate(A, OTHER, Point(90, 168), ROW, 5) = hgvOtherWindow);  // dl:ok magic-literal@704c -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G7 window under the cursor 0 -> discard', DLHoverGate(A, 0, Point(90, 168), ROW, 5) = hgvOtherWindow);  // dl:ok magic-literal@5010 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  { centre 168; 0.6 * 16 = 9.6 -> Y in [158.4, 177.6] }
  Check('G8 Y = centre + 9 (inside 0.6 line heights) shows', DLHoverGate(A, ED, Point(90, 177), ROW, 5) = hgvShow);  // dl:ok magic-literal@913d -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G9 Y = centre - 9 shows', DLHoverGate(A, ED, Point(90, 159), ROW, 5) = hgvShow);  // dl:ok magic-literal@df6e -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G10 Y = centre + 10 (next line) -> discard', DLHoverGate(A, ED, Point(90, 178), ROW, 5) = hgvOffLine);  // dl:ok magic-literal@26fd -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G11 Y = centre - 10 (previous line) -> discard', DLHoverGate(A, ED, Point(90, 158), ROW, 5) = hgvOffLine);  // dl:ok magic-literal@5e0a -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G12 window is checked before geometry', DLHoverGate(A, OTHER, Point(0, 0), ROW, 5) = hgvOtherWindow);  // dl:ok magic-literal@881e -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  A.Hwnd:= 0;
  Check('G13 no anchor -> discard', DLHoverGate(A, 0, Point(90, 168), ROW, 5) = hgvNoAnchor);  // dl:ok magic-literal@9a82 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  { The cell rule (whole-branch review 2026-10-29): same pixels, different
    buffer cell -- a wheel scroll or an edit under a stationary pointer. }
  A:= DLHoverAnchorFor(ED, TL, CW, TOP, H, 4, 10);  // dl:ok magic-literal@45b4 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  A.Row0:= ROW;
  Check('G14 scrolled: same pixels, another row -> discard', DLHoverGate(A, ED, Point(90, 168), ROW + 3, 5) = hgvOtherCell);  // dl:ok magic-literal@29b4 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G15 edited: same row, column left the token -> discard', DLHoverGate(A, ED, Point(90, 168), ROW, 12) = hgvOtherCell);  // dl:ok magic-literal@47cb -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G16 the last column of the token shows', DLHoverGate(A, ED, Point(90, 168), ROW, 9) = hgvShow);  // dl:ok magic-literal@839d -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G17 the column just after the token does not', DLHoverGate(A, ED, Point(90, 168), ROW, 10) = hgvOtherCell);  // dl:ok magic-literal@5acc -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G18 pointer no longer maps to a cell -> discard', DLHoverGate(A, ED, Point(90, 168), -1, -1) = hgvOtherCell);  // dl:ok magic-literal@b98b -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G19 anchor records the row and the column span', (A.Row0 = ROW) and (A.StartCol0 = 4) and (A.EndCol0 = 10));  // dl:ok magic-literal@b6c5 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  A:= DLHoverAnchorFor(ED, TL, CW, TOP, H, 4, 10);  // dl:ok magic-literal@45b4 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('G20a a fresh anchor has no row (fallback)', A.Row0 = -1);
  Check('G20 a fallback anchor (row unknown) skips the cell rule', DLHoverGate(A, ED, Point(90, 168), -1, -1) = hgvShow);end;  // dl:ok magic-literal@ea94 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

{ ---- S: identifier span ---- }

{ ---- H / K: the CLI-spawn paths of the IDE never wait on the engine ---- }

{ This exe doubles as a fake drag-lint: "surface", "query" and "outline" answer
  after FAKE_SLOW_MS, in the shapes the plugin parses. True when it ran as one. }
function FakeEngineMain: Boolean;
var
  Verb: string;
begin
  Verb:= ParamStr(1);
  Result:= (Verb = 'surface') or (Verb = 'query') or (Verb = 'outline') or (Verb = 'rename') or (Verb = 'hang');
  if not Result then Exit;
  if Verb = 'hang' then
  begin
    Sleep(FAKE_HANG_MS);   { no output, no CPU: the hung shape a stall budget must stop }
    Exit;
  end;
  { twin: the K7 case shortens the think time by its start-up cost (FAKE_SLOW_ENV, see K7) }
  Sleep(StrToIntDef(GetEnvironmentVariable(FAKE_SLOW_ENV), FAKE_SLOW_MS));
  if Verb = 'surface' then Writeln('function  FakeUnit.TFoo.Bar  C:\fake\FakeUnit.pas:7')  // dl:ok string-if-chain@2d23 -- REVIEWED 2026-12-07 DTEST5C: verb dispatch of the fake child; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  else if Verb = 'query' then Writeln('3 callers (3 exact)')
  else if Verb = 'rename' then Writeln('fake rename: 2 site(s)')
  else Writeln('[{"kind":"function","name":"Bar","qname":"FakeUnit.TFoo.Bar","line":7,"signature":""}]');
  Flush(Output);
end;

function PumpUntil(ALimitMs: Cardinal; const ADone: TFunc<Boolean>): Boolean;
var
  T0: UInt64;
begin
  T0:= GetTickCount64;
  repeat
    PumpOnce(10);  // dl:ok magic-literal@0b14 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    if ADone() then Exit(True);
  until GetTickCount64 - T0 >= ALimitMs;
  Result:= False;
end;

procedure TestCodeLensFallbackNonBlocking;
const
  FILE_PATH = 'C:\fake\FakeUnit.pas';  // dl:ok hardcoded-absolute-path@4670 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
var
  C      : TDragLintCodeLensCache;
  T0     : UInt64;
  Took   : UInt64;
  Stored : Integer;
begin
  SetCallerCountsHook(nil);   { no LSP: the spawn fallback is the path under test }
  Stored:= 0;
  C:= TDragLintCodeLensCache.Create;
  try
    T0:= GetTickCount64;
    C.PopulateOnce(FILE_PATH, ParamStr(0), 'C:\fake\fake.sqlite', procedure begin Inc(Stored); end);  // dl:ok hardcoded-absolute-path@6134 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Took:= GetTickCount64 - T0;
    Check('H1 PopulateOnce (spawn fallback, slow engine) returns at once', Took < BLOCK_LIMIT_MS, Format('%d ms', [Took]));
    C.PopulateOnce(FILE_PATH, ParamStr(0), 'C:\fake\fake.sqlite', procedure begin Inc(Stored, 100); end);  // dl:ok hardcoded-absolute-path@4e96, magic-literal@4e96 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('H2 ... the late labels are stored when the slow children finish',
      PumpUntil(LATE_WAIT_MS, function: Boolean begin Result:= C.GetForLine(FILE_PATH, 6) <> ''; end),  // dl:ok magic-literal@3bfd -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      'label=' + C.GetForLine(FILE_PATH, 6));  // dl:ok magic-literal@7fb0 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('H3 ... with the parsed caller count', C.GetForLine(FILE_PATH, 6) = '[3 callers]', C.GetForLine(FILE_PATH, 6));  // dl:ok magic-literal@ab68 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Pump(200);  // dl:ok large-magic-number@819b, magic-literal@819b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('H4 ... AOnStored ran once; a second call while in flight started no second pass', Stored = 1, IntToStr(Stored));
  finally
    C.Free;
  end;
end;

procedure TestJsonDocStart;
begin
  Check('J1 JsonDocStart: a document alone starts at 1', JsonDocStart('[{"a":1}]') = 1);
  Check('J2 JsonDocStart: stderr place notes before the document are skipped',
    JsonDocStart('repository: copy from x of C:\a[1]\b'#13#10'library: not configured'#13#10'[{"a":1}]') =
      Pos(#10'[{', 'repository: copy from x of C:\a[1]\b'#13#10'library: not configured'#13#10'[{"a":1}]') + 1);
  Check('J3 JsonDocStart: an object document', JsonDocStart('note'#10'{"a":1}') = 6);  // dl:ok magic-literal@577f -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('J4 JsonDocStart: no document -> 0 (a bracket inside a note line is not one)', JsonDocStart('ERROR: x [y]') = 0);
end;

procedure TestStructureAsync;
const
  FILE_PATH = 'C:\fake\FakeUnit.pas';  // dl:ok hardcoded-absolute-path@4670 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
var
  C      : TDragLintStructureCache;
  T0     : UInt64;
  Took   : UInt64;
  First  : Integer;
  Latest : Integer;
  GotSyms: TArray<TSymbolInfo>;
  Started: Boolean;
  Again  : Boolean;
  Cached : TArray<TSymbolInfo>;
begin
  First:= 0;
  Latest:= 0;
  C:= TDragLintStructureCache.Create;
  try
    T0:= GetTickCount64;
    Started:= C.RefreshSymbolsAsync(FILE_PATH, ParamStr(0), '',
      procedure(const AFile: string; const ASyms: TArray<TSymbolInfo>) begin Inc(First); end);
    Took:= GetTickCount64 - T0;
    Check('K1 RefreshSymbolsAsync (slow engine) returns at once and starts a fetch', Started and (Took < BLOCK_LIMIT_MS), Format('%d ms started=%s', [Took, BoolToStr(Started, True)]));
    Again:= C.RefreshSymbolsAsync(FILE_PATH, ParamStr(0), '',
      procedure(const AFile: string; const ASyms: TArray<TSymbolInfo>)
      begin
        Inc(Latest);
        GotSyms:= ASyms;
      end);
    Check('K2 ... a second call while in flight stacks no second engine run', not Again);
    Check('K3 ... the late outline reaches the LATEST callback',
      PumpUntil(LATE_WAIT_MS, function: Boolean begin Result:= Latest > 0; end), Format('first=%d latest=%d', [First, Latest]));
    Check('K4 ... once, with the parsed symbol; the replaced callback never runs',
      (Latest = 1) and (First = 0) and (Length(GotSyms) = 1) and (GotSyms[0].Name = 'Bar') and (GotSyms[0].Line = 7),  // dl:ok magic-literal@41d7 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      Format('first=%d latest=%d n=%d', [First, Latest, Length(GotSyms)]));
    Check('K5 ... and is cached', C.TryGetSymbols(FILE_PATH, Cached) and (Length(Cached) = 1));
  finally
    C.Free;
  end;

  { A cache freed while its fetch runs: the answer must not touch it. }
  Latest:= 0;
  C:= TDragLintStructureCache.Create;
  C.RefreshSymbolsAsync(FILE_PATH, ParamStr(0), '',
    procedure(const AFile: string; const ASyms: TArray<TSymbolInfo>) begin Inc(Latest); end);
  C.Free;
  Pump(FAKE_SLOW_MS + 1500);  // dl:ok large-magic-number@4edd, magic-literal@4edd -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('K6 a cache freed mid-fetch gets no callback (and no access violation)', Latest = 0, IntToStr(Latest));

  { An unloading package: StopStructureFetches must leave no queued answer behind, even for a LIVE cache. }
  Latest:= 0;
  C:= TDragLintStructureCache.Create;
  try
    { twin: the fake engine is DLTester1.exe, whose start-up alone takes 0.5-1.1 s (the program's own exe starts
      in a few ms); with the 1.5 s think time the fetch outlives StopStructureFetches' 2 s budget and is abandoned
      by design, so its answer arrives. The child of THIS case answers without the think time, so the fetch ends
      inside the budget, as the program's child does. }
    SetEnvironmentVariable(FAKE_SLOW_ENV, '0');
    try
      C.RefreshSymbolsAsync(FILE_PATH, ParamStr(0), '',
        procedure(const AFile: string; const ASyms: TArray<TSymbolInfo>) begin Inc(Latest); end);
      StopStructureFetches; { joins the fetch, so the child has read the variable }
    finally
      SetEnvironmentVariable(FAKE_SLOW_ENV, nil);
    end;
    Pump(300);  // dl:ok large-magic-number@ca1a, magic-literal@ca1a -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('K7 StopStructureFetches (package unload) drops the queued answer: no callback after it', Latest = 0, IntToStr(Latest));
  finally
    C.Free;
  end;
end;

procedure TestRefactorAsync;
var
  T0    : UInt64 ;
  Took  : UInt64 ;
  Calls : Integer;
  Code  : Integer;
  Output: string ;
begin
  Calls:= 0;
  Code:= 0;
  T0:= GetTickCount64;
  RunRefactorCliAsync(Format('"%s" rename --qname "X.Y" --to "Z" --dry-run', [ParamStr(0)]),
    procedure(AExitCode: Integer; const AOutput: string)
    begin
      Inc(Calls);
      Code:= AExitCode;
      Output:= AOutput;
    end);
  Took:= GetTickCount64 - T0;
  Check('R1 RunRefactorCliAsync (slow engine) returns at once', Took < BLOCK_LIMIT_MS, Format('%d ms', [Took]));
  Check('R2 ... the late answer is delivered once, with exit code and output',
    PumpUntil(LATE_WAIT_MS, function: Boolean begin Result:= Calls > 0; end) and (Calls = 1) and (Code = 0) and (Pos('fake rename: 2 site(s)', Output) > 0),  // dl:ok pos-for-contains@8653 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Format('calls=%d code=%d out=%s', [Calls, Code, Trim(Output)]));

  Calls:= 0;
  Code:= 0;
  RunRefactorCliAsync(Format('"%s" hang', [ParamStr(0)]),
    procedure(AExitCode: Integer; const AOutput: string)
    begin
      Inc(Calls);
      Code:= AExitCode;
    end, HANG_STALL_MS);
  Check('R3 a HUNG child is stopped by the stall budget and reported (timed-out exit), not waited on for good',
    PumpUntil(LATE_WAIT_MS, function: Boolean begin Result:= Calls > 0; end) and (Code = PROCRUN_TIMED_OUT_EXIT_CODE),
    Format('calls=%d code=%d', [Calls, Code]));
end;

procedure TestIdentSpan;
var
  S, E: Integer;
  Tok : string;
  Why : string;
begin
  Check('S1 middle of an identifier', DLIdentSpanAt('  FooBar := 1;', 4, S, E) and (S = 2) and (E = 8), Format('%d..%d', [S, E]));  // dl:ok magic-literal@9f64 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('S2 first char', DLIdentSpanAt('  FooBar := 1;', 2, S, E) and (S = 2) and (E = 8));  // dl:ok magic-literal@cf59 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('S3 last char', DLIdentSpanAt('  FooBar := 1;', 7, S, E) and (S = 2) and (E = 8));  // dl:ok magic-literal@eeda -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('S4 whitespace is no identifier', not DLIdentSpanAt('  FooBar := 1;', 1, S, E));
  Check('S5 punctuation is no identifier', not DLIdentSpanAt('  FooBar := 1;', 9, S, E));
  Check('S6 a dotted name splits at the dot', DLIdentSpanAt('a.Text', 3, S, E) and (S = 2) and (E = 6), Format('%d..%d', [S, E]));  // dl:ok magic-literal@b965 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('S7 past the end of the line', not DLIdentSpanAt('abc', 3, S, E));
  Check('S8 negative column', not DLIdentSpanAt('abc', -1, S, E));
  Check('S9 underscore and digits belong to the identifier', DLIdentSpanAt('x _a1_ y', 3, S, E) and (S = 2) and (E = 6));  // dl:ok magic-literal@f9bb -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  { T  DLParseRenameTarget (pure): the rename dialog's Symbol pre-fill }
  Check('T1 resolved qname + token',
    (DLParseRenameTarget('{"token":"R","rename_target":"Blueprint4.PDFImport.TPdfOverlayPanel.MouseUp.R","kind":"x"}', Tok, Why) = 'Blueprint4.PDFImport.TPdfOverlayPanel.MouseUp.R') and (Tok = 'R'), Tok);
  Check('T2 leading stderr noise before the JSON is ignored',
    DLParseRenameTarget('(loaded 3 rules)' + #13#10 + '{"token":"R","rename_target":"A.B.R"}', Tok, Why) = 'A.B.R');
  Check('T3 token without resolved gives empty qname but keeps the token',
    (DLParseRenameTarget('{"token":"R"}', Tok, Why) = '') and (Tok = 'R'));
  Check('T4 empty rename_target', DLParseRenameTarget('{"token":"R","rename_target":""}', Tok, Why) = '');
  Check('T5 not JSON', (DLParseRenameTarget('error: no index', Tok, Why) = '') and (Tok = ''));
  Check('T6 malformed JSON', DLParseRenameTarget('{"token":', Tok, Why) = '');
  Check('T7 empty output', DLParseRenameTarget('', Tok, Why) = '');
  Check('T8 rename cmdline without --in',
    DLRenameCmdLine('C:\x\dl.exe', 'A.B.R', 'N', 'C:\p.sqlite', '', True, True) =  // dl:ok hardcoded-absolute-path@5ac6 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      '"C:\x\dl.exe" rename --qname "A.B.R" --to "N" --db "C:\p.sqlite" --dry-run');
  Check('T9 rename cmdline with --in, apply, no backup',
    DLRenameCmdLine('C:\x\dl.exe', 'A.B.R', 'N', 'C:\p.sqlite', 'C:\s\U.pas', False, False) =  // dl:ok hardcoded-absolute-path@7b70 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      '"C:\x\dl.exe" rename --qname "A.B.R" --to "N" --db "C:\p.sqlite" --in "C:\s\U.pas" --no-backup');
end;


/// <summary>The main block of LspNonBlockingTests.dpr.</summary>
procedure RunProgram;
begin
  TestCodeLensFallbackNonBlocking;
  TestJsonDocStart;
  TestStructureAsync;
  TestRefactorAsync;
  TestGate;
  TestIdentSpan;
  TestSendFailureNotOutstanding;
  TestQueueNeverBlocks;
  if GQueueBlocked then
    Check('W* .. T*: not run -- the write queue blocks, every pipe test would hang', False)
  else
  begin
    TestQueueCoalesces;
    TestAsyncReply;
    TestSupersededDropped;
    TestTimeoutBusyStuck;
    TestHeartbeatStuck;
    TestLateResultDelivered;
    TestBackgroundNotBusy;
    TestNotifyWhenEngineStopsReading;
    TestTeardownBudget;
  end;
end;

function Plugin(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.' + pName + '.pas'));
end;

function RxCount(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

/// <summary>The runner's W section: source pins of the IDE wiring (.Contains and [regex]::Matches case-sensitive, -match case-insensitive, as in PowerShell).</summary>
procedure RunPins;
begin
  var Ed: string:= Plugin('Editor');
  var Ht: string:= Plugin('HoverTracker');
  var Cl: string:= Plugin('CodeLensCache');
  var Names: TArray<string>:= ['Editor', 'HoverTracker', 'CodeLensCache'];
  var Texts: TArray<string>:= [Ed, Ht, Cl];
  for var I: Integer:= 0 to High(Names) do
  begin
    var Sync: Integer:= RxCount(Texts[I], '\.Request\(');
    Check('W1 ' + Names[I] + ': no synchronous Client.Request on the main thread', Sync = 0, 'count=' + IntToStr(Sync));
  end;
  Check('W2 Editor: the engine handshake is InitializeAsync, not the blocking Initialize',
    Ed.Contains('.InitializeAsync(') and not C4Rx(Ed, 'GLspClient\.Initialize\b'));
  Check('W3 HoverTracker: the dwell sends ONE async hover bundle (no serial QueryHoverText / spawn fallback)',
    Ht.Contains('RequestHoverBundleAsync(') and not Ht.Contains('QueryHoverText(') and not Ht.Contains('TryBuildHoverModel('));
  Check('W4 HoverTracker: superseded hovers are cancelled', Ht.Contains('.CancelRequest('));
  Check('W5 HoverTracker: the popup is gated (DLHoverGate) on WindowFromPoint at show time',
    Ht.Contains('DLHoverGate(') and Ht.Contains('WindowFromPoint('));
  Check('W6 HoverTracker: an engine-busy client gets no new hover and says so',
    Ht.Contains('.IsBusy') and Ht.Contains('''drag-lint: engine busy'''));
  Check('W7 the watchdog restarts a stuck engine through EnsureLspClient', Ed.Contains('.IsStuck') and Ht.Contains('.IsStuck'));
  Check('W8 didChange is coalesced per document', Ed.Contains('''didChange|'' + AUri'));
  var Lc: string:= Plugin('LspClient');
  var HtLate: Integer:= RxCount(Ht, '(?s)if AStatus = hvsTimeout then\s*begin\s*SetDragLintNote\(DL_NOTE_HOVER_LATE\);\s*Exit;\s*end;\s*FInflightId\s*:= 0');
  Check('W9 HoverTracker: a late hover keeps its in-flight slot, so the answer is still shown (bundle + text)', HtLate = 2, 'count=' + IntToStr(HtLate));
  Check('W10 Editor: a late callerCounts keeps its slot and merges the counts when they arrive',
    C4Rx(Ed, '(?s)procedure\(AId: Integer; AStatus: TDLLspReplyStatus; AReply: TJSONValue\)\s*var\s*\w+\s*: [^;]+;.*?begin\s*if AStatus = lrsTimeout then\s*begin[^;]*;\s*Exit;\s*end;\s*if AId = GCallerCountsId'));
  Check('W11 LspClient: a late initialize does not fail the handshake (ADone only on the answer)',
    C4Rx(Lc, '(?s)RequestAsync\(''initialize''.*?begin\s*(\{[^}]*\}\s*)?if AStatus = lrsTimeout then\s*begin.*?Exit;\s*end;'));
  Check('W12 Editor: no "timed out -- engine busy" note survives; late answers are announced as late',
    not Ed.Contains('timed out -- engine busy') and (RxCount(Ed, 'DL_NOTE_LATE_SUFFIX|DL_NOTE_HOVER_LATE') >= 5));  // dl:ok magic-literal@42d7 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('W13 the watchdog also covers an engine hung in its handshake (dlsStarting)',
    C4Rx(Ed, 'GLspClient\.State in \[dlsStarting, dlsConnected\]\) and GLspClient\.IsStuck'));
  Check('W14 Editor: a late definition only jumps while the caret is still where it was asked',
    C4Rx(Ed, '(?s)''textDocument/definition''.*?if Late and not CaretStillAt\(Uri, Line, Col\) then Exit;'));
  var Sf: string:= Plugin('StructureForm');
  var Ev: string:= Plugin('EditViewNotifier');
  Check('W15 StructureForm: the outline is fetched async (RefreshSymbolsAsync), never by the blocking GetSymbolsForFile',
    Sf.Contains('.RefreshSymbolsAsync(') and not Sf.Contains('.GetSymbolsForFile('));
  Check('W16 CodeLensCache: the spawn fallback runs on a worker and each child is stall-bounded (no raw ReadFile loop)',
    (Cl.Contains('TThread.CreateAnonymousThread(') or Cl.Contains('CreateOwnedAnonymousThread(')) and Cl.Contains('RunCaptureStdout(') and not Cl.Contains('ReadFile('));
  Check('W17 EditViewNotifier: a late code-lens answer repaints the gutter',
    C4Rx(Ev, 'PopulateOnce\(pFile, S\.ExePath, DbPath, procedure begin ForceGutterRepaint; end\)'));
  var Rf: string:= Plugin('RefactorForm');
  { 2.1 F05: both dialogs are the shared TRefactorDialog; its Preview and Apply each go through Run -> the runner -> RunRefactorCliAsync }
  var Rd: string:= Plugin('RefactorDialog');
  var RfRuns: Integer:= RxCount(Rd, '(?m)^  Run\((BuildPreviewCmdLine\(|Cmd,)');
  Check('W19 RefactorForm: preview + apply of both dialogs run the CLI off the main thread (no ReadFile / WaitForSingleObject left)',
    (RfRuns = 2) and not Rf.Contains('ReadFile(') and not Rf.Contains('WaitForSingleObject(') and Plugin('RefactorRun').Contains('RunCliAsync(') and Rd.Contains('RunRefactorCliAsync('), 'runs=' + IntToStr(RfRuns));  // dl:ok magic-literal@5296 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('W20 RefactorForm: neither dialog can close while a run is in flight (the answer is shown, never dropped)',
    Rd.Contains('OnCloseQuery:= CloseQueryHandler;') and Rd.Contains('ACanClose:= not FBusy;'));
  var Qn: TArray<string>:= ['JobQueue', 'LspWriteQueue'];
  var Qc: TArray<string>:= ['WORKER_IDLE_RECHECK_MS', 'WRITER_IDLE_RECHECK_MS'];
  for var I: Integer:= 0 to High(Qn) do
  begin
    var Qt: string:= Plugin(Qn[I]);
    var Inf: Integer:= RxCount(Qt, 'WaitFor\(\s*INFINITE\s*\)');
    Check('W18 ' + Qn[I] + ': no INFINITE wait; the idle loop waits in bounded slices (' + Qc[I] + ')',
      (Inf = 0) and Qt.Contains('FWake.WaitFor(' + Qc[I] + ')'), 'infinite=' + IntToStr(Inf));
  end;
end;

procedure TDLT5cs3LspNonblockingTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Temp:= TDLTemp.NewTestDir('TDLT5cs3LspNonblockingTest', 'program');
  GS3Rec:= FRec;
  try
    var SavedLog: string:= GetEnvironmentVariable('DRAGLINT_PLUGIN_LOG_DIR');
    SetEnvironmentVariable('DRAGLINT_PLUGIN_LOG_DIR', PChar(GS3Temp));
    try
      RunProgram;
    finally
      SetEnvironmentVariable('DRAGLINT_PLUGIN_LOG_DIR', PChar(SavedLog));
    end;
    RunPins;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3LspNonblockingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3LspNonblockingTest.T5cs3LspNonblockingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  if FakeEngineMain then
    ExitProcess(0);  // dl:ok halt-in-library@dcf8 -- REVIEWED 2026-12-07 DTEST5C: child-process switch: DLTester1.exe re-launched as the ported program's own child ends here before DUnitX starts; never reached in a test run
  TC4Registry.Add('T5cs3LspNonblockingCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3LspNonblockingTest);

end.
