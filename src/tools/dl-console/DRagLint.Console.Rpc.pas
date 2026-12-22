unit DRagLint.Console.Rpc;

/// <summary>A small JSON-RPC 2.0 client for the engine's stdio MCP server (<c>drag-lint serve</c>), and the
/// reference integration of that server for the DL Console: spawn, <c>initialize</c>, <c>tools/list</c>,
/// <c>tools/call</c>, stop.</summary>
/// <remarks>Framing is the server's own: one JSON message per line, UTF-8, no Content-Length header. The calls
/// block the calling thread up to the timeout, so a window must call them from a worker thread. One client talks to
/// one server process; the process is a child of a kill-on-close job, so it ends with the console even when the
/// console is killed. Not thread-safe: one thread owns the client.
/// Two rules the agents follow are enforced here, not left to the caller: <c>run_compile_check</c> (it spawns a
/// compiler) is hidden and refused, and <c>rename_symbol</c> is always sent with <c>dry_run</c> true.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  Winapi.Windows;

const
  /// <summary>The tool that spawns a compiler: not listed, not callable.</summary>
  RPC_HIDDEN_TOOL = 'run_compile_check';
  /// <summary>The tool whose <c>dry_run</c> argument is forced to true.</summary>
  RPC_DRY_RUN_TOOL = 'rename_symbol';
  /// <summary>The default wait for one answer.</summary>
  RPC_DEFAULT_TIMEOUT_MS = 30000;

type
  /// <summary>The server did not start, did not answer in time, ended, or answered with a JSON-RPC error.</summary>
  EDLRpcError = class(Exception);

  /// <summary>One <c>drag-lint serve</c> process and the JSON-RPC session with it.</summary>
  TDLRpcClient = class  // dl:ok high-response@990e -- measured RFC 62 (max 50): TDLRpcClient is the one JSON-RPC facade of the console, one method per tool call; splitting it is a design change
  strict private
    FProcess: THandle;
    FStdIn: THandle;
    FStdOut: THandle;
    FProcessId: DWORD;
    FPending: TBytes;
    FNextId: Integer;
    FTimeoutMs: Cardinal;
    FLastRequest: string;
    FLastResponse: string;
    function GetRunning: Boolean;
    function ReadLine(pDeadline: UInt64): string;
    procedure WriteLine(const pLine: string);
    procedure Send(const pMethod: string; pParams: TJSONObject; pId: Integer);
    procedure CloseHandles;
  public
    /// <summary>Makes a client that is not started.</summary>
    /// <param name="pTimeoutMs">How long one answer may take.</param>
    constructor Create(pTimeoutMs: Cardinal = RPC_DEFAULT_TIMEOUT_MS);
    /// <summary>Stops the server when it still runs.</summary>
    destructor Destroy; override;
    /// <summary>Spawns the server and does the <c>initialize</c> handshake.</summary>
    /// <param name="pExe">Full path of drag-lint.exe.</param>
    /// <param name="pArgs">The argument string, already quoted, e.g. <c>serve --db "x.sqlite"</c>.</param>
    /// <exception cref="EDLRpcError">The process did not start or did not answer <c>initialize</c>.</exception>
    procedure Start(const pExe, pArgs: string);
    /// <summary>Sends one request and waits for its answer.</summary>
    /// <param name="pMethod">The JSON-RPC method.</param>
    /// <param name="pParams">The params object; the client takes it over (may be nil).</param>
    /// <returns>The <c>result</c> object; the caller frees it.</returns>
    /// <exception cref="EDLRpcError">Timeout, the server ended, or the answer holds an <c>error</c>.</exception>
    function Request(const pMethod: string; pParams: TJSONObject): TJSONObject;
    /// <summary>Asks for the tools the server offers.</summary>
    /// <returns>The <c>tools</c> array without <c>run_compile_check</c>; the caller frees it.</returns>
    /// <exception cref="EDLRpcError">As Request.</exception>
    function ListTools: TJSONArray;
    /// <summary>Calls one tool.</summary>
    /// <param name="pName">The tool; <c>run_compile_check</c> is refused.</param>
    /// <param name="pArgs">The arguments object; the client takes it over (nil = none). For <c>rename_symbol</c>
    /// <c>dry_run</c> is set to true whatever the caller put there.</param>
    /// <returns>The <c>result</c> object (<c>content</c>, <c>isError</c>); the caller frees it.</returns>
    /// <exception cref="EDLRpcError">The tool is hidden, or as Request.</exception>
    function CallTool(const pName: string; pArgs: TJSONObject): TJSONObject;
    /// <summary>Ends the server: closes its stdin, waits a moment, then ends the process tree. A no-op when stopped.</summary>
    procedure Stop;
    /// <summary>True while the server process runs.</summary>
    property Running: Boolean read GetRunning;
    /// <summary>The process id of the server; 0 when not started.</summary>
    property ProcessId: DWORD read FProcessId;
    /// <summary>The last request line sent, as JSON text (for a side-by-side view).</summary>
    property LastRequest: string read FLastRequest;
    /// <summary>The last answer line received, as JSON text.</summary>
    property LastResponse: string read FLastResponse;
  end;

