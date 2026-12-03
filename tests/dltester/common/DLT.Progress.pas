unit DLT.Progress;

/// <summary>Progress on request (PLAN-dltester-temp-hygiene-and-progress section 3):
/// progress.json in the run root, rewritten atomically after every test, a named pipe
/// \\.\pipe\dltester-&lt;pid&gt; answering `status` and `stop`, and the `--status [--pid N]`
/// client.</summary>
/// <remarks>JSON fields: runId, pid, exe, started (ISO8601), state (running | stopping |
/// done), total, done, pass, fail, skip, current, elapsedMs, etaMs (mean ms of the tests
/// so far times the tests left; -1 before the first test ends). `stop` answers
/// {"stop":"accepted"} and sets StopRequested; the run logger finishes the current
/// test, cleans up and writes RUN-END.</remarks>

interface

uses
  System.SysUtils,
  System.Classes;

type
  /// <summary>The live counters of one run; every member is thread-safe (the pipe thread reads).</summary>
  TDLProgress = class
  private
    FLock: TObject;
    FRunId: string;
    FExe: string;
    FStarted: TDateTime;
    FStartTick: UInt64;
    FTotal: Integer;
    FDone: Integer;
    FPass: Integer;
    FFail: Integer;
    FSkip: Integer;
    FTestMsSum: Int64;
    FCurrent: string;
    FState: string;
    FStopRequested: Integer;
    function GetStopRequested: Boolean;
  public
    /// <summary>Counters at zero, state running.</summary>
    /// <param name="pRunId">Run id.</param>
    /// <param name="pExe">Exe name.</param>
    constructor Create(const pRunId, pExe: string);
    /// <summary>Frees the lock.</summary>
    destructor Destroy; override;
    /// <summary>Sets the number of tests the run will execute.</summary>
    /// <param name="pTotal">Active test count.</param>
    procedure SetTotal(pTotal: Integer);
    /// <summary>Records the test now running.</summary>
    /// <param name="pName">fixture.test.</param>
    procedure BeginTest(const pName: string);
    /// <summary>Counts one finished test and clears the current test.</summary>
    /// <param name="pOutcome">0 pass, 1 fail, 2 skip (TDLOutcome ordinal).</param>
    /// <param name="pMs">The test's elapsed ms.</param>
    procedure EndTest(pOutcome: Integer; pMs: Int64);
    /// <summary>Sets the state field (running, stopping, done).</summary>
    /// <param name="pState">The state text.</param>
    procedure SetState(const pState: string);
    /// <summary>Marks a stop request (the pipe's `stop`).</summary>
    procedure RequestStop;
    /// <summary>The progress JSON object (one line).</summary>
    /// <returns>The JSON text.</returns>
    function ToJson: string;
    /// <summary>Writes ToJson to pPath atomically: a .tmp beside it, then a replacing rename.</summary>
    /// <param name="pPath">progress.json path.</param>
    procedure WriteAtomic(const pPath: string);
    /// <summary>True once `stop` was asked.</summary>
    property StopRequested: Boolean read GetStopRequested;
    /// <summary>Tests finished so far.</summary>
    property Done: Integer read FDone;
  end;

  /// <summary>Serves \\.\pipe\dltester-&lt;pid&gt; on a background thread.</summary>
  /// <remarks>One request per connection: `status` -> the progress JSON; `stop` ->
  /// {"stop":"accepted"} plus RequestStop; anything else -> {"error":"unknown request"}.
  /// Free stops the thread (it connects to its own pipe to wake the blocking accept).</remarks>
  TDLStatusServer = class
  private
    FThread: TThread;
    FPipeName: string;
  public
    /// <summary>Starts serving.</summary>
    /// <param name="pProgress">The counters to answer from; must outlive the server.</param>
    /// <param name="pPipeName">Full pipe name; '' = \\.\pipe\dltester-&lt;own pid&gt;.</param>
    constructor Create(const pProgress: TDLProgress; const pPipeName: string = '');
    /// <summary>Stops the thread and closes the pipe.</summary>
    destructor Destroy; override;
    /// <summary>The pipe name served.</summary>
    property PipeName: string read FPipeName;
  end;

  /// <summary>The `--status` client side.</summary>
  TDLStatusClient = class
  public
    /// <summary>The pipe name of a tester process.</summary>
    /// <param name="pPid">Its process id.</param>
    /// <returns>\\.\pipe\dltester-&lt;pid&gt;.</returns>
    class function PipeNameOf(pPid: Cardinal): string;
    /// <summary>Sends one request to a pipe and returns the answer.</summary>
    /// <param name="pPipeName">Full pipe name.</param>
    /// <param name="pRequest">status or stop.</param>
    /// <param name="pTimeoutMs">How long to wait for the pipe to be free.</param>
    /// <param name="pAnswer">The answer text ('' on failure).</param>
    /// <returns>True when the server answered.</returns>
    class function Ask(const pPipeName, pRequest: string; pTimeoutMs: Cardinal; out pAnswer: string): Boolean;
    /// <summary>Runs `--status [--pid N]`: one JSON line per running tester on stdout.</summary>
    /// <param name="pBase">The DLT.Temp base folder whose *\progress.json name the testers.</param>
    /// <param name="pPid">0 = every running tester, else only that one.</param>
    /// <returns>Exit code: 0 = at least one tester answered, 1 = nothing running (the line
    /// `DLTESTER-STATUS running=0` is printed).</returns>
    class function RunStatusCli(const pBase: string; pPid: Cardinal): Integer;
    /// <summary>Handles the tester's own command line when it asks for --status.</summary>
    /// <param name="pExitCode">The exit code to end with when handled.</param>
    /// <returns>True when ParamStr held --status (the tester must exit with pExitCode, running no test).</returns>
    class function HandleCommandLine(out pExitCode: Integer): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  System.SyncObjs,
  DLT.Temp;

