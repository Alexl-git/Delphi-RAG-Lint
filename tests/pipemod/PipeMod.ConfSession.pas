unit PipeMod.ConfSession;

{ drag-lint 1.67 lane PIPEMOD-CONF (SPEC-PIPEMOD section 7 item 3): the two transports of the conformance suite and the
  host-side client it drives them with.
  * In-process: the module skeleton (RunProtocol) runs a driver factory on its own thread behind two anonymous pipes --
    the DLTester white-box half.
  * Out-of-process: a module exe in a child process (stdin / stdout / stderr pipes, a Job Object with
    KILL_ON_JOB_CLOSE, so no module outlives its session) -- the DLTester twin DLT.Ps2509.PipemodConformance half.
  The client speaks protocol dl-data 1 as a host would (requests with ids, row reads with the host chain, batched writes
  with window 1) and records everything a check needs: every control message, frames that were not frames, stray
  frames, the module's stderr / log, its exit code and (out-of-process) its peak working set. Test-only. }

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.JSON,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol,  // dl:ok uses-global-census@de31 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: constants only (protocol names, codes, defaults), no global variable
  DRagLint.PipeMod.Wire,  // dl:ok uses-global-census@9da4 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: constants only (protocol names, codes, defaults), no global variable
  DRagLint.PipeMod.Driver;

const
  /// <summary>Default time a reply may take (ms).</summary>
  CONF_REPLY_MS = 30000;
  /// <summary>Time a module gets to exit after close / end of input (ms, SPEC 3.6 close timeout).</summary>
  CONF_EXIT_MS = 10000;
  /// <summary>Exit code reported when a module did not exit in time (it is then killed).</summary>
  CONF_EXIT_HUNG = -1;
  /// <summary>WaitFor: a message with any id.</summary>
  CONF_ANY_ID = -2;
  /// <summary>Close: the module gave no closed reply.</summary>
  CONF_NO_CLOSED = -2;

type
  /// <summary>What the frame pump delivers.</summary>
  TPmConfEventKind = (
    /// <summary>A well-formed frame.</summary>
    ceFrame,
    /// <summary>The module's stdout ended.</summary>
    ceEnd,
    /// <summary>The module wrote bytes that are not a frame (the stream is then drained and dropped).</summary>
    ceBadFrame);

  /// <summary>One item of the frame pump.</summary>
  TPmConfEvent = record
    /// <summary>What happened.</summary>
    Kind: TPmConfEventKind;
    /// <summary>The frame (ceFrame).</summary>
    Frame: TPipeModFrame;
    /// <summary>Why the bytes were not a frame (ceBadFrame).</summary>
    Error: string;
  end;

  /// <summary>One module session: host -> module frames in, module -> host frames out.</summary>
  /// <remarks>Not thread-safe: one test thread drives it; a pump thread reads the module's output into a bounded
  /// queue (so a slow host still applies back-pressure through the pipe).</remarks>
  TPmConfSession = class abstract
  private
    FInbox: TThreadedQueue<TPmConfEvent>;
    FPump: TThread;
    FWriter: TPipeModFrameWriter;
    FInStream: THandleStream;
    FOutStream: THandleStream;
    FInWrite: THandle;
    FOutRead: THandle;
    FInputClosed: Boolean;
  protected
    /// <summary>Takes the host ends of the two pipes and starts the pump.</summary>
    /// <param name="pInWrite">Write end of the module's input (owned from now on).</param>
    /// <param name="pOutRead">Read end of the module's output (owned from now on).</param>
    procedure Attach(pInWrite, pOutRead: THandle);
    /// <summary>Joins the pump (after the module ended) and frees the host ends.</summary>
    procedure Detach;
  public
    /// <summary>Kills what is still running and frees everything.</summary>
    destructor Destroy; override;
    /// <summary>Sends one frame.</summary>
    /// <param name="pKind">PM_FRAME_CONTROL / PM_FRAME_ROWS / PM_FRAME_BLOB, or any byte (a malformed-frame test).</param>
    /// <param name="pPayload">The payload.</param>
    /// <returns>False when the module no longer reads (broken pipe).</returns>
    function Send(pKind: Byte; const pPayload: TBytes): Boolean;
    /// <summary>Sends one control message.</summary>
    /// <param name="pMsg">The message (not freed).</param>
    /// <returns>False when the module no longer reads.</returns>
    function SendMsg(const pMsg: TJSONObject): Boolean;
    /// <summary>Sends raw bytes (not a frame).</summary>
    /// <param name="pBytes">The bytes.</param>
    /// <returns>False when the module no longer reads.</returns>
    function SendRaw(const pBytes: TBytes): Boolean;
    /// <summary>The next pump item.</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <param name="pEvent">The item.</param>
    /// <returns>False on timeout.</returns>
    function Next(pTimeoutMs: Cardinal; out pEvent: TPmConfEvent): Boolean;
    /// <summary>Closes the module's input (end of input = "the host went away").</summary>
    procedure CloseInput;
    /// <summary>Waits for the module to end; kills it when it does not.</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <returns>Its exit code, CONF_EXIT_HUNG when it had to be killed.</returns>
    function WaitExit(pTimeoutMs: Cardinal): Integer; virtual; abstract;
    /// <summary>Ends the module at once (a process: TerminateProcess; in-process: cancel + end of input).</summary>
    procedure Kill; virtual; abstract;
    /// <summary>Everything the module wrote to stderr (in-process: its log lines).</summary>
    /// <returns>The text.</returns>
    function StderrText: string; virtual; abstract;
    /// <summary>Peak working set of the module process in bytes.</summary>
    /// <returns>-1 in-process (not measurable).</returns>
    function PeakWorkingSet: Int64; virtual; abstract;
    /// <summary>Bitness of the code running the module (32 / 64).</summary>
    /// <returns>The bitness.</returns>
    function Bitness: Integer; virtual; abstract;
    /// <summary>True for a child process.</summary>
    /// <returns>The flag.</returns>
    function IsProcess: Boolean; virtual; abstract;
    /// <summary>The command line the module was started with ('' in-process).</summary>
    /// <returns>The command line.</returns>
    function CommandLine: string; virtual; abstract;
  end;

  /// <summary>Makes the driver of an in-process session (fault switches passed through, fake only).</summary>
  TPmConfFactory = reference to function(const pFaults: string): TPipeModDriverFactory;

  /// <summary>A pre-computed write batch: the R payload, its B payloads, its row count.</summary>
  TPmConfBatch = record
    /// <summary>Batch number.</summary>
    Number: Cardinal;
    /// <summary>Rows in the batch.</summary>
    Rows: Integer;
    /// <summary>The R payload.</summary>
    RPayload: TBytes;
    /// <summary>The B payloads in order.</summary>
    BPayloads: TArray<TBytes>;
  end;

  /// <summary>How a read is consumed.</summary>
  TPmConfReadMode = (
    /// <summary>Decode every row (values are compared).</summary>
    rmDecode,
    /// <summary>Count rows from the R headers only (big streams).</summary>
    rmCount);

  /// <summary>Called after every R frame of a read (with its B frames): the 0-based index of the frame.</summary>
  TPmConfFrameProc = reference to procedure(pIndex: Integer);

  /// <summary>What one read delivered.</summary>
  TPmConfRead = record
    /// <summary>read-end arrived.</summary>
    Done: Boolean;
    /// <summary>Code of the error that answered the read ('' = none).</summary>
    ErrorCode: string;
    /// <summary>Why the read is incomplete when neither read-end nor an error came (timeout, end, bad frame).</summary>
    Failure: string;
    /// <summary>read-begin arrived.</summary>
    Begun: Boolean;
    /// <summary>R frames that came before read-begin.</summary>
    RowsBeforeBegin: Integer;
    /// <summary>Columns of read-begin.</summary>
    Columns: TArray<TPipeModColumn>;
    /// <summary>Decoded rows (rmDecode).</summary>
    Rows: TArray<TPipeModRow>;
    /// <summary>Rows received.</summary>
    RowCount: Int64;
    /// <summary>Batch number of each R frame.</summary>
    BatchNumbers: TArray<Cardinal>;
    /// <summary>Row count of each R frame.</summary>
    BatchRows: TArray<Cardinal>;
    /// <summary>Payload size of each R frame.</summary>
    PayloadSizes: TArray<Integer>;
    /// <summary>The host chain after each batch.</summary>
    BatchChains: TArray<string>;
    /// <summary>B frames received.</summary>
    ChunkCount: Integer;
    /// <summary>Largest B payload.</summary>
    MaxChunk: Integer;
    /// <summary>Largest frame payload of any kind.</summary>
    MaxPayload: Integer;
    /// <summary>The host's chain over every R / B frame.</summary>
    HostChain: string;
    /// <summary>read-end rows / batches / chain / id.</summary>
    EndRows, EndBatches, EndId: Int64;
    /// <summary>read-end chain.</summary>
    EndChain: string;
    /// <summary>The id the read was sent with.</summary>
    RequestId: Int64;
  end;

  /// <summary>A host speaking dl-data 1 to one session.</summary>
  /// <remarks>Owns the session. Every control message received is kept (Messages) for later assertions.</remarks>
  TPmConfClient = class  // dl:ok high-response@3b03 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: the host side of protocol dl-data 1 for the suite, one client per session by design
  private
    FSession: TPmConfSession;
    FNextId: Int64;
    FMessages: TObjectList<TJSONObject>;
    FConsumed: Integer;
    FBadFrames: TStringList;
    FStrayFrames: Integer;
    FEnded: Boolean;
    FFailure: string;
    FTimeoutMs: Cardinal;
    FWatch: string;
    FWatchHits: Integer;
    FOutBytes: Int64;
    FFirstEvent: TPmConfEvent;
    FHaveFirst: Boolean;
    procedure Take(const pEvent: TPmConfEvent);
    function Pump(pTimeoutMs: Cardinal; out pEvent: TPmConfEvent): Boolean;
  public
    /// <summary>Creates a client over a session.</summary>
    /// <param name="pSession">The session (owned).</param>
    /// <param name="pTimeoutMs">Default reply timeout.</param>
    constructor Create(const pSession: TPmConfSession; pTimeoutMs: Cardinal = CONF_REPLY_MS);
    /// <summary>Kills the module when it still runs.</summary>
    destructor Destroy; override;
    /// <summary>Allocates the next request id.</summary>
    /// <returns>The id.</returns>
    function NewId: Int64;
    /// <summary>Sends a request and waits for the message carrying its id.</summary>
    /// <param name="pMsg">The request; an "id" is added; freed here.</param>
    /// <param name="pTimeoutMs">0 = the default timeout.</param>
    /// <returns>The reply (owned by the client) or nil (Failure says why).</returns>
    function Request(const pMsg: TJSONObject; pTimeoutMs: Cardinal = 0): TJSONObject;
    /// <summary>Request of a JSON text.</summary>
    /// <param name="pJson">A JSON object text.</param>
    /// <param name="pTimeoutMs">0 = the default timeout.</param>
    /// <returns>The reply or nil.</returns>
    function RequestText(const pJson: string; pTimeoutMs: Cardinal = 0): TJSONObject;
    /// <summary>Waits for a control message by name (an error always matches).</summary>
    /// <param name="pNames">Message names.</param>
    /// <param name="pId">Required id; CONF_ANY_ID = any.</param>
    /// <param name="pTimeoutMs">0 = the default timeout.</param>
    /// <returns>The message or nil.</returns>
    function WaitFor(const pNames: TArray<string>; pId: Int64; pTimeoutMs: Cardinal = 0): TJSONObject;
    /// <summary>Runs a read and consumes its frames up to read-end or the error answering it.</summary>
    /// <param name="pRead">The request.</param>
    /// <param name="pMode">Decode rows or only count them.</param>
    /// <param name="pOnFrame">Called after each R frame (nil = none).</param>
    /// <param name="pTimeoutMs">Longest gap between two frames (0 = the default).</param>
    /// <returns>What arrived.</returns>
    function Read(const pRead: TPipeModRead; pMode: TPmConfReadMode = rmDecode; const pOnFrame: TPmConfFrameProc = nil;
      pTimeoutMs: Cardinal = 0): TPmConfRead;
    /// <summary>Sends one pre-computed batch.</summary>
    /// <param name="pBatch">The batch.</param>
    /// <param name="pChunks">B frames to send (-1 = all).</param>
    /// <returns>False when the module no longer reads.</returns>
    function SendBatch(const pBatch: TPmConfBatch; pChunks: Integer = -1): Boolean;
    /// <summary>Ends the session in order: close, then the exit code.</summary>
    /// <returns>The exit code (CONF_EXIT_HUNG when killed); CONF_NO_CLOSED when close got no closed reply.</returns>
    function Close: Integer;
    /// <summary>Ends the input and waits for the exit code.</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <returns>The exit code or CONF_EXIT_HUNG.</returns>
    function Finish(pTimeoutMs: Cardinal = CONF_EXIT_MS): Integer;
    /// <summary>Counts the control messages with a name (all received so far).</summary>
    /// <param name="pName">The name.</param>
    /// <returns>The count.</returns>
    function CountOf(const pName: string): Integer;
    /// <summary>The session.</summary>
    property Session: TPmConfSession read FSession;
    /// <summary>Every control message received.</summary>
    property Messages: TObjectList<TJSONObject> read FMessages;
    /// <summary>Why the last wait failed ('' = it did not).</summary>
    property Failure: string read FFailure;
    /// <summary>Descriptions of output that was not frames.</summary>
    property BadFrames: TStringList read FBadFrames;
    /// <summary>R / B frames that arrived outside a read.</summary>
    property StrayFrames: Integer read FStrayFrames;
    /// <summary>True once the module's output ended.</summary>
    property Ended: Boolean read FEnded;
    /// <summary>Text searched in every frame payload received (the C-CRED canary; '' = none).</summary>
    property Watch: string read FWatch write FWatch;
    /// <summary>Frames whose payload contained Watch.</summary>
    property WatchHits: Integer read FWatchHits;
    /// <summary>Payload bytes received.</summary>
    property OutBytes: Int64 read FOutBytes;
    /// <summary>The first thing the module produced (valid when HaveFirst).</summary>
    property FirstEvent: TPmConfEvent read FFirstEvent;
    /// <summary>True once anything arrived.</summary>
    property HaveFirst: Boolean read FHaveFirst;
    /// <summary>Default reply timeout.</summary>
    property TimeoutMs: Cardinal read FTimeoutMs write FTimeoutMs;
  end;

/// <summary>An in-process session: RunProtocol(factory) on its own thread behind two pipes.</summary>
/// <param name="pFactory">The driver factory.</param>
/// <returns>The session.</returns>
function PmConfInProcSession(const pFactory: TPipeModDriverFactory): TPmConfSession;

/// <summary>An out-of-process session: the module exe as a child process in a kill-on-close Job Object.</summary>
/// <param name="pExe">The module exe.</param>
/// <param name="pEnv">Environment variables set for the child only ("NAME=value"; '' value = removed).</param>
/// <returns>The session.</returns>
/// <exception cref="EOSError">The process could not be started.</exception>
function PmConfProcessSession(const pExe: string; const pEnv: TArray<string>): TPmConfSession;

/// <summary>Runs a module exe with arguments (the standalone CLI) and captures its output.</summary>
/// <param name="pExe">The exe.</param>
/// <param name="pArgs">Arguments (quoted here when needed).</param>
/// <param name="pEnv">Environment variables for the child ("NAME=value").</param>
/// <param name="pTimeoutMs">Longest run; the process is killed after it.</param>
/// <param name="pStdout">Everything written to stdout (UTF-8).</param>
/// <param name="pStderr">Everything written to stderr (UTF-8).</param>
/// <param name="pCommandLine">The command line used.</param>
/// <returns>The exit code, CONF_EXIT_HUNG when killed.</returns>
function PmConfRunExe(const pExe: string; const pArgs, pEnv: TArray<string>; pTimeoutMs: Cardinal; out pStdout,
  pStderr, pCommandLine: string): Integer;

/// <summary>Encodes rows into write batches as a host would (closing a batch at pBatchRows or after a blob
/// reference).</summary>
/// <param name="pColumns">The columns.</param>
/// <param name="pRows">The rows.</param>
/// <param name="pBatchRows">Rows per batch.</param>
/// <param name="pFirstBatch">Number of the first batch.</param>
/// <returns>The batches.</returns>
function PmConfEncodeBatches(const pColumns: TArray<TPipeModColumn>; const pRows: TArray<TPipeModRow>;
  pBatchRows: Integer; pFirstBatch: Cardinal = 0): TArray<TPmConfBatch>;

/// <summary>The host chain over a range of batches.</summary>
/// <param name="pTable">Table (seeds chain(0) when pStart is '').</param>
/// <param name="pBatches">The batches.</param>
/// <param name="pFrom">First index.</param>
/// <param name="pTo">Last index (inclusive; pFrom - 1 = none).</param>
/// <param name="pStart">Chain to continue from ('' = chain(0)).</param>
/// <returns>The chain hex.</returns>
function PmConfChainOf(const pTable: string; const pBatches: TArray<TPmConfBatch>; pFrom, pTo: Integer;
  const pStart: string = ''): string;

/// <summary>Rows of a range of batches.</summary>
/// <param name="pBatches">The batches.</param>
/// <param name="pFrom">First index.</param>
/// <param name="pTo">Last index (inclusive).</param>
/// <returns>The row count.</returns>
function PmConfRowsOf(const pBatches: TArray<TPmConfBatch>; pFrom, pTo: Integer): Int64;

implementation

{$WARN SYMBOL_PLATFORM OFF} { Windows-only test harness: Win32Check, CreatePipe, Job Objects }

uses
  Winapi.PsAPI,
  System.Math,
  DRagLint.PipeMod.ModuleMain;

const
  INBOX_DEPTH = 64;
  POP_SLICE_MS = 100;
  JOIN_MS = 5000;
  ERR_CAP = 4 * 1024 * 1024;
  DRAIN_BUFFER = 65536;
  KILL_EXIT = 9;
  BITS_PER_BYTE = 8;
  WOW64_BITS = 32;
  NATIVE64_BITS = 64;

type
  { reads frames from the module's output into the inbox }
  TPmConfPump = class(TThread)
  private
    FStream: TStream;
    FInbox: TThreadedQueue<TPmConfEvent>;
    procedure Push(const pEvent: TPmConfEvent);
    procedure PumpFrames;
  protected
    procedure Execute; override;
  public
    constructor Create(const pStream: TStream; const pInbox: TThreadedQueue<TPmConfEvent>);
  end;

  { reads a raw stream (stderr, or stdout of a CLI run) into bytes }
  TPmConfRawPump = class(TThread)
  private
    FHandle: THandle;
    FLock: TCriticalSection;
    FData: TBytesStream;
    FError: string;
  protected
    procedure Execute; override;
  public
    constructor Create(pHandle: THandle);
    destructor Destroy; override;
    function Text: string;
  end;

  TPmConfModuleThread = class(TThread)
  private
    FFactory: TPipeModDriverFactory;
    FInput: THandleStream;
    FOutput: THandleStream;
    FInRead: THandle;
    FOutWrite: THandle;
    FCode: Integer;
    FLog: TStringList;
    FLock: TCriticalSection;
  protected
    procedure Execute; override;
  public
    constructor Create(const pFactory: TPipeModDriverFactory; pInRead, pOutWrite: THandle);
    destructor Destroy; override;
    function LogText: string;
    procedure AddLog(const pLine: string);
  end;

  TPmConfInProcSession = class(TPmConfSession)
  private
    FModule: TPmConfModuleThread;
    FExit: Integer;
    FExited: Boolean;
  public
    constructor Create(const pFactory: TPipeModDriverFactory);
    destructor Destroy; override;
    function WaitExit(pTimeoutMs: Cardinal): Integer; override;
    procedure Kill; override;
    function StderrText: string; override;
    function PeakWorkingSet: Int64; override;
    function Bitness: Integer; override;
    function IsProcess: Boolean; override;
    function CommandLine: string; override;
  end;

  TPmConfProcSession = class(TPmConfSession)
  private
    FProcess: THandle;
    FJob: THandle;
    FErr: TPmConfRawPump;
    FCommandLine: string;
    FExit: Integer;
    FExited: Boolean;
  public
    constructor Create(const pExe: string; const pEnv: TArray<string>);
    destructor Destroy; override;
    function WaitExit(pTimeoutMs: Cardinal): Integer; override;
    procedure Kill; override;
    function StderrText: string; override;
    function PeakWorkingSet: Int64; override;
    function Bitness: Integer; override;
    function IsProcess: Boolean; override;
    function CommandLine: string; override;
  end;

  { one child process with redirected stdio }
  TPmConfChild = record
    Process: THandle;
    Job: THandle;
    InWrite: THandle;
    OutRead: THandle;
    ErrRead: THandle;
    CommandLine: string;
  end;

function QuoteArg(const pArg: string): string;
begin
  if (pArg <> '') and (pArg.IndexOfAny([' ', #9, '"']) < 0) then
    Exit(pArg);
  Result := '"' + StringReplace(pArg, '"', '\"', [rfReplaceAll]) + '"';
end;

procedure SetEnvList(const pEnv: TArray<string>; out pOld: TArray<string>);
var
  VAt: Integer;
  VName: string;
begin
  pOld := nil;
  for var VItem in pEnv do
  begin
    VAt := Pos('=', VItem);
    if VAt <= 1 then
      Continue;
    VName := Copy(VItem, 1, VAt - 1);
    pOld := pOld + [VName + '=' + GetEnvironmentVariable(VName)];
    if VAt = Length(VItem) then
      SetEnvironmentVariable(PChar(VName), nil)
    else
      SetEnvironmentVariable(PChar(VName), PChar(Copy(VItem, VAt + 1, MaxInt)));
  end;
end;

procedure RestoreEnv(const pOld: TArray<string>);
var
  VAt: Integer;
  VName: string;
begin
  for var VItem in pOld do
  begin
    VAt := Pos('=', VItem);
    VName := Copy(VItem, 1, VAt - 1);
    if VAt = Length(VItem) then
      SetEnvironmentVariable(PChar(VName), nil)
    else
      SetEnvironmentVariable(PChar(VName), PChar(Copy(VItem, VAt + 1, MaxInt)));
  end;
end;

function StartChild(const pExe: string; const pArgs, pEnv: TArray<string>): TPmConfChild;
var
  VSa: TSecurityAttributes;
  VInRead, VOutWrite, VErrWrite: THandle;
  VSi: TStartupInfo;
  VPi: TProcessInformation;
  VLimits: TJobObjectExtendedLimitInformation;
  VOld: TArray<string>;
  VCmd: string;
  VOk: Boolean;
begin
  Result := Default(TPmConfChild);
  VSa := Default(TSecurityAttributes);
  VSa.nLength := SizeOf(VSa);
  VSa.bInheritHandle := True;
  Win32Check(CreatePipe(VInRead, Result.InWrite, @VSa, 0));
  Win32Check(CreatePipe(Result.OutRead, VOutWrite, @VSa, 0));
  Win32Check(CreatePipe(Result.ErrRead, VErrWrite, @VSa, 0));
  SetHandleInformation(Result.InWrite, HANDLE_FLAG_INHERIT, 0);
  SetHandleInformation(Result.OutRead, HANDLE_FLAG_INHERIT, 0);
  SetHandleInformation(Result.ErrRead, HANDLE_FLAG_INHERIT, 0);
  VCmd := QuoteArg(pExe);
  for var VArg in pArgs do
    VCmd := VCmd + ' ' + QuoteArg(VArg);
  Result.CommandLine := VCmd;  // dl:ok taint-command-injection@4f38 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: test harness: starts the module exe named on the tester's own command line (the module under test); no shell, the path goes in lpApplicationName
  VSi := Default(TStartupInfo);
  VSi.cb := SizeOf(VSi);
  VSi.dwFlags := STARTF_USESTDHANDLES;
  VSi.hStdInput := VInRead;
  VSi.hStdOutput := VOutWrite;
  VSi.hStdError := VErrWrite;
  UniqueString(VCmd);
  SetEnvList(pEnv, VOld);
  try
    VOk := CreateProcess(PChar(pExe), PChar(VCmd), nil, nil, True, CREATE_SUSPENDED or CREATE_NO_WINDOW, nil, nil, VSi,  // dl:ok taint-command-injection@07db -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: test harness: starts the module exe named on the tester's own command line (the module under test); no shell, the path goes in lpApplicationName
      VPi);
  finally
    RestoreEnv(VOld);
  end;
  CloseHandle(VInRead);
  CloseHandle(VOutWrite);
  CloseHandle(VErrWrite);
  if not VOk then
  begin
    CloseHandle(Result.InWrite);
    CloseHandle(Result.OutRead);
    CloseHandle(Result.ErrRead);
    RaiseLastOSError;
  end;
  Result.Process := VPi.hProcess;
  Result.Job := CreateJobObject(nil, nil);
  if Result.Job <> 0 then
  begin
    VLimits := Default(TJobObjectExtendedLimitInformation);
    VLimits.BasicLimitInformation.LimitFlags := JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    SetInformationJobObject(Result.Job, JobObjectExtendedLimitInformation, @VLimits, SizeOf(VLimits));
    AssignProcessToJobObject(Result.Job, VPi.hProcess);
  end;
  ResumeThread(VPi.hThread);
  CloseHandle(VPi.hThread);
end;

{ ---- TPmConfPump ---- }

constructor TPmConfPump.Create(const pStream: TStream; const pInbox: TThreadedQueue<TPmConfEvent>);
begin
  inherited Create(True);
  FStream := pStream;
  FInbox := pInbox;
end;

procedure TPmConfPump.Push(const pEvent: TPmConfEvent);
begin
  FInbox.PushItem(pEvent);
end;

procedure TPmConfPump.Execute;
var
  VEvent: TPmConfEvent;
begin
  try
    PumpFrames;
  except
    on E: Exception do
    begin
      VEvent := Default(TPmConfEvent);
      VEvent.Kind := ceBadFrame;
      VEvent.Error := 'conformance pump failed: ' + E.ClassName + ': ' + E.Message;
      FInbox.PushItem(VEvent);
    end;
  end;
end;

procedure TPmConfPump.PumpFrames;
var
  VReader: TPipeModFrameReader;
  VEvent: TPmConfEvent;
  VBuffer: TBytes;
  VDrained: Integer;
begin
  VReader := TPipeModFrameReader.Create(FStream, PM_DEFAULT_MAX_FRAME);
  try
    while True do
    begin
      VEvent := Default(TPmConfEvent);
      try
        if not VReader.ReadFrame(VEvent.Frame) then
        begin
          VEvent.Kind := ceEnd;
          Push(VEvent);
          Exit;
        end;
        VEvent.Kind := ceFrame;
        Push(VEvent);
      except
        on E: Exception do
        begin
          VEvent.Kind := ceBadFrame;
          VEvent.Error := E.Message;
          Push(VEvent);
          { the stream cannot be resynchronised: drain it so the module never blocks on a full pipe }
          SetLength(VBuffer, DRAIN_BUFFER);
          repeat
            VDrained := FStream.Read(VBuffer[0], DRAIN_BUFFER);
          until VDrained <= 0;
          VEvent := Default(TPmConfEvent);
          VEvent.Kind := ceEnd;
          Push(VEvent);
          Exit;
        end;
      end;
    end;
  finally
    VReader.Free;
  end;
end;

{ ---- TPmConfRawPump ---- }

constructor TPmConfRawPump.Create(pHandle: THandle);
begin
  inherited Create(True);
  FHandle := pHandle;
  FLock := TCriticalSection.Create;
  FData := TBytesStream.Create;
end;

destructor TPmConfRawPump.Destroy;
begin
  FData.Free;
  FLock.Free;
  inherited;
end;

procedure TPmConfRawPump.Execute;
var
  VBuffer: array[0..4095] of Byte;
  VRead: DWORD;
begin
  try
    while ReadFile(FHandle, VBuffer, SizeOf(VBuffer), VRead, nil) and (VRead > 0) do
    begin
      FLock.Enter;
      try
        if FData.Size < ERR_CAP then
          FData.WriteBuffer(VBuffer, VRead);
      finally
        FLock.Leave;
      end;
    end;
  except  // dl:ok try-except-swallowed@2189 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: the error is kept in FError and printed by Text with the captured stream
    on E: Exception do
      FError := E.ClassName + ': ' + E.Message; { what was read stays readable through Text }
  end;
end;

function TPmConfRawPump.Text: string;
begin
  FLock.Enter;
  try
    try
      Result := TEncoding.UTF8.GetString(FData.Bytes, 0, FData.Size);
    except
      on EEncodingError do
        Result := TEncoding.ANSI.GetString(FData.Bytes, 0, FData.Size); { not UTF-8 (noise): searchable anyway }
    end;
    if FError <> '' then
      Result := Result + sLineBreak + '[conformance: reading this stream failed: ' + FError + ']';
  finally
    FLock.Leave;
  end;
end;

{ ---- TPmConfSession ---- }

procedure TPmConfSession.Attach(pInWrite, pOutRead: THandle);
begin
  FInWrite := pInWrite;
  FOutRead := pOutRead;
  FInStream := THandleStream.Create(pInWrite);
  FOutStream := THandleStream.Create(pOutRead);
  FWriter := TPipeModFrameWriter.Create(FInStream, PM_DEFAULT_MAX_FRAME * 2);
  FInbox := TThreadedQueue<TPmConfEvent>.Create(INBOX_DEPTH, INFINITE, POP_SLICE_MS);
  FPump := TPmConfPump.Create(FOutStream, FInbox);
  FPump.Start;
end;

procedure TPmConfSession.Detach;
begin
  CloseInput;
  if FPump <> nil then
  begin
    FInbox.DoShutDown;
    if WaitForSingleObject(FPump.Handle, JOIN_MS) <> WAIT_OBJECT_0 then
    begin
      CancelSynchronousIo(FPump.Handle);
      WaitForSingleObject(FPump.Handle, JOIN_MS);
    end;
    if FPump.Finished then
      FPump.Free;
    FPump := nil;
  end;
  FreeAndNil(FWriter);
  FreeAndNil(FInStream);
  FreeAndNil(FOutStream);
  if FOutRead <> 0 then
    CloseHandle(FOutRead);
  FOutRead := 0;
  FreeAndNil(FInbox);
end;

destructor TPmConfSession.Destroy;
begin
  Detach;
  inherited;
end;

function TPmConfSession.Send(pKind: Byte; const pPayload: TBytes): Boolean;
var
  VHeader: TBytes;
  VLen: Cardinal;
begin
  if FInputClosed then
    Exit(False);
  { built by hand so a malformed-frame test can send any type byte }
  SetLength(VHeader, PM_FRAME_HEADER);
  VHeader[0] := Ord('D');
  VHeader[1] := Ord('L');
  VHeader[2] := pKind;
  VHeader[3] := 0;
  VLen := Length(pPayload);
  Move(VLen, VHeader[4], SizeOf(VLen));
  Result := SendRaw(VHeader + pPayload);
end;

function TPmConfSession.SendMsg(const pMsg: TJSONObject): Boolean;
begin
  Result := Send(PM_FRAME_CONTROL, PmJsonBytes(pMsg));
end;

function TPmConfSession.SendRaw(const pBytes: TBytes): Boolean;
var
  VDone, VWritten: DWORD;
begin
  if FInputClosed then
    Exit(False);
  VDone := 0;
  while VDone < DWORD(Length(pBytes)) do
  begin
    if not WriteFile(FInWrite, pBytes[VDone], DWORD(Length(pBytes)) - VDone, VWritten, nil) or (VWritten = 0) then
      Exit(False);
    Inc(VDone, VWritten);
  end;
  Result := True;
end;

function TPmConfSession.Next(pTimeoutMs: Cardinal; out pEvent: TPmConfEvent): Boolean;
var
  VDeadline: UInt64;
begin
  VDeadline := TThread.GetTickCount64 + pTimeoutMs;
  repeat
    case FInbox.PopItem(pEvent) of
      wrSignaled:
        Exit(True);
      wrAbandoned:
        begin
          pEvent := Default(TPmConfEvent);
          pEvent.Kind := ceEnd;
          Exit(True);
        end;
    end;
  until TThread.GetTickCount64 >= VDeadline;
  Result := False;
end;

procedure TPmConfSession.CloseInput;
begin
  if FInputClosed then
    Exit;
  FInputClosed := True;
  FreeAndNil(FWriter);
  FreeAndNil(FInStream);
  if FInWrite <> 0 then
    CloseHandle(FInWrite);
  FInWrite := 0;
end;

{ ---- TPmConfModuleThread ---- }

constructor TPmConfModuleThread.Create(const pFactory: TPipeModDriverFactory; pInRead, pOutWrite: THandle);
begin
  inherited Create(True);
  FFactory := pFactory;
  FInRead := pInRead;
  FOutWrite := pOutWrite;
  FInput := THandleStream.Create(pInRead);
  FOutput := THandleStream.Create(pOutWrite);
  FLog := TStringList.Create;
  FLock := TCriticalSection.Create;
  FCode := CONF_EXIT_HUNG;
end;

destructor TPmConfModuleThread.Destroy;
begin
  FLock.Free;
  FLog.Free;
  FInput.Free;
  FOutput.Free;
  if FInRead <> 0 then
    CloseHandle(FInRead);
  inherited;
end;

procedure TPmConfModuleThread.Execute;
begin
  try
    FCode := RunProtocol(FFactory, FInput, FOutput, AddLog);
  except
    on E: Exception do
    begin
      FCode := CONF_EXIT_HUNG;
      AddLog('RunProtocol raised ' + E.ClassName + ': ' + E.Message);
    end;
  end;
  { end of the module's output: the host pump sees EOF, as after a process exit; and of its input: a host blocked
    writing a frame the module stopped reading (a refused oversize frame) gets a broken pipe, as after an exit }
  FreeAndNil(FOutput);
  CloseHandle(FOutWrite);
  FOutWrite := 0;
  FreeAndNil(FInput);
  CloseHandle(FInRead);
  FInRead := 0;
end;

procedure TPmConfModuleThread.AddLog(const pLine: string);
begin
  FLock.Enter;
  try
    FLog.Add(pLine);
  finally
    FLock.Leave;
  end;
end;

function TPmConfModuleThread.LogText: string;
begin
  FLock.Enter;
  try
    Result := FLog.Text;
  finally
    FLock.Leave;
  end;
end;

{ ---- TPmConfInProcSession ---- }

constructor TPmConfInProcSession.Create(const pFactory: TPipeModDriverFactory);
var
  VInRead, VInWrite, VOutRead, VOutWrite: THandle;
begin
  inherited Create;
  Win32Check(CreatePipe(VInRead, VInWrite, nil, 0));
  Win32Check(CreatePipe(VOutRead, VOutWrite, nil, 0));
  FModule := TPmConfModuleThread.Create(pFactory, VInRead, VOutWrite);
  Attach(VInWrite, VOutRead);
  FModule.Start;
end;

destructor TPmConfInProcSession.Destroy;
begin
  if not FExited then
    WaitExit(CONF_EXIT_MS);
  Detach;
  if (FModule <> nil) and FModule.Finished then
    FModule.Free; { else: a module that never returned; leaking beats an access violation }
  inherited;
end;

function TPmConfInProcSession.WaitExit(pTimeoutMs: Cardinal): Integer;
begin
  if not FExited then
  begin
    if WaitForSingleObject(FModule.Handle, pTimeoutMs) <> WAIT_OBJECT_0 then
    begin
      Kill;
      if WaitForSingleObject(FModule.Handle, pTimeoutMs) <> WAIT_OBJECT_0 then
        Exit(CONF_EXIT_HUNG);
      FExit := CONF_EXIT_HUNG;
    end
    else
      FExit := FModule.FCode;
    FExited := True;
  end;
  Result := FExit;
end;

procedure TPmConfInProcSession.Kill;
var
  VCancel: TJSONObject;
begin
  { a thread cannot be killed: stop what runs (cancel), then end its input }
  VCancel := PmMessage(PM_T_CANCEL, 0);
  try
    SendMsg(VCancel);
  finally
    VCancel.Free;
  end;
  CloseInput;
end;

function TPmConfInProcSession.StderrText: string;
begin
  Result := FModule.LogText;
end;

function TPmConfInProcSession.PeakWorkingSet: Int64;
begin
  Result := -1;
end;

function TPmConfInProcSession.Bitness: Integer;
begin
  Result := SizeOf(Pointer) * BITS_PER_BYTE;
end;

function TPmConfInProcSession.IsProcess: Boolean;
begin
  Result := False;
end;

function TPmConfInProcSession.CommandLine: string;
begin
  Result := '';
end;

{ ---- TPmConfProcSession ---- }

constructor TPmConfProcSession.Create(const pExe: string; const pEnv: TArray<string>);
var
  VChild: TPmConfChild;
begin
  inherited Create;
  VChild := StartChild(pExe, nil, pEnv);
  FProcess := VChild.Process;
  FJob := VChild.Job;
  FCommandLine := VChild.CommandLine;
  FErr := TPmConfRawPump.Create(VChild.ErrRead);
  FErr.Start;
  Attach(VChild.InWrite, VChild.OutRead);
end;

destructor TPmConfProcSession.Destroy;
begin
  if not FExited then
    WaitExit(CONF_EXIT_MS);
  Detach;
  if FErr <> nil then
  begin
    if WaitForSingleObject(FErr.Handle, JOIN_MS) <> WAIT_OBJECT_0 then
      CancelSynchronousIo(FErr.Handle);
    WaitForSingleObject(FErr.Handle, JOIN_MS);
    CloseHandle(FErr.FHandle);
    if FErr.Finished then
      FErr.Free;
  end;
  if FJob <> 0 then
    CloseHandle(FJob); { KILL_ON_JOB_CLOSE: nothing outlives the session }
  if FProcess <> 0 then
    CloseHandle(FProcess);
  inherited;
end;

function TPmConfProcSession.WaitExit(pTimeoutMs: Cardinal): Integer;
var
  VCode: DWORD;
begin
  if not FExited then
  begin
    if WaitForSingleObject(FProcess, pTimeoutMs) <> WAIT_OBJECT_0 then
    begin
      Kill;
      WaitForSingleObject(FProcess, JOIN_MS);
      FExit := CONF_EXIT_HUNG;
    end
    else if GetExitCodeProcess(FProcess, VCode) then
      FExit := Integer(VCode)
    else
      FExit := CONF_EXIT_HUNG;
    FExited := True;
  end;
  Result := FExit;
end;

procedure TPmConfProcSession.Kill;
begin
  TerminateProcess(FProcess, KILL_EXIT);
  WaitForSingleObject(FProcess, JOIN_MS);
end;

function TPmConfProcSession.StderrText: string;
begin
  Result := FErr.Text;
end;

function TPmConfProcSession.PeakWorkingSet: Int64;
var
  VCounters: TProcessMemoryCounters;
begin
  VCounters := Default(TProcessMemoryCounters);
  VCounters.cb := SizeOf(VCounters);
  Result := if GetProcessMemoryInfo(FProcess, @VCounters, SizeOf(VCounters)) then Int64(VCounters.PeakWorkingSetSize)
    else -1;
end;

function TPmConfProcSession.Bitness: Integer;
var
  VWow: BOOL;
begin
  { a 64-bit OS is assumed (the build box): a WOW64 child is a 32-bit module }
  Result := if IsWow64Process(FProcess, VWow) and VWow then WOW64_BITS else NATIVE64_BITS;
end;

function TPmConfProcSession.IsProcess: Boolean;
begin
  Result := True;
end;

function TPmConfProcSession.CommandLine: string;
begin
  Result := FCommandLine;
end;

{ ---- factories ---- }

function PmConfInProcSession(const pFactory: TPipeModDriverFactory): TPmConfSession;
begin
  Result := TPmConfInProcSession.Create(pFactory);
end;

function PmConfProcessSession(const pExe: string; const pEnv: TArray<string>): TPmConfSession;
begin
  Result := TPmConfProcSession.Create(pExe, pEnv);
end;

function PmConfRunExe(const pExe: string; const pArgs, pEnv: TArray<string>; pTimeoutMs: Cardinal; out pStdout,
  pStderr, pCommandLine: string): Integer;
var
  VChild: TPmConfChild;
  VOut, VErr: TPmConfRawPump;
  VCode: DWORD;
begin
  VChild := StartChild(pExe, pArgs, pEnv);
  pCommandLine := VChild.CommandLine;
  CloseHandle(VChild.InWrite); { no stdin: --password-stdin is not used by the suite }
  VOut := TPmConfRawPump.Create(VChild.OutRead);
  VErr := TPmConfRawPump.Create(VChild.ErrRead);
  try
    VOut.Start;
    VErr.Start;
    if WaitForSingleObject(VChild.Process, pTimeoutMs) <> WAIT_OBJECT_0 then
    begin
      TerminateProcess(VChild.Process, KILL_EXIT);
      WaitForSingleObject(VChild.Process, JOIN_MS);
      Result := CONF_EXIT_HUNG;
    end
    else if GetExitCodeProcess(VChild.Process, VCode) then
      Result := Integer(VCode)
    else
      Result := CONF_EXIT_HUNG;
    VOut.WaitFor;
    VErr.WaitFor;
    pStdout := VOut.Text;
    pStderr := VErr.Text;
  finally
    VOut.Free;
    VErr.Free;
    CloseHandle(VChild.OutRead);
    CloseHandle(VChild.ErrRead);
    if VChild.Job <> 0 then
      CloseHandle(VChild.Job);
    CloseHandle(VChild.Process);
  end;
end;

{ ---- batches ---- }

function PmConfEncodeBatches(const pColumns: TArray<TPipeModColumn>; const pRows: TArray<TPipeModRow>;
  pBatchRows: Integer; pFirstBatch: Cardinal): TArray<TPmConfBatch>;
var
  VWriter: TPipeModBatchWriter;
  VBatches: TArray<TPmConfBatch>;

  procedure Flush;
  var
    VBatch: TPmConfBatch;
    VData: TBytes;
    VOffset, VCount: Integer;
  begin
    VBatch := Default(TPmConfBatch);
    VBatch.Number := VWriter.Batch;
    VBatch.Rows := VWriter.RowCount;
    VBatch.RPayload := VWriter.Payload;
    for var VBlob in VWriter.Blobs do
    begin
      VData := if VBlob.Blob <> nil then PmBlobBytes(VBlob.Blob) else VBlob.Data;
      VOffset := 0;
      repeat
        VCount := Min(PM_BLOB_CHUNK_DATA, Length(VData) - VOffset);
        VBatch.BPayloads := VBatch.BPayloads + [PmEncodeBlobChunk(VBatch.Number, VBlob.Id,
          VOffset + VCount >= Length(VData), VData, VOffset, VCount)];
        Inc(VOffset, VCount);
      until VOffset >= Length(VData);
    end;
    VBatches := VBatches + [VBatch];
    VWriter.Start(VBatch.Number + 1);
  end;

begin
  VBatches := nil;
  VWriter := TPipeModBatchWriter.Create(pColumns);
  try
    VWriter.Start(pFirstBatch);
    for var VRow in pRows do
    begin
      if not VWriter.AddRow(VRow) then
      begin
        Flush;
        VWriter.AddRow(VRow);
      end;
      if (Integer(VWriter.RowCount) >= pBatchRows) or VWriter.LastRowHadBlobRef then
        Flush;
    end;
    if VWriter.RowCount > 0 then
      Flush;
  finally
    VWriter.Free;
  end;
  Result := VBatches;
end;

function PmConfChainOf(const pTable: string; const pBatches: TArray<TPmConfBatch>; pFrom, pTo: Integer;
  const pStart: string): string;
var
  VChain: TPipeModChain;
begin
  VChain := if pStart <> '' then TPipeModChain.FromHex(pStart) else TPipeModChain.Create(pTable);
  try
    for var i := pFrom to pTo do
    begin
      VChain.AddRows(pBatches[i].RPayload);
      for var VChunk in pBatches[i].BPayloads do
        VChain.AddBlob(VChunk);
      VChain.EndBatch;
    end;
    Result := VChain.Hex;
  finally
    VChain.Free;
  end;
end;

function PmConfRowsOf(const pBatches: TArray<TPmConfBatch>; pFrom, pTo: Integer): Int64;
begin
  Result := 0;
  for var i := pFrom to pTo do
    Inc(Result, pBatches[i].Rows);
end;

{ ---- TPmConfClient ---- }

constructor TPmConfClient.Create(const pSession: TPmConfSession; pTimeoutMs: Cardinal);
begin
  inherited Create;
  FSession := pSession;
  FTimeoutMs := pTimeoutMs;
  FMessages := TObjectList<TJSONObject>.Create;
  FBadFrames := TStringList.Create;
end;

destructor TPmConfClient.Destroy;
begin
  if FSession <> nil then
  begin
    FSession.Kill;
    FSession.WaitExit(CONF_EXIT_MS);
  end;
  FSession.Free;
  FBadFrames.Free;
  FMessages.Free;
  inherited;
end;

function TPmConfClient.NewId: Int64;
begin
  Inc(FNextId);
  Result := FNextId;
end;

function ContainsBytes(const pData, pNeedle: TBytes): Boolean;
begin
  if (pNeedle = nil) or (Length(pData) < Length(pNeedle)) then
    Exit(False);
  for var i := 0 to Length(pData) - Length(pNeedle) do
    if (pData[i] = pNeedle[0]) and CompareMem(@pData[i], @pNeedle[0], Length(pNeedle)) then
      Exit(True);
  Result := False;
end;

procedure TPmConfClient.Take(const pEvent: TPmConfEvent);
begin
  if not FHaveFirst then
  begin
    FFirstEvent := pEvent;
    FHaveFirst := True;
  end;
  case pEvent.Kind of
    ceEnd:
      FEnded := True;
    ceBadFrame:
      begin
        FBadFrames.Add(pEvent.Error);
        FEnded := True;
      end;
    ceFrame:
      begin
        Inc(FOutBytes, Length(pEvent.Frame.Payload));
        { a byte search: R / B payloads are binary, not UTF-8 text }
        if (FWatch <> '') and ContainsBytes(pEvent.Frame.Payload, TEncoding.UTF8.GetBytes(FWatch)) then
          Inc(FWatchHits);
        if pEvent.Frame.Kind = PM_FRAME_CONTROL then
          try
            FMessages.Add(PmParseMessage(pEvent.Frame.Payload));
          except
            on E: Exception do
              FBadFrames.Add('control frame is not a message: ' + E.Message);
          end;
      end;
  end;
end;

function TPmConfClient.Pump(pTimeoutMs: Cardinal; out pEvent: TPmConfEvent): Boolean;
begin
  if FEnded then
  begin
    pEvent := Default(TPmConfEvent);
    pEvent.Kind := ceEnd;
    Exit(True);
  end;
  Result := FSession.Next(pTimeoutMs, pEvent);
  if Result then
    Take(pEvent);
end;

function TPmConfClient.WaitFor(const pNames: TArray<string>; pId: Int64; pTimeoutMs: Cardinal): TJSONObject;
var
  VEvent: TPmConfEvent;
  VDeadline: UInt64;
  VMsg: TJSONObject;
  VName: string;
  VLeft: Int64;
begin
  FFailure := '';
  if pTimeoutMs = 0 then
    pTimeoutMs := FTimeoutMs;
  VDeadline := TThread.GetTickCount64 + pTimeoutMs;
  while True do
  begin
    { first the messages already received but not yet consumed }
    while FConsumed < FMessages.Count do
    begin
      VMsg := FMessages[FConsumed];
      Inc(FConsumed);
      VName := PmMessageName(VMsg);
      if (pId <> CONF_ANY_ID) and (PmMessageId(VMsg) <> pId) then
        Continue;
      if (VName = PM_T_ERROR) or (pNames = nil) then
        Exit(VMsg);
      for var VWanted in pNames do
        if VName = VWanted then
          Exit(VMsg);
    end;
    if FEnded then
    begin
      FFailure := 'the module ended (no reply)';
      if FBadFrames.Count > 0 then
        FFailure := FFailure + '; output was not frames: ' + FBadFrames[0];
      Exit(nil);
    end;
    VLeft := Int64(VDeadline) - Int64(TThread.GetTickCount64);
    if VLeft <= 0 then
    begin
      FFailure := Format('no reply within %d ms', [pTimeoutMs]);
      Exit(nil);
    end;
    if not Pump(Cardinal(VLeft), VEvent) then { 0 < VLeft <= pTimeoutMs }
      Continue;
    if (VEvent.Kind = ceFrame) and (VEvent.Frame.Kind <> PM_FRAME_CONTROL) then
      Inc(FStrayFrames);
  end;
end;

function TPmConfClient.Request(const pMsg: TJSONObject; pTimeoutMs: Cardinal): TJSONObject;
var
  VId: Int64;
  VSent: Boolean;
begin
  VId := NewId;
  try
    pMsg.RemovePair('id').Free;
    pMsg.AddPair('id', TJSONNumber.Create(VId));
    VSent := FSession.SendMsg(pMsg);
  finally
    pMsg.Free;  // dl:ok free-of-parameter@bb89 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: ownership transfer by contract (documented on Request): every caller passes a freshly built message
  end;
  if not VSent and FEnded then
  begin
    FFailure := 'the module no longer reads its input';
    Exit(nil);
  end;
  { a reply may still be on its way even when the send failed (a module that refused and exited) }
  Result := WaitFor([], VId, pTimeoutMs);
  if (Result = nil) and not VSent then
    FFailure := 'the module no longer reads its input; ' + FFailure;
end;

function TPmConfClient.RequestText(const pJson: string; pTimeoutMs: Cardinal): TJSONObject;
var
  VValue: TJSONValue;
begin
  VValue := TJSONObject.ParseJSONValue(pJson);
  if (VValue is not TJSONObject) then
  begin
    VValue.Free;
    raise EArgumentException.Create('conformance suite bug: not a JSON object: ' + pJson);
  end;
  Result := Request(TJSONObject(VValue), pTimeoutMs);
end;

function TPmConfClient.CountOf(const pName: string): Integer;
begin
  Result := 0;
  for var VMsg in FMessages do
    if PmMessageName(VMsg) = pName then
      Inc(Result);
end;

function TPmConfClient.Read(const pRead: TPipeModRead; pMode: TPmConfReadMode; const pOnFrame: TPmConfFrameProc;  // dl:ok cyclomatic-complexity@0d62, cognitive-complexity@3392 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: the read state machine of SPEC 3.4 (read-begin, R, B, read-end, error; decode or count) in one place, so the frame-order checks stay together; REVIEWED 2026-12-05 v167 PIPEMOD-CONF: same routine as the cyclomatic review: the SPEC 3.4 read state machine
  pTimeoutMs: Cardinal): TPmConfRead;
var
  VId: Int64;
  VMsg: TJSONObject;
  VEvent: TPmConfEvent;
  VDecoder: TPipeModBatchReader;
  VChain: TPipeModChain;
  VInBatch, VPendingRows: Boolean;
  VFrames: Integer;
  VName: string;
  VCount: Cardinal;
  VBatchNo: Cardinal;

  procedure CloseBatch;
  begin
    if VInBatch then
    begin
      VChain.EndBatch;
      Result.BatchChains := Result.BatchChains + [VChain.Hex];
      if Assigned(pOnFrame) then
        pOnFrame(VFrames - 1);
    end;
    VInBatch := False;
  end;

begin
  Result := Default(TPmConfRead);
  FFailure := '';
  if pTimeoutMs = 0 then
    pTimeoutMs := FTimeoutMs;
  VId := NewId;
  Result.RequestId := VId;
  VMsg := PmReadToJson(pRead, VId);
  try
    if not FSession.SendMsg(VMsg) then
      Result.Failure := 'the module no longer reads its input';
  finally
    VMsg.Free;
  end;
  VDecoder := nil;
  VChain := if pRead.Chain <> '' then TPipeModChain.FromHex(pRead.Chain) else TPipeModChain.Create(pRead.Table);
  try
    VInBatch := False;
    VPendingRows := False;
    VFrames := 0;
    while True do
    begin
      { consume control messages first }
      while FConsumed < FMessages.Count do
      begin
        VMsg := FMessages[FConsumed];
        Inc(FConsumed);
        if PmMessageId(VMsg) <> VId then
          Continue;
        VName := PmMessageName(VMsg);
        if VName = PM_T_READ_BEGIN then
        begin
          Result.Begun := True;
          try
            Result.Columns := PmColumnsFromJson(VMsg, 'columns');
            if pMode = rmDecode then { rmCount: a stream too big to decode; frames are chained and counted only }
              VDecoder := TPipeModBatchReader.Create(Result.Columns);
          except
            on E: Exception do
              Result.Failure := 'read-begin columns: ' + E.Message;
          end;
        end
        else if (VName = PM_T_READ_END) or (VName = PM_T_ERROR) then
        begin
          CloseBatch;
          Result.HostChain := VChain.Hex;
          if VName = PM_T_ERROR then
            Result.ErrorCode := PmStr(VMsg, 'code')
          else
          begin
            Result.Done := True;
            Result.EndRows := PmInt(VMsg, 'rows', -1);
            Result.EndBatches := PmInt(VMsg, 'batches', -1);
            Result.EndChain := PmStr(VMsg, 'chain');
            Result.EndId := PmMessageId(VMsg);
          end;
          if VPendingRows and (Result.Failure = '') then
            Result.Failure := 'the read ended inside a batch whose blob chunks were incomplete';
          Exit;
        end;
      end;
      if Result.Failure <> '' then
        Exit;
      if not Pump(pTimeoutMs, VEvent) then
      begin
        Result.Failure := Format('no frame within %d ms', [pTimeoutMs]);
        Exit;
      end;
      if VEvent.Kind <> ceFrame then
      begin
        if FMessages.Count > FConsumed then
          Continue; { a reply that arrived just before the end }
        Result.Failure := if FBadFrames.Count > 0 then 'output was not frames: ' + FBadFrames[0] else
          'the module ended before read-end';
        Result.HostChain := VChain.Hex;
        Exit;
      end;
      Result.MaxPayload := Max(Result.MaxPayload, Length(VEvent.Frame.Payload));
      case VEvent.Frame.Kind of
        PM_FRAME_ROWS:
          begin
            CloseBatch;
            if VPendingRows then
              Result.Failure := 'an R frame arrived before the blob chunks of the previous batch';
            if not Result.Begun then
              Inc(Result.RowsBeforeBegin);
            if Length(VEvent.Frame.Payload) < PM_ROWS_HEADER then
            begin
              Result.Failure := 'an R payload shorter than its header';
              Exit;
            end;
            Move(VEvent.Frame.Payload[0], VBatchNo, SizeOf(VBatchNo));
            Move(VEvent.Frame.Payload[4], VCount, SizeOf(VCount));
            Result.BatchNumbers := Result.BatchNumbers + [VBatchNo];
            Result.BatchRows := Result.BatchRows + [VCount];
            Result.PayloadSizes := Result.PayloadSizes + [Length(VEvent.Frame.Payload)];
            Inc(Result.RowCount, VCount);
            VChain.AddRows(VEvent.Frame.Payload);
            VInBatch := True;
            Inc(VFrames);
            if VDecoder <> nil then
              try
                VDecoder.Decode(VEvent.Frame.Payload);
                VPendingRows := VDecoder.NeedsBlobs;
                if not VPendingRows and (pMode = rmDecode) then
                  Result.Rows := Result.Rows + VDecoder.Rows;
              except
                on E: Exception do
                  Result.Failure := 'R frame does not decode: ' + E.Message;
              end;
          end;
        PM_FRAME_BLOB:
          begin
            Inc(Result.ChunkCount);
            Result.MaxChunk := Max(Result.MaxChunk, Length(VEvent.Frame.Payload));
            if not VInBatch then
              Result.Failure := 'a B frame outside a batch';
            VChain.AddBlob(VEvent.Frame.Payload);
            if (VDecoder <> nil) and VPendingRows then
              try
                VDecoder.AddChunk(VEvent.Frame.Payload);
                VPendingRows := VDecoder.NeedsBlobs;
                if not VPendingRows and (pMode = rmDecode) then
                  Result.Rows := Result.Rows + VDecoder.Rows;
              except
                on E: Exception do
                  Result.Failure := 'B frame refused by the host decoder: ' + E.Message;
              end
            else if pMode = rmDecode then
              Result.Failure := 'a B frame that no row referenced';
          end;
      end;
    end;
  finally
    VChain.Free;
    VDecoder.Free;
  end;
end;

function TPmConfClient.SendBatch(const pBatch: TPmConfBatch; pChunks: Integer): Boolean;
begin
  Result := FSession.Send(PM_FRAME_ROWS, pBatch.RPayload);
  for var i := 0 to High(pBatch.BPayloads) do
    if Result and ((pChunks < 0) or (i < pChunks)) then
      Result := FSession.Send(PM_FRAME_BLOB, pBatch.BPayloads[i]);
end;

function TPmConfClient.Close: Integer;
var
  VReply: TJSONObject;
begin
  VReply := RequestText('{"t":"close"}', CONF_EXIT_MS);
  Result := Finish;
  if (VReply = nil) or (PmMessageName(VReply) <> PM_T_CLOSED) then
    Result := CONF_NO_CLOSED;
end;

function TPmConfClient.Finish(pTimeoutMs: Cardinal): Integer;
begin
  FSession.CloseInput;
  Result := FSession.WaitExit(pTimeoutMs);
  { drain what is left so the pump can end }
  var VEvent: TPmConfEvent;
  var VMore := not FEnded;
  while VMore do
    VMore := Pump(POP_SLICE_MS, VEvent) and not FEnded;
end;

end.