implementation

uses
  DRagLint.Core.JobObject;

const
  POLL_MS = 10;
  LINE_FEED_BYTE = 10;
  STOP_WAIT_MS = 3000;
  PIPE_BYTES = 65536;
  JSONRPC_VERSION = '2.0';
  PROTOCOL_VERSION = '2024-11-05';

constructor TDLRpcClient.Create(pTimeoutMs: Cardinal);
begin
  inherited Create;
  FTimeoutMs := pTimeoutMs;
end;

destructor TDLRpcClient.Destroy;
begin
  Stop;
  inherited;
end;

function TDLRpcClient.GetRunning: Boolean;
begin
  Result := (FProcess <> 0) and (WaitForSingleObject(FProcess, 0) = WAIT_TIMEOUT);
end;

procedure TDLRpcClient.CloseHandles;
begin
  if FStdIn <> 0 then
    CloseHandle(FStdIn);
  if FStdOut <> 0 then
    CloseHandle(FStdOut);
  if FProcess <> 0 then
    CloseHandle(FProcess);
  FStdIn := 0;
  FStdOut := 0;
  FProcess := 0;
end;

procedure TDLRpcClient.Start(const pExe, pArgs: string);
var
  SA: TSecurityAttributes;
  InRead, InWrite, OutRead, OutWrite, NulErr: THandle;
  SI: TStartupInfo;
  PI: TProcessInformation;
  CmdLine: string;
  Ok: Boolean;
  Reply: TJSONObject;
  Params: TJSONObject;