const
  PIPE_BUF = 65536;
  PIPE_PREFIX = '\\.\pipe\dltester-';
  ASK_TIMEOUT_MS = 3000;
  ASK_RETRY_MS = 20;
  READY_WAIT_MS = 5000;
  REPLACE_TRIES = 20;
  REPLACE_RETRY_MS = 10;
  OUTCOME_PASS = 0;
  OUTCOME_FAIL = 1;
  EXIT_NONE_RUNNING = 1;

{ TDLProgress }

constructor TDLProgress.Create(const pRunId, pExe: string);
begin
  inherited Create;
  FLock:= TObject.Create;
  FRunId:= pRunId;
  FExe:= pExe;
  FStarted:= Now;
  FStartTick:= GetTickCount64;
  FState:= 'running';
end;

destructor TDLProgress.Destroy;
begin
  FLock.Free;
  inherited;
end;

function TDLProgress.GetStopRequested: Boolean;
begin
  Result:= TInterlocked.CompareExchange(FStopRequested, 0, 0) <> 0;
end;

procedure TDLProgress.RequestStop;
begin
  TInterlocked.Exchange(FStopRequested, 1);
end;

procedure TDLProgress.SetTotal(pTotal: Integer);
begin
  TMonitor.Enter(FLock);
  try
    FTotal:= pTotal;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLProgress.SetState(const pState: string);
begin
  TMonitor.Enter(FLock);
  try
    FState:= pState;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLProgress.BeginTest(const pName: string);
begin
  TMonitor.Enter(FLock);
  try
    FCurrent:= pName;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLProgress.EndTest(pOutcome: Integer; pMs: Int64);