begin
  if FProcess <> 0 then
    raise EDLRpcError.Create('the server is already started');
  SA.nLength := SizeOf(SA);
  SA.lpSecurityDescriptor := nil;
  SA.bInheritHandle := True;
  if not CreatePipe(InRead, InWrite, @SA, PIPE_BYTES) then
    RaiseLastOSError;
  if not CreatePipe(OutRead, OutWrite, @SA, PIPE_BYTES) then
    RaiseLastOSError;
  SetHandleInformation(InWrite, HANDLE_FLAG_INHERIT, 0);
  SetHandleInformation(OutRead, HANDLE_FLAG_INHERIT, 0);
  NulErr := CreateFile('NUL', GENERIC_WRITE, FILE_SHARE_WRITE or FILE_SHARE_READ, @SA, OPEN_EXISTING, 0, 0);
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  SI.dwFlags := STARTF_USESTDHANDLES;
  SI.hStdInput := InRead;
  SI.hStdOutput := OutWrite;
  SI.hStdError := NulErr;
  CmdLine := '"' + pExe + '" ' + pArgs;
  UniqueString(CmdLine);
  Ok := CreateProcess(nil, PChar(CmdLine), nil, nil, True, CREATE_NO_WINDOW or CREATE_SUSPENDED, nil, nil, SI, PI);  // dl:ok taint-command-injection@0810 -- REVIEWED 2026-12-21 FP: no shell; only caller passes serve --db + QuoteArg(path); source is own ParamStr (RPCTAINT23)
  CloseHandle(InRead);
  CloseHandle(OutWrite);
  if NulErr <> INVALID_HANDLE_VALUE then
    CloseHandle(NulErr);
  if not Ok then
  begin
    CloseHandle(InWrite);
    CloseHandle(OutRead);
    raise EDLRpcError.Create('could not start ' + pExe);
  end;
  AssignToDragLintJob(PI.hProcess);
  ResumeThread(PI.hThread);
  CloseHandle(PI.hThread);
  FProcess := PI.hProcess;
  FProcessId := PI.dwProcessId;
  FStdIn := InWrite;
  FStdOut := OutRead;
  FPending := nil;
  FNextId := 0;
  try
    Params := TJSONObject.Create;
    Params.AddPair('protocolVersion', PROTOCOL_VERSION);
    Params.AddPair('capabilities', TJSONObject.Create);
    Params.AddPair('clientInfo', TJSONObject.Create.AddPair('name', 'dl-console').AddPair('version', '1'));
    Reply := Request('initialize', Params);
    Reply.Free;
    Send('notifications/initialized', nil, 0);
  except
    Stop;
    raise;
  end;
end;

procedure TDLRpcClient.WriteLine(const pLine: string);
var
  Bytes: TBytes;
  Done: DWORD;