begin
  TMonitor.Enter(FLock);
  try
    Inc(FDone);
    Inc(FTestMsSum, pMs);
    case pOutcome of
      OUTCOME_PASS: Inc(FPass);
      OUTCOME_FAIL: Inc(FFail);
    else
      Inc(FSkip);
    end;
    FCurrent:= '';
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDLProgress.ToJson: string;
begin
  TMonitor.Enter(FLock);
  try
    var O: TJSONObject:= TJSONObject.Create;
    try
      var Elapsed: Int64:= Int64(GetTickCount64 - FStartTick);
      var Eta: Int64:= -1;
      if FDone > 0 then Eta:= (FTestMsSum div FDone) * (FTotal - FDone);
      O.AddPair('runId', FRunId);
      O.AddPair('pid', TJSONNumber.Create(GetCurrentProcessId));
      O.AddPair('exe', FExe);
      O.AddPair('started', DateToISO8601(FStarted, False));
      O.AddPair('state', FState);
      O.AddPair('total', TJSONNumber.Create(FTotal));
      O.AddPair('done', TJSONNumber.Create(FDone));
      O.AddPair('pass', TJSONNumber.Create(FPass));
      O.AddPair('fail', TJSONNumber.Create(FFail));
      O.AddPair('skip', TJSONNumber.Create(FSkip));
      O.AddPair('current', FCurrent);
      O.AddPair('elapsedMs', TJSONNumber.Create(Elapsed));
      O.AddPair('etaMs', TJSONNumber.Create(Eta));
      Result:= O.ToJSON;
    finally
      O.Free;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLProgress.WriteAtomic(const pPath: string);
begin
  var Tmp: string:= pPath + '.tmp';
  TFile.WriteAllText(Tmp, ToJson, TEncoding.ASCII);
  for var I: Integer:= 1 to REPLACE_TRIES do
  begin
    if MoveFileEx(PChar(Tmp), PChar(pPath), MOVEFILE_REPLACE_EXISTING) then Exit;
    Sleep(REPLACE_RETRY_MS); { a reader holds it without FILE_SHARE_DELETE }
  end;
  RaiseLastOSError;
end;

{ TDLStatusServer }

type
  TServerThread = class(TThread)
  private
    FProgress: TDLProgress;
    FPipeName: string;
    FReady: TEvent;
  protected
    procedure Execute; override;
  public
    constructor Create(const pProgress: TDLProgress; const pPipeName: string);
    destructor Destroy; override;
  end;

constructor TServerThread.Create(const pProgress: TDLProgress; const pPipeName: string);
begin
  FProgress:= pProgress;
  FPipeName:= pPipeName;
  FReady:= TEvent.Create(nil, True, False, '');
  inherited Create(False);
end;

destructor TServerThread.Destroy;
begin
  inherited;
  FReady.Free;
end;

procedure TServerThread.Execute;
var
  Got, Written: DWORD;
begin
  var Buf: TBytes;
  SetLength(Buf, PIPE_BUF);
  try
    while not Terminated do
    begin
      var H: THandle:= CreateNamedPipe(PChar(FPipeName), PIPE_ACCESS_DUPLEX,
        PIPE_TYPE_MESSAGE or PIPE_READMODE_MESSAGE or PIPE_WAIT, PIPE_UNLIMITED_INSTANCES, PIPE_BUF, PIPE_BUF, 0, nil);
      FReady.SetEvent; { the first instance exists (or never will): Create may return }
      if H = INVALID_HANDLE_VALUE then Exit;
      try
        if not ConnectNamedPipe(H, nil) and (GetLastError <> ERROR_PIPE_CONNECTED) then Continue;
        if Terminated then Exit;
        if not ReadFile(H, Buf[0], PIPE_BUF, Got, nil) then Continue;
        var Req: string:= TEncoding.ASCII.GetString(Buf, 0, Got).Trim.ToLower;
        var Answer: string;
        if Req = 'status' then Answer:= FProgress.ToJson
        else if Req = 'stop' then
        begin
          FProgress.RequestStop;
          FProgress.SetState('stopping');
          Answer:= '{"stop":"accepted"}';
        end
        else Answer:= '{"error":"unknown request"}';
        var B: TBytes:= TEncoding.ASCII.GetBytes(Answer);
        if not WriteFile(H, B[0], Length(B), Written, nil) then Continue; { the client went away: next request }
        FlushFileBuffers(H);
        DisconnectNamedPipe(H);
      finally
        CloseHandle(H);
      end;
    end;
  except
    { The status channel is a convenience: a failure ends the channel, never the run. }
    on E: Exception do Writeln(ErrOutput, 'DLT.Progress: status pipe stopped -- ', E.ClassName, ': ', E.Message);
  end;
end;

constructor TDLStatusServer.Create(const pProgress: TDLProgress; const pPipeName: string);
begin
  inherited Create;
  FPipeName:= if pPipeName = '' then TDLStatusClient.PipeNameOf(GetCurrentProcessId) else pPipeName;
  FThread:= TServerThread.Create(pProgress, FPipeName);
  TServerThread(FThread).FReady.WaitFor(READY_WAIT_MS);
end;

destructor TDLStatusServer.Destroy;
var
  Dummy: string;
begin
  if FThread <> nil then
  begin
    FThread.Terminate;
    { Wake the blocking ConnectNamedPipe; the thread sees Terminated and exits. }
    TDLStatusClient.Ask(FPipeName, 'bye', ASK_TIMEOUT_MS, Dummy);
    FThread.WaitFor;
    FThread.Free;
  end;
  inherited;
end;

{ TDLStatusClient }

class function TDLStatusClient.PipeNameOf(pPid: Cardinal): string;
begin
  Result:= PIPE_PREFIX + IntToStr(pPid);
end;

class function TDLStatusClient.Ask(const pPipeName, pRequest: string; pTimeoutMs: Cardinal; out pAnswer: string): Boolean;
var
  Got: DWORD;
begin
  pAnswer:= '';
  var Buf: TBytes;
  SetLength(Buf, PIPE_BUF);
  var Req: TBytes:= TEncoding.ASCII.GetBytes(pRequest);
  { Between two requests the server re-creates its instance: "not found" for a moment is normal. }
  var Deadline: UInt64:= GetTickCount64 + pTimeoutMs;
  repeat
    Result:= CallNamedPipe(PChar(pPipeName), @Req[0], Length(Req), @Buf[0], PIPE_BUF, Got, pTimeoutMs);
    if Result or (GetLastError <> ERROR_FILE_NOT_FOUND) then Break;
    Sleep(ASK_RETRY_MS);
  until GetTickCount64 >= Deadline;
  if Result then pAnswer:= TEncoding.ASCII.GetString(Buf, 0, Got);
end;

class function TDLStatusClient.RunStatusCli(const pBase: string; pPid: Cardinal): Integer;
var
  Answer: string;
begin
  var Pids: TArray<Cardinal>;
  if pPid <> 0 then Pids:= [pPid]
  else if TDirectory.Exists(pBase) then
    for var Dir: string in TDirectory.GetDirectories(pBase) do
      if TFile.Exists(TPath.Combine(Dir, 'progress.json')) then
      begin
        var P: Cardinal:= TDLTemp.PidOfRunName(ExtractFileName(Dir));
        if (P <> 0) and (P <> GetCurrentProcessId) then Pids:= Pids + [P];
      end;
  var Running: Integer:= 0;
  for var P: Cardinal in Pids do
  begin
    if not TDLTemp.PidAlive(P) then Continue;
    if Ask(PipeNameOf(P), 'status', ASK_TIMEOUT_MS, Answer) then
    begin
      Writeln(Answer);
      Inc(Running);
    end;
  end;
  if Running > 0 then Exit(0);
  Writeln('DLTESTER-STATUS running=0' + (if pPid <> 0 then ' pid=' + IntToStr(pPid) else ''));
  Result:= EXIT_NONE_RUNNING;
end;

class function TDLStatusClient.HandleCommandLine(out pExitCode: Integer): Boolean;
begin
  pExitCode:= 0;
  Result:= False;
  var Pid: Cardinal:= 0;
  for var I: Integer:= 1 to ParamCount do
  begin
    var A: string:= ParamStr(I);
    if SameText(A, '--status') then Result:= True
    else if SameText(A, '--pid') and (I < ParamCount) then Pid:= StrToUIntDef(ParamStr(I + 1), 0)
    else if A.StartsWith('--pid=', True) or A.StartsWith('--pid:', True) then Pid:= StrToUIntDef(A.Substring(Length('--pid=')), 0);
  end;
  if Result then pExitCode:= RunStatusCli(TDLTemp.DefaultBase, Pid);
end;

end.