begin
  Bytes := TEncoding.UTF8.GetBytes(pLine + #10);
  if not WriteFile(FStdIn, Bytes[0], Length(Bytes), Done, nil) or (Integer(Done) <> Length(Bytes)) then
    raise EDLRpcError.Create('the server does not take input (it has ended)');
end;

function TDLRpcClient.ReadLine(pDeadline: UInt64): string;
var
  Avail, Got: DWORD;
  Chunk: TBytes;
  Cut: Integer;
begin
  repeat
    Cut := -1;
    for var I: Integer := 0 to High(FPending) do
      if FPending[I] = LINE_FEED_BYTE then
      begin
        Cut := I;
        Break;
      end;
    if Cut >= 0 then
    begin
      Result := TEncoding.UTF8.GetString(FPending, 0, Cut).Trim;
      FPending := Copy(FPending, Cut + 1, MaxInt);
      Exit;
    end;
    Avail := 0;
    if not PeekNamedPipe(FStdOut, nil, 0, nil, @Avail, nil) then
      raise EDLRpcError.Create('the server has ended');
    if Avail > 0 then
    begin
      SetLength(Chunk, Avail);
      if not ReadFile(FStdOut, Chunk[0], Avail, Got, nil) then
        raise EDLRpcError.Create('the server has ended');
      Insert(Copy(Chunk, 0, Got), FPending, Length(FPending));
    end
    else
    begin
      if GetTickCount64 > pDeadline then
        raise EDLRpcError.Create('the server did not answer in time');
      Sleep(POLL_MS);
    end;
  until False;
end;

procedure TDLRpcClient.Send(const pMethod: string; pParams: TJSONObject; pId: Integer);
var
  Msg: TJSONObject;
begin
  Msg := TJSONObject.Create;
  try
    Msg.AddPair('jsonrpc', JSONRPC_VERSION);
    if pId > 0 then
      Msg.AddPair('id', TJSONNumber.Create(pId));
    Msg.AddPair('method', pMethod);
    if pParams <> nil then
    begin
      Msg.AddPair('params', pParams);
      pParams := nil;
    end;
    FLastRequest := Msg.ToJSON;
    WriteLine(FLastRequest);
  finally
    Msg.Free;
    pParams.Free;  // dl:ok free-of-parameter@7556 -- REVIEWED 2026-12-20 R20: documented ownership transfer, the caller hands the object over; nil after it joined Msg
  end;
end;

function TDLRpcClient.Request(const pMethod: string; pParams: TJSONObject): TJSONObject;
var
  Id: Integer;
  Deadline: UInt64;
  Msg: TJSONValue;
  Err, Res: TJSONValue;
begin
  if FProcess = 0 then
  begin
    pParams.Free;  // dl:ok free-of-parameter@7556 -- REVIEWED 2026-12-20 R20: documented ownership transfer: Request takes pParams over, also when it refuses
    raise EDLRpcError.Create('the server is not started');
  end;
  Inc(FNextId);
  Id := FNextId;
  Send(pMethod, pParams, Id);
  Deadline := GetTickCount64 + FTimeoutMs;
  repeat
    FLastResponse := ReadLine(Deadline);
    Msg := TJSONObject.ParseJSONValue(FLastResponse);
    try
      if (Msg is TJSONObject) and (TJSONObject(Msg).GetValue('id') <> nil)
        and (TJSONObject(Msg).GetValue('id').Value = IntToStr(Id)) then
      begin
        Err := TJSONObject(Msg).GetValue('error');
        if Err <> nil then
          raise EDLRpcError.Create(pMethod + ': ' + Err.ToJSON);
        Res := TJSONObject(Msg).GetValue('result');
        if Res is not TJSONObject then
          raise EDLRpcError.Create(pMethod + ': the answer has no result object');
        Exit(TJSONObject(Res.Clone));
      end;
    finally
      Msg.Free;
    end;
  until False;
end;

function TDLRpcClient.ListTools: TJSONArray;
var
  Reply: TJSONObject;
  All: TJSONValue;
begin
  Reply := Request('tools/list', nil);
  try
    All := Reply.GetValue('tools');
    if All is not TJSONArray then
      raise EDLRpcError.Create('tools/list: the answer has no tools array');
    Result := TJSONArray.Create;
    try
      for var Tool: TJSONValue in TJSONArray(All) do
        if not SameText(Tool.GetValue<string>('name', ''), RPC_HIDDEN_TOOL) then
          Result.AddElement(TJSONValue(Tool.Clone));
    except
      Result.Free;
      raise;
    end;
  finally
    Reply.Free;
  end;
end;

function TDLRpcClient.CallTool(const pName: string; pArgs: TJSONObject): TJSONObject;
var
  Params: TJSONObject;
begin
  if SameText(pName, RPC_HIDDEN_TOOL) then
  begin
    pArgs.Free;  // dl:ok free-of-parameter@0a39 -- REVIEWED 2026-12-20 R20: documented ownership transfer: CallTool takes pArgs over, also when it refuses
    raise EDLRpcError.Create(pName + ' spawns a compiler and is not offered here');
  end;
  if pArgs = nil then
    pArgs := TJSONObject.Create;
  if SameText(pName, RPC_DRY_RUN_TOOL) then
  begin
    pArgs.RemovePair('dry_run').Free;
    pArgs.AddPair('dry_run', TJSONBool.Create(True));
  end;
  Params := TJSONObject.Create;
  Params.AddPair('name', pName);
  Params.AddPair('arguments', pArgs);
  Result := Request('tools/call', Params);
end;

procedure TDLRpcClient.Stop;
begin
  if FProcess = 0 then
    Exit;
  if FStdIn <> 0 then
  begin
    CloseHandle(FStdIn);
    FStdIn := 0;
  end;
  if WaitForSingleObject(FProcess, STOP_WAIT_MS) = WAIT_TIMEOUT then
  begin
    TerminateProcess(FProcess, 1);
    WaitForSingleObject(FProcess, STOP_WAIT_MS);
  end;
  CloseHandles;
end;

end.
