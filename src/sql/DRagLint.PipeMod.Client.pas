unit DRagLint.PipeMod.Client;

{ drag-lint 1.67 lane PIPEMOD-HOST (SPEC-PIPEMOD sections 2, 3.1, 3.6, 3.7, S6 / S7 / S9): the host side of ONE data
  module.

  TPmModuleProcess starts dl-data-<kind>.exe with stdin / stdout / stderr on anonymous pipes, inside a job object with
  JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE (no module outlives the host, S9), without a console of its own (Ctrl+C reaches the
  host only, which then cancels the job), and with NO argument (no credential on a command line, S6). A reader thread
  turns stdout into frames in a BOUNDED queue, so the pipe's back-pressure holds and the host never buffers more than a
  few frames; a second thread copies stderr, scrubbed of the connection's secrets, into the job log with the kind as
  prefix and keeps the last PM_STDERR_TAIL lines for E_MODULE_DIED.

  TPipeModClient speaks protocol dl-data 1 over it: hello (protocol range, kind), open, list-tables, describe, count,
  truncate, any request / reply pair, raw frames for a stream, cancel, close (join, then kill). A module error frame
  becomes an EPipeModError carrying the module's code; a module that dies is E_MODULE_DIED (exit code + last stderr
  lines); a timeout is E_MODULE_TIMEOUT and a kill; bytes that are not a frame are E_PROTOCOL and a kill.
  Not thread-safe: one job thread drives one client. }

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.SyncObjs,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.Driver;

const
  /// <summary>Default timeout of the hello exchange (3.6).</summary>
  PM_TIMEOUT_HELLO_MS = 5_000;
  /// <summary>Default timeout of open (3.6).</summary>
  PM_TIMEOUT_OPEN_MS = 60_000;
  /// <summary>Default timeout of the first frame of a read and of any other request (3.6).</summary>
  PM_TIMEOUT_FIRST_FRAME_MS = 300_000;
  /// <summary>Default timeout between two frames of a stream (3.6).</summary>
  PM_TIMEOUT_FRAME_MS = 300_000;
  /// <summary>Default timeout of a sink's ack (3.6).</summary>
  PM_TIMEOUT_ACK_MS = 300_000;
  /// <summary>Default timeout of write-done / read-end: a module may re-read a whole table to compute its count and
  /// chain (the CSV module does), so this one has room for large tables.</summary>
  PM_TIMEOUT_DONE_MS = 3_600_000;
  /// <summary>Default timeout of close and of cancel (3.6, 3.7).</summary>
  PM_TIMEOUT_CLOSE_MS = 10_000;
  /// <summary>Lines of a module's stderr kept for the E_MODULE_DIED message (3.6).</summary>
  PM_STDERR_TAIL = 20;

type
  /// <summary>The host-side timeouts of one job (3.6), in milliseconds.</summary>
  TPmTimeouts = record
    /// <summary>hello.</summary>
    Hello: Cardinal;
    /// <summary>open.</summary>
    Open: Cardinal;
    /// <summary>First frame of a read; every other request / reply.</summary>
    FirstFrame: Cardinal;
    /// <summary>Between two frames of a stream.</summary>
    Frame: Cardinal;
    /// <summary>A sink's ack after a batch.</summary>
    Ack: Cardinal;
    /// <summary>write-done and read-end.</summary>
    Done: Cardinal;
    /// <summary>close and cancel.</summary>
    Close: Cardinal;
    /// <summary>The defaults of section 3.6.</summary>
    /// <returns>The record.</returns>
    class function Defaults: TPmTimeouts; static;
    /// <summary>Applies 'name=ms,...' (names hello, open, first_frame, frame, ack, done, close) over the current
    /// values.</summary>
    /// <param name="pText">The list; '' changes nothing.</param>
    /// <returns>'' when every item was understood, else the first bad item.</returns>
    function Apply(const pText: string): string;
    /// <summary>The values in the form Apply reads.</summary>
    /// <returns>'hello=..,open=..,first_frame=..,frame=..,ack=..,done=..,close=..'.</returns>
    function ToText: string;
  end;

  /// <summary>Receives one log line (module stderr, progress); may be called from a reader thread.</summary>
  TPmLogProc = reference to procedure(const pLine: string);

  /// <summary>What one receive produced.</summary>
  TPmReceive = (
    /// <summary>A frame.</summary>
    prFrame,
    /// <summary>Nothing within the timeout.</summary>
    prTimeout,
    /// <summary>The module closed its stdout (it exited or died).</summary>
    prClosed,
    /// <summary>Bytes that are not a frame; Error says why.</summary>
    prBadFrame);

  /// <summary>One item of the inbound queue.</summary>
  TPmInbound = record
    /// <summary>What it is.</summary>
    Result: TPmReceive;
    /// <summary>The frame (prFrame).</summary>
    Frame: TPipeModFrame;
    /// <summary>Why the bytes were not a frame (prBadFrame).</summary>
    Error: string;
  end;

  /// <summary>A bounded FIFO between a reader thread and the job thread.</summary>
  /// <remarks>
  /// Thread-safe. Push blocks while the queue is full (that is the back-pressure), Abort releases it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.Client.pas) ?, DRagLint.PipeMod.Client.TPmModuleProcess.Start (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.Client.TPmStdoutThread.Create (DRagLint.PipeMod.Client.pas) ?</para>
  /// <para>Used in units: DRagLint.PipeMod.Client</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPmFrameQueue = class
  private
    FItems: TQueue<TPmInbound>;
    FDepth: Integer;
    FAborted: Boolean;
  public
    /// <summary>Creates the queue.</summary>
    /// <param name="pDepth">Most items held; at least 1.</param>
    constructor Create(pDepth: Integer);
    /// <summary>Frees the items still queued.</summary>
    destructor Destroy; override;
    /// <summary>Appends an item, waiting while the queue is full.</summary>
    /// <param name="pItem">The item; dropped after Abort.</param>
    procedure Push(const pItem: TPmInbound);
    /// <summary>Takes the oldest item.</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <param name="pItem">The item.</param>
    /// <returns>False when nothing came within the timeout, or the queue was aborted and is empty.</returns>
    function Pop(pTimeoutMs: Cardinal; out pItem: TPmInbound): Boolean;
    /// <summary>Releases every waiting Push and Pop; later Pushes are dropped.</summary>
    procedure Abort;
  end;

  /// <summary>One running module process: pipes, job object, reader threads.</summary>
  /// <remarks>
  /// Owned by one TPipeModClient. Destroy kills a process that has not exited and joins both threads.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.Client.pas) ?, DRagLint.PipeMod.Client.TPipeModClient.Create (DRagLint.PipeMod.Client.pas), DRagLint.PipeMod.Client.TPmStderrThread.Create (DRagLint.PipeMod.Client.pas) ?</para>
  /// <para>Used in units: DRagLint.PipeMod.Client</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPmModuleProcess = class  // dl:ok high-response@a484 -- REVIEWED 2026-12-05 v167 PIPEMOD-HOST: the Win32 process / pipe / job-object plumbing of one module is a long list of distinct API calls by nature
  private
    FExe: string;
    FKind: string;
    FLog: TPmLogProc;
    FProcess: THandle;
    FJob: THandle;
    FStdin: THandle;
    FStdout: THandle;
    FStderr: THandle;
    FPid: Cardinal;
    FInStream: THandleStream;
    FWriter: TPipeModFrameWriter;
    FOutStream: THandleStream;
    FReader: TPipeModFrameReader;
    FQueue: TPmFrameQueue;
    FOutThread: TThread;
    FErrThread: TThread;
    FTailLock: TCriticalSection;
    FTail: TStringList;
    FSecrets: TArray<string>;
    procedure JoinThread(const pThread: TThread);
  public
    /// <summary>Prepares the process; nothing starts before Start.</summary>
    /// <param name="pExe">Absolute path of dl-data-kind.exe.</param>
    /// <param name="pKind">The module kind (log prefix, messages).</param>
    /// <param name="pLog">Receives each scrubbed stderr line, '[kind] ' prefixed; nil = keep the tail only.</param>
    constructor Create(const pExe, pKind: string; const pLog: TPmLogProc);
    /// <summary>Kills the process unless it has exited, joins the threads, closes every handle.</summary>
    destructor Destroy; override;
    /// <summary>Starts the module (no argument, suspended, assigned to the job object, resumed) and its threads.</summary>
    /// <exception cref="EPipeModError">E_MODULE_DIED when the exe is missing or cannot start.</exception>
    procedure Start;
    /// <summary>Writes one frame to the module's stdin.</summary>
    /// <param name="pKind">PM_FRAME_...</param>
    /// <param name="pPayload">The payload.</param>
    /// <exception cref="EPipeModError">E_MODULE_DIED when the pipe broke; E_PROTOCOL over max_frame.</exception>
    procedure Send(pKind: Byte; const pPayload: TBytes);
    /// <summary>Takes the next inbound item.</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <returns>The item; Result = prTimeout when nothing came.</returns>
    function Receive(pTimeoutMs: Cardinal): TPmInbound;
    /// <summary>Waits for the process to end.</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <returns>True when it has ended.</returns>
    function WaitExit(pTimeoutMs: Cardinal): Boolean;
    /// <summary>Kills the process (and anything in its job object) and waits briefly for it to end.</summary>
    procedure Kill;
    /// <summary>The exit code.</summary>
    /// <returns>-1 while the process runs or before Start.</returns>
    function ExitCode: Integer;
    /// <summary>The last stderr lines, scrubbed.</summary>
    /// <returns>At most PM_STDERR_TAIL lines, oldest first.</returns>
    function StderrTail: TArray<string>;
    /// <summary>Sets the secrets scrubbed out of every stderr line from now on.</summary>
    /// <param name="pSecrets">The password values of the connection.</param>
    procedure SetSecrets(const pSecrets: TArray<string>);
    /// <summary>Sets the negotiated max_frame for both directions.</summary>
    /// <param name="pMax">Bytes.</param>
    procedure SetMaxFrame(pMax: Cardinal);
    /// <summary>Adds one stderr line: scrubbed, kept in the tail, sent to the log. Called by the stderr thread.</summary>
    /// <param name="pLine">The raw line.</param>
    procedure AddStderrLine(const pLine: string);
    /// <summary>The process id (0 before Start).</summary>
    property Pid: Cardinal read FPid;
    /// <summary>The exe path.</summary>
    property Exe: string read FExe;
    /// <summary>The module kind.</summary>
    property Kind: string read FKind;
  end;

  /// <summary>The protocol session with one module (dl-data 1, host side).</summary>
  /// <remarks>
  /// Not thread-safe. Destroy closes nothing politely: call Close first; an unclosed module is killed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.Job.pas) ?, DRagLint.CLI.Data.DoList (DRagLint.CLI.Data.pas), DRagLint.PipeMod.Job.TPmExportJob.StartSink (DRagLint.PipeMod.Job.pas), DRagLint.PipeMod.Job.TPmExportJob.StartSource (DRagLint.PipeMod.Job.pas), DRagLint.PipeMod.Registry.PmProbeModule (DRagLint.PipeMod.Registry.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.CLI.Data, DRagLint.PipeMod.Job, DRagLint.PipeMod.Registry</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPipeModClient = class  // dl:ok god-class@6aa7, high-response@6aa7 -- REVIEWED 2026-12-05 v167 PIPEMOD-HOST: TPipeModClient is the host half of the dl-data 1 protocol (one method per message + hello facts); splitting it would split one state machine; REVIEWED 2026-12-05 v167 PIPEMOD-HOST: the protocol session calls the shared Protocol / Driver JSON helpers per message; same reason as god-class
  private
    FProcess: TPmModuleProcess;
    FKind: string;
    FTimeouts: TPmTimeouts;
    FLog: TPmLogProc;
    FNextId: Int64;
    FCaps: TArray<string>;
    FModuleVersion: string;
    FDriverName: string;
    FDriverVersion: string;
    FDialect: string;
    FProtocol: Integer;
    FProtocolMin: Integer;
    FProtocolRev: Integer;
    FBitness: Integer;
    FServer: string;
    FStarted: Boolean;
    FClosed: Boolean;
    FSecrets: TArray<string>;
    FWarnings: TStringList;
    function NewId: Int64;
    function Scrub(const pText: string): string;
    function ErrorOf(const pMsg: TJSONObject): EPipeModError;
    function Died(const pWhat: string): EPipeModError;
    function Handled(const pMsg: TJSONObject): Boolean;
  public
    /// <summary>Prepares a client; nothing starts before Start.</summary>
    /// <param name="pExe">Absolute path of the module exe.</param>
    /// <param name="pKind">The kind the module must report in hello.</param>
    /// <param name="pTimeouts">Host-side timeouts.</param>
    /// <param name="pLog">Job log (stderr lines, progress); nil = none.</param>
    constructor Create(const pExe, pKind: string; const pTimeouts: TPmTimeouts; const pLog: TPmLogProc);
    /// <summary>Kills a module that was not closed and frees everything.</summary>
    destructor Destroy; override;
    /// <summary>Starts the module and exchanges hello.</summary>
    /// <exception cref="EPipeModError">E_MODULE_DIED, E_MODULE_TIMEOUT, E_PROTOCOL (wrong kind, bad reply),
    /// E_PROTOCOL_VERSION (no common protocol major: both versions and the module path are named).</exception>
    procedure Start;
    /// <summary>Opens the connection (message open).</summary>
    /// <param name="pConn">The kind-specific connection object; not owned. Its password values are scrubbed from
    /// everything the host prints from now on.</param>
    /// <param name="pWrite">True = mode write-new.</param>
    /// <param name="pJob">The job (id, tmp_dir).</param>
    /// <exception cref="EPipeModError">The module's refusal (E_OPEN, E_READ_ONLY, E_TARGET_NOT_JOB_OWNED, ...).</exception>
    procedure Connect(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob);
    /// <summary>Sends a request and waits for its reply, consuming progress and warning messages meanwhile.</summary>
    /// <param name="pMsg">The request without an id; OWNED (freed here).</param>
    /// <param name="pReply">The expected reply name.</param>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <returns>The reply; the caller owns it.</returns>
    /// <exception cref="EPipeModError">The module's error, E_PROTOCOL for another reply, E_MODULE_DIED /
    /// E_MODULE_TIMEOUT.</exception>
    function Request(pMsg: TJSONObject; const pReply: string; pTimeoutMs: Cardinal): TJSONObject;
    /// <summary>Sends a request without waiting (a read: its reply is a stream).</summary>
    /// <param name="pMsg">The request without an id; OWNED.</param>
    /// <returns>The id given to it.</returns>
    function Post(pMsg: TJSONObject): Int64;
    /// <summary>Sends one raw frame (R / B frames of a write).</summary>
    /// <param name="pKind">PM_FRAME_ROWS or PM_FRAME_BLOB.</param>
    /// <param name="pPayload">The payload.</param>
    procedure SendFrame(pKind: Byte; const pPayload: TBytes);
    /// <summary>The next frame that is not progress / warning.</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <param name="pWhat">What is awaited (for the timeout message).</param>
    /// <returns>An R, B or J frame; a J frame named error is raised instead.</returns>
    /// <exception cref="EPipeModError">The module's error, E_MODULE_DIED, E_MODULE_TIMEOUT, E_PROTOCOL.</exception>
    function NextFrame(pTimeoutMs: Cardinal; const pWhat: string): TPipeModFrame;
    /// <summary>list-tables.</summary>
    /// <returns>The tables.</returns>
    function ListTables: TArray<TPipeModTable>;
    /// <summary>describe.</summary>
    /// <param name="pTable">The table.</param>
    /// <returns>Columns, key, rows.</returns>
    function Describe(const pTable: string): TPipeModTableInfo;
    /// <summary>describe with "meta": true (revision 2, cap field-meta); waits up to the done timeout because the meta
    /// scan may read the whole table.</summary>
    /// <param name="pTable">The table.</param>
    /// <returns>Columns, key, rows plus table and column meta.</returns>
    /// <exception cref="EPipeModError">E_CAP_MISSING (host side, nothing sent) when the module did not list
    /// field-meta; else the module's error.</exception>
    function DescribeMeta(const pTable: string): TPipeModTableMeta;
    /// <summary>finish (revision 2, cap finish): completes a write-new target after the last write-end; waits up to the
    /// done timeout.</summary>
    /// <returns>File, bytes and SHA-256 the module reports.</returns>
    /// <exception cref="EPipeModError">E_CAP_MISSING (host side, nothing sent) when the module did not list finish;
    /// else the module's error (E_LIMIT, E_INTERNAL).</exception>
    function Finish: TPipeModFinishInfo;
    /// <summary>True when hello listed the capability.</summary>
    /// <param name="pCap">PM_CAP_...</param>
    /// <returns>True when present.</returns>
    function HasCap(const pCap: string): Boolean;
    /// <summary>count.</summary>
    /// <param name="pTable">The table.</param>
    /// <returns>Rows.</returns>
    function Count(const pTable: string): Int64;
    /// <summary>truncate (write-new connections only).</summary>
    /// <param name="pTable">The table.</param>
    procedure Truncate(const pTable: string);
    /// <summary>Sends cancel and waits for cancelled, dropping the frames of the interrupted stream (3.7).</summary>
    /// <returns>at_batch of the reply; -2 when no cancelled came (the module is then killed).</returns>
    function Cancel: Int64;
    /// <summary>close, closed, process exit; a module that does not obey within the close timeout is killed.</summary>
    procedure Close;
    /// <summary>Kills the module at once.</summary>
    procedure Kill;
    /// <summary>The MODULE journal detail of this module.</summary>
    /// <returns>'kind=.. path=.. version=.. protocol=.. bitness=.. pid=..'.</returns>
    function Detail: string;
    /// <summary>The negotiated caps (after Start).</summary>
    property Caps: TArray<string> read FCaps;
    /// <summary>module_version of hello.</summary>
    property ModuleVersion: string read FModuleVersion;
    /// <summary>The highest protocol major of the module.</summary>
    property Protocol: Integer read FProtocol;
    /// <summary>protocol_min of hello.</summary>
    property ProtocolMin: Integer read FProtocolMin;
    /// <summary>protocol_rev of hello (1 when absent: every 2.3 module).</summary>
    property ProtocolRev: Integer read FProtocolRev;
    /// <summary>32 or 64.</summary>
    property Bitness: Integer read FBitness;
    /// <summary>driver.name of hello.</summary>
    property DriverName: string read FDriverName;
    /// <summary>driver.version of hello.</summary>
    property DriverVersion: string read FDriverVersion;
    /// <summary>dialect of hello ('' without expr-sql).</summary>
    property Dialect: string read FDialect;
    /// <summary>server of opened (scrubbed).</summary>
    property Server: string read FServer;
    /// <summary>The kind.</summary>
    property Kind: string read FKind;
    /// <summary>The process (nil before Start).</summary>
    property Process: TPmModuleProcess read FProcess;
    /// <summary>Warnings the module sent ('code table.column: msg').</summary>
    property Warnings: TStringList read FWarnings;
  end;

/// <summary>The message of an error as the host prints it (3.6).</summary>
/// <param name="pKind">The module kind.</param>
/// <param name="pError">The error.</param>
/// <returns>'data: REFUSED code kind table: msg' (table omitted when empty).</returns>
function PmRefusedLine(const pKind: string; const pError: EPipeModError): string;

implementation

uses
  System.Math,
  System.StrUtils,
  DRagLint.Core.Model,
  DRagLint.PipeMod.ModuleMain;

const
  PIPE_BUFFER = 65536;
  QUEUE_DEPTH = 4;
  STDERR_CHUNK = 4096;
  EXIT_WAIT_MS = 5000;
  DIED_WAIT_MS = 2000;
  JOIN_WAIT_MS = 5000;
  KILL_EXIT_CODE = 1;
  NO_EXIT_CODE = -1;
  NO_CANCEL_REPLY = -2;
  LF = 10;
  CR = #13;

type
  TPmStdoutThread = class(TThread)
  private
    FReader: TPipeModFrameReader;
    FQueue: TPmFrameQueue;
  protected
    procedure Execute; override;
  public
    constructor Create(const pReader: TPipeModFrameReader; const pQueue: TPmFrameQueue);
  end;

  TPmStderrThread = class(TThread)
  private
    FHandle: THandle;
    FOwner: TPmModuleProcess;
  protected
    procedure Execute; override;
  public
    constructor Create(pHandle: THandle; const pOwner: TPmModuleProcess);
  end;

function CancelSynchronousIo(hThread: THandle): BOOL; stdcall; external kernel32 name 'CancelSynchronousIo';

{ Raises E_MODULE_DIED naming the OS error when a process / pipe / job call failed. }
procedure OsCheck(pOk: Boolean);
begin
  if not pOk then
    raise EPipeModError.CreateCode(E_MODULE_DIED, 'cannot start a module: ' + PmAscii(SysErrorMessage(GetLastError)));
end;

function PmRefusedLine(const pKind: string; const pError: EPipeModError): string;
begin
  Result := 'data: REFUSED ' + pError.Code + ' ' + pKind + (if pError.Table <> '' then ' ' + pError.Table else '') + ': ' +
    pError.Message;
end;

{ ---- TPmTimeouts ---- }

class function TPmTimeouts.Defaults: TPmTimeouts;
begin
  Result.Hello := PM_TIMEOUT_HELLO_MS;
  Result.Open := PM_TIMEOUT_OPEN_MS;
  Result.FirstFrame := PM_TIMEOUT_FIRST_FRAME_MS;
  Result.Frame := PM_TIMEOUT_FRAME_MS;
  Result.Ack := PM_TIMEOUT_ACK_MS;
  Result.Done := PM_TIMEOUT_DONE_MS;
  Result.Close := PM_TIMEOUT_CLOSE_MS;
end;

function TPmTimeouts.Apply(const pText: string): string;
var
  VName, VValue: string;
  VMs: Integer;
  VAt: Integer;
begin
  Result := '';
  for var VItem in pText.Split([',']) do
  begin
    if Trim(VItem) = '' then
      Continue;
    VAt := Pos('=', VItem);
    VName := LowerCase(Trim(Copy(VItem, 1, VAt - 1)));
    VValue := Trim(Copy(VItem, VAt + 1, MaxInt));
    if (VAt = 0) or not TryStrToInt(VValue, VMs) or (VMs <= 0) then
      Exit(Trim(VItem));
    if VName = 'hello' then
      Hello := Cardinal(VMs)
    else if VName = 'open' then
      Open := Cardinal(VMs)
    else if VName = 'first_frame' then
      FirstFrame := Cardinal(VMs)
    else if VName = 'frame' then
      Frame := Cardinal(VMs)
    else if VName = 'ack' then
      Ack := Cardinal(VMs)
    else if VName = 'done' then
      Done := Cardinal(VMs)
    else if VName = 'close' then
      Close := Cardinal(VMs)
    else
      Exit(Trim(VItem));
  end;
end;

function TPmTimeouts.ToText: string;
begin
  Result := Format('hello=%d,open=%d,first_frame=%d,frame=%d,ack=%d,done=%d,close=%d', [Hello, Open, FirstFrame,
    Frame, Ack, Done, Close]);
end;

{ ---- TPmFrameQueue ---- }

constructor TPmFrameQueue.Create(pDepth: Integer);
begin
  inherited Create;
  FItems := TQueue<TPmInbound>.Create;
  FDepth := Max(1, pDepth);
end;

destructor TPmFrameQueue.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TPmFrameQueue.Push(const pItem: TPmInbound);
begin
  TMonitor.Enter(Self);
  try
    while (FItems.Count >= FDepth) and not FAborted do
      TMonitor.Wait(Self, INFINITE);
    if not FAborted then
      FItems.Enqueue(pItem);
    TMonitor.PulseAll(Self);
  finally
    TMonitor.Exit(Self);
  end;
end;

function TPmFrameQueue.Pop(pTimeoutMs: Cardinal; out pItem: TPmInbound): Boolean;
var
  VStart: UInt64;
  VLeft: Int64;
begin
  pItem := Default(TPmInbound);
  VStart := GetTickCount64;
  TMonitor.Enter(Self);
  try
    while FItems.Count = 0 do
    begin
      VLeft := Int64(pTimeoutMs) - Int64(GetTickCount64 - VStart);
      if (VLeft <= 0) or FAborted then
        Exit(False);
      TMonitor.Wait(Self, Cardinal(VLeft));
    end;
    pItem := FItems.Dequeue;
    TMonitor.PulseAll(Self);
    Result := True;
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure TPmFrameQueue.Abort;
begin
  TMonitor.Enter(Self);
  try
    FAborted := True;
    TMonitor.PulseAll(Self);
  finally
    TMonitor.Exit(Self);
  end;
end;

{ ---- reader threads ---- }

constructor TPmStdoutThread.Create(const pReader: TPipeModFrameReader; const pQueue: TPmFrameQueue);
begin
  FReader := pReader;
  FQueue := pQueue;
  inherited Create(False);
end;

procedure TPmStdoutThread.Execute;
var
  VItem: TPmInbound;
begin
  try
    repeat
      VItem := Default(TPmInbound);
      VItem.Result := if FReader.ReadFrame(VItem.Frame) then prFrame else prClosed;
      FQueue.Push(VItem);
    until VItem.Result <> prFrame;
  except
    on E: Exception do
    begin
      VItem := Default(TPmInbound);
      VItem.Result := prBadFrame;
      VItem.Error := E.Message;
      FQueue.Push(VItem);
    end;
  end;
end;

constructor TPmStderrThread.Create(pHandle: THandle; const pOwner: TPmModuleProcess);
begin
  FHandle := pHandle;
  FOwner := pOwner;
  inherited Create(False);
end;

procedure TPmStderrThread.Execute;
var
  VChunk: TBytes;
  VRead: DWORD;
  VPending: TBytes;
  VStart: Integer;

  procedure Emit(pFrom, pTo: Integer);
  var
    VLine: string;
  begin
    VLine := TEncoding.UTF8.GetString(VPending, pFrom, pTo - pFrom);
    if VLine.EndsWith(CR) then
      SetLength(VLine, Length(VLine) - 1);
    FOwner.AddStderrLine(VLine);
  end;

begin
  try
    SetLength(VChunk, STDERR_CHUNK);
    VPending := nil;
    while ReadFile(FHandle, VChunk[0], Length(VChunk), VRead, nil) and (VRead > 0) do
    begin
      VPending := VPending + Copy(VChunk, 0, VRead);
      VStart := 0;
      for var i := 0 to High(VPending) do
        if VPending[i] = LF then
        begin
          Emit(VStart, i);
          VStart := i + 1;
        end;
      VPending := Copy(VPending, VStart, MaxInt);
    end;
    if Length(VPending) > 0 then
      Emit(0, Length(VPending));
  except
    on E: Exception do
      FOwner.AddStderrLine('host: the stderr reader stopped (' + E.ClassName + ': ' + E.Message + ')');
  end;
end;

{ ---- TPmModuleProcess ---- }

constructor TPmModuleProcess.Create(const pExe, pKind: string; const pLog: TPmLogProc);
begin
  inherited Create;
  FExe := pExe;
  FKind := pKind;
  FLog := pLog;
  FTailLock := TCriticalSection.Create;
  FTail := TStringList.Create;
end;

procedure TPmModuleProcess.JoinThread(const pThread: TThread);
begin
  if pThread = nil then
    Exit;
  if WaitForSingleObject(pThread.Handle, JOIN_WAIT_MS) = WAIT_TIMEOUT then
    CancelSynchronousIo(pThread.Handle); { a grandchild may still hold the pipe's write end }
  pThread.WaitFor;
end;

destructor TPmModuleProcess.Destroy;
begin
  if (FProcess <> 0) and not WaitExit(0) then
    Kill;
  if FQueue <> nil then
    FQueue.Abort;
  FreeAndNil(FWriter);
  FreeAndNil(FInStream);
  if FStdin <> 0 then
    CloseHandle(FStdin);
  JoinThread(FOutThread);
  JoinThread(FErrThread);
  FOutThread.Free;
  FErrThread.Free;
  FReader.Free;
  FOutStream.Free;
  FQueue.Free;
  if FStdout <> 0 then
    CloseHandle(FStdout);
  if FStderr <> 0 then
    CloseHandle(FStderr);
  if FProcess <> 0 then
    CloseHandle(FProcess);
  if FJob <> 0 then
    CloseHandle(FJob);
  FTail.Free;
  FTailLock.Free;
  inherited;
end;

procedure TPmModuleProcess.Start;
var
  VSa: TSecurityAttributes;
  VInRead, VOutWrite, VErrWrite: THandle;
  VStartup: TStartupInfo;
  VInfo: TProcessInformation;
  VLimit: TJobObjectExtendedLimitInformation;
  VCommand: string;
begin
  if not FileExists(FExe) then
    raise EPipeModError.CreateCode(E_MODULE_DIED, Format('module %s not found: %s', [FKind, FExe]));
  VSa := Default(TSecurityAttributes);
  VSa.nLength := SizeOf(VSa);
  VSa.bInheritHandle := True;
  VInRead := 0;
  VOutWrite := 0;
  VErrWrite := 0;
  try
    OsCheck(CreatePipe(VInRead, FStdin, @VSa, PIPE_BUFFER));
    OsCheck(SetHandleInformation(FStdin, HANDLE_FLAG_INHERIT, 0));
    OsCheck(CreatePipe(FStdout, VOutWrite, @VSa, PIPE_BUFFER));
    OsCheck(SetHandleInformation(FStdout, HANDLE_FLAG_INHERIT, 0));
    OsCheck(CreatePipe(FStderr, VErrWrite, @VSa, 0));
    OsCheck(SetHandleInformation(FStderr, HANDLE_FLAG_INHERIT, 0));
    FJob := CreateJobObject(nil, nil);
    OsCheck(FJob <> 0);
    VLimit := Default(TJobObjectExtendedLimitInformation);
    VLimit.BasicLimitInformation.LimitFlags := JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    OsCheck(SetInformationJobObject(FJob, JobObjectExtendedLimitInformation, @VLimit, SizeOf(VLimit)));
    VStartup := Default(TStartupInfo);
    VStartup.cb := SizeOf(VStartup);
    VStartup.dwFlags := STARTF_USESTDHANDLES;
    VStartup.hStdInput := VInRead;
    VStartup.hStdOutput := VOutWrite;
    VStartup.hStdError := VErrWrite;
    VCommand := '"' + FExe + '"';
    UniqueString(VCommand);
    if not CreateProcess(PChar(FExe), PChar(VCommand), nil, nil, True, CREATE_NO_WINDOW or CREATE_SUSPENDED, nil, nil,  // dl:ok taint-command-injection@0b1d -- REVIEWED 2026-12-05 v167 PIPEMOD-HOST: the exe path comes from module discovery (a file listing of <engine>\modules or the manifest), the user's --kind is only a validated lookup key; lpApplicationName is explicit and the command line is the quoted exe with NO argument (S6)
      VStartup, VInfo) then
      raise EPipeModError.CreateCode(E_MODULE_DIED, Format('module %s could not start (%s): %s', [FKind,
        SysErrorMessage(GetLastError), FExe]));
    FProcess := VInfo.hProcess;
    FPid := VInfo.dwProcessId;
    try
      if not AssignProcessToJobObject(FJob, FProcess) then
      begin
        TerminateProcess(FProcess, KILL_EXIT_CODE);
        raise EPipeModError.CreateCode(E_MODULE_DIED, Format('module %s: no job object (%s)', [FKind,
          SysErrorMessage(GetLastError)]));
      end;
      ResumeThread(VInfo.hThread);
    finally
      CloseHandle(VInfo.hThread);
    end;
  finally
    if VInRead <> 0 then
      CloseHandle(VInRead);
    if VOutWrite <> 0 then
      CloseHandle(VOutWrite);
    if VErrWrite <> 0 then
      CloseHandle(VErrWrite);
  end;
  FInStream := THandleStream.Create(FStdin);
  FWriter := TPipeModFrameWriter.Create(FInStream);
  FOutStream := THandleStream.Create(FStdout);
  FReader := TPipeModFrameReader.Create(FOutStream);
  FQueue := TPmFrameQueue.Create(QUEUE_DEPTH);
  FOutThread := TPmStdoutThread.Create(FReader, FQueue);
  FErrThread := TPmStderrThread.Create(FStderr, Self);
end;

procedure TPmModuleProcess.Send(pKind: Byte; const pPayload: TBytes);
begin
  if FWriter = nil then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('module %s is not running', [FKind]));
  try
    FWriter.WriteFrame(pKind, pPayload);
  except
    on E: EPipeModError do
      raise;
    on E: Exception do
      raise EPipeModError.CreateCode(E_MODULE_DIED, Format('module %s: the pipe to it broke (%s)', [FKind,
        PmAscii(E.Message)]));
  end;
end;

function TPmModuleProcess.Receive(pTimeoutMs: Cardinal): TPmInbound;
begin
  if (FQueue = nil) or not FQueue.Pop(pTimeoutMs, Result) then
  begin
    Result := Default(TPmInbound);
    Result.Result := prTimeout;
  end;
end;

function TPmModuleProcess.WaitExit(pTimeoutMs: Cardinal): Boolean;
begin
  Result := (FProcess = 0) or (WaitForSingleObject(FProcess, pTimeoutMs) = WAIT_OBJECT_0);
end;

procedure TPmModuleProcess.Kill;
begin
  if FProcess = 0 then
    Exit;
  if FJob <> 0 then
    TerminateJobObject(FJob, KILL_EXIT_CODE)
  else
    TerminateProcess(FProcess, KILL_EXIT_CODE);
  WaitExit(EXIT_WAIT_MS);
end;

function TPmModuleProcess.ExitCode: Integer;
var
  VCode: DWORD;
begin
  if (FProcess = 0) or not WaitExit(0) or not GetExitCodeProcess(FProcess, VCode) then
    Exit(NO_EXIT_CODE);
  Result := Integer(VCode);
end;

procedure TPmModuleProcess.AddStderrLine(const pLine: string);
var
  VLine: string;
  VLog: TPmLogProc;
begin
  FTailLock.Enter;
  try
    VLine := PmScrub(pLine, FSecrets);
    FTail.Add(VLine);
    while FTail.Count > PM_STDERR_TAIL do
      FTail.Delete(0);
    VLog := FLog;
  finally
    FTailLock.Leave;
  end;
  if Assigned(VLog) then
    VLog('[' + FKind + '] ' + VLine);
end;

function TPmModuleProcess.StderrTail: TArray<string>;
begin
  FTailLock.Enter;
  try
    Result := FTail.ToStringArray;
  finally
    FTailLock.Leave;
  end;
end;

procedure TPmModuleProcess.SetSecrets(const pSecrets: TArray<string>);
begin
  FTailLock.Enter;
  try
    FSecrets := Copy(pSecrets);
  finally
    FTailLock.Leave;
  end;
end;

procedure TPmModuleProcess.SetMaxFrame(pMax: Cardinal);
begin
  if FWriter <> nil then
    FWriter.MaxFrame := pMax;
  if FReader <> nil then
    FReader.MaxFrame := pMax;
end;

{ ---- TPipeModClient ---- }

constructor TPipeModClient.Create(const pExe, pKind: string; const pTimeouts: TPmTimeouts; const pLog: TPmLogProc);
begin
  inherited Create;
  FKind := pKind;
  FTimeouts := pTimeouts;
  FLog := pLog;
  FProcess := TPmModuleProcess.Create(pExe, pKind, pLog);
  FWarnings := TStringList.Create;
end;

destructor TPipeModClient.Destroy;
begin
  if FStarted and not FClosed then
    FProcess.Kill;
  FProcess.Free;
  FWarnings.Free;
  inherited;
end;

function TPipeModClient.NewId: Int64;
begin
  Inc(FNextId);
  Result := FNextId;
end;

function TPipeModClient.Scrub(const pText: string): string;
begin
  Result := PmScrub(pText, FSecrets);
end;

function TPipeModClient.ErrorOf(const pMsg: TJSONObject): EPipeModError;
var
  VCode: string;
begin
  VCode := PmStr(pMsg, 'code', E_INTERNAL);
  Result := EPipeModError.CreateCode(PmAscii(VCode), Scrub(PmStr(pMsg, 'msg')));
  Result.At(Scrub(PmStr(pMsg, 'table')), Scrub(PmStr(pMsg, 'column')), PmInt(pMsg, 'batch', -1),
    PmInt(pMsg, 'row', -1));
  Result.WithNative(Scrub(PmStr(pMsg, 'native')));
end;

function TPipeModClient.Died(const pWhat: string): EPipeModError;
var
  VTail: TArray<string>;
  VCode: Integer;
begin
  FProcess.WaitExit(DIED_WAIT_MS);
  if not FProcess.WaitExit(0) then
    FProcess.Kill;
  FClosed := True;
  VCode := FProcess.ExitCode;
  VTail := FProcess.StderrTail;
  Result := EPipeModError.CreateCode(E_MODULE_DIED, Format('module %s %s (exit code %d, pid %d)%s', [FKind, pWhat,
    VCode, FProcess.Pid, (if Length(VTail) > 0 then '; last stderr: ' + string.Join(' | ', VTail) else '')]));
end;

function TPipeModClient.Handled(const pMsg: TJSONObject): Boolean;
var
  VName, VText: string;
begin
  VName := PmMessageName(pMsg);
  if VName = PM_T_PROGRESS then
  begin
    if Assigned(FLog) then
      FLog(Format('[%s] progress %s rows=%d', [FKind, Scrub(PmStr(pMsg, 'table')), PmInt(pMsg, 'rows', 0)]));
    Exit(True);
  end;
  if VName = PM_T_WARNING then
  begin
    VText := Scrub(Format('%s %s%s: %s', [PmStr(pMsg, 'code'), PmStr(pMsg, 'table'),
      (if PmStr(pMsg, 'column') <> '' then '.' + PmStr(pMsg, 'column') else ''), PmStr(pMsg, 'msg')]));
    FWarnings.Add(VText);
    if Assigned(FLog) then
      FLog(Format('[%s] warning %s', [FKind, VText]));
    Exit(True);
  end;
  Result := False;
end;

function TPipeModClient.NextFrame(pTimeoutMs: Cardinal; const pWhat: string): TPipeModFrame;
var
  VItem: TPmInbound;
  VMsg: TJSONObject;
begin
  if FClosed then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('module %s is closed', [FKind]));
  repeat
    VItem := FProcess.Receive(pTimeoutMs);
    case VItem.Result of
      prTimeout:
        begin
          FProcess.Kill;
          FClosed := True;
          raise EPipeModError.CreateCode(E_MODULE_TIMEOUT, Format('module %s: no %s within %d ms (killed)', [FKind,
            pWhat, pTimeoutMs]));
        end;
      prClosed:
        raise Died('ended its output while the host waited for ' + pWhat);
      prBadFrame:
        begin
          if FProcess.WaitExit(DIED_WAIT_MS) then
            raise Died('died inside a frame while the host waited for ' + pWhat);
          FProcess.Kill;
          FClosed := True;
          raise EPipeModError.CreateCode(E_PROTOCOL, Format('module %s wrote something that is not a frame (%s) ' +
            '(killed)', [FKind, PmAscii(VItem.Error)]));
        end;
    end;
    if VItem.Frame.Kind <> PM_FRAME_CONTROL then
      Exit(VItem.Frame);
    VMsg := PmParseMessage(VItem.Frame.Payload);
    try
      if Handled(VMsg) then
        Continue;
      if PmMessageName(VMsg) = PM_T_ERROR then
        raise ErrorOf(VMsg);
    finally
      VMsg.Free;
    end;
    Exit(VItem.Frame);
  until False;
end;

function TPipeModClient.Post(pMsg: TJSONObject): Int64;
begin
  try
    Result := NewId;
    pMsg.AddPair('id', TJSONNumber.Create(Result));
    FProcess.Send(PM_FRAME_CONTROL, PmJsonBytes(pMsg));
  finally
    pMsg.Free;  // dl:ok free-of-parameter@bb89 -- REVIEWED 2026-12-05 v167 PIPEMOD-HOST: Post / Request own the request object by contract (DocInsight: OWNED, freed here); callers pass PmMessage(...) fresh
  end;
end;

function TPipeModClient.Request(pMsg: TJSONObject; const pReply: string; pTimeoutMs: Cardinal): TJSONObject;
var
  VId: Int64;
  VName: string;
  VFrame: TPipeModFrame;
begin
  VId := Post(pMsg);
  repeat
    VFrame := NextFrame(pTimeoutMs, pReply);
    if VFrame.Kind <> PM_FRAME_CONTROL then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('module %s sent a data frame while the host waited for %s',
        [FKind, pReply]));
    Result := PmParseMessage(VFrame.Payload);
    if (PmMessageName(Result) = pReply) and (PmMessageId(Result) = VId) then
      Exit;
    VName := PmAscii(PmMessageName(Result));
    Result.Free;
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('module %s answered %s where %s was expected', [FKind, VName,
      pReply]));
  until False;
end;

procedure TPipeModClient.SendFrame(pKind: Byte; const pPayload: TBytes);
begin
  FProcess.Send(pKind, pPayload);
end;

procedure TPipeModClient.Start;
var
  VMsg, VReply: TJSONObject;
  VDriver: TJSONValue;
  VMax: Cardinal;
begin
  FProcess.Start;
  FStarted := True;
  VMsg := PmMessage(PM_T_HELLO);
  VMsg.AddPair('protocol', TJSONNumber.Create(PM_PROTOCOL));
  VMsg.AddPair('host_version', DRAGLINT_VERSION);
  VMsg.AddPair('max_frame', TJSONNumber.Create(PM_DEFAULT_MAX_FRAME));
  VReply := Request(VMsg, PM_T_HELLO, FTimeouts.Hello);
  try
    FProtocol := PmInt32(VReply, 'protocol', -1);
    FProtocolMin := PmInt32(VReply, 'protocol_min', FProtocol);
    FProtocolRev := PmInt32(VReply, 'protocol_rev', 1);
    if (FProtocolMin > PM_PROTOCOL) or (FProtocol < PM_PROTOCOL) then
      raise EPipeModError.CreateCode(E_PROTOCOL_VERSION, Format('host speaks protocol %d, module %s speaks %d..%d: %s',
        [PM_PROTOCOL, FKind, FProtocolMin, FProtocol, FProcess.Exe]));
    if not SameText(PmStr(VReply, 'kind'), FKind) then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('module %s says its kind is "%s"', [FProcess.Exe,
        PmAscii(PmStr(VReply, 'kind'))]));
    FModuleVersion := PmAscii(PmStr(VReply, 'module_version'));
    FBitness := PmInt32(VReply, 'bitness', 0);
    FCaps := PmStrArray(VReply, 'caps');
    FDialect := PmAscii(PmStr(VReply, 'dialect'));
    VDriver := VReply.GetValue('driver');
    if VDriver is TJSONObject then
    begin
      FDriverName := PmAscii(PmStr(TJSONObject(VDriver), 'name'));
      FDriverVersion := PmAscii(PmStr(TJSONObject(VDriver), 'version'));
    end;
    VMax := PmUInt32(VReply, 'max_frame', PM_DEFAULT_MAX_FRAME);
    if VMax < PM_MIN_MAX_FRAME then
      VMax := PM_MIN_MAX_FRAME
    else if VMax > PM_DEFAULT_MAX_FRAME then
      VMax := PM_DEFAULT_MAX_FRAME;
    FProcess.SetMaxFrame(VMax);
  finally
    VReply.Free;
  end;
end;

procedure TPipeModClient.Connect(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob);
var
  VMsg, VReply: TJSONObject;
begin
  FSecrets := PmConnSecrets(pConn);
  FProcess.SetSecrets(FSecrets);
  VMsg := PmMessage(PM_T_OPEN);
  VMsg.AddPair('mode', (if pWrite then PM_CAP_WRITE_NEW else 'read'));
  VMsg.AddPair('conn', pConn.Clone as TJSONObject);
  VMsg.AddPair('job', PmJobToJson(pJob));
  VReply := Request(VMsg, PM_T_OPENED, FTimeouts.Open);
  try
    FServer := Scrub(PmStr(VReply, 'server'));
  finally
    VReply.Free;
  end;
end;

function TPipeModClient.ListTables: TArray<TPipeModTable>;
var
  VReply: TJSONObject;
begin
  VReply := Request(PmMessage(PM_T_LIST_TABLES), PM_T_TABLES, FTimeouts.FirstFrame);
  try
    Result := PmTablesFromJson(VReply);
  finally
    VReply.Free;
  end;
end;

function TPipeModClient.Describe(const pTable: string): TPipeModTableInfo;
var
  VMsg, VReply: TJSONObject;
begin
  VMsg := PmMessage(PM_T_DESCRIBE);
  VMsg.AddPair('table', pTable);
  VReply := Request(VMsg, PM_T_DESCRIBED, FTimeouts.FirstFrame);
  try
    Result := PmTableInfoFromJson(VReply);
  finally
    VReply.Free;
  end;
end;

function TPipeModClient.HasCap(const pCap: string): Boolean;
begin
  Result := PmHasCap(FCaps, pCap);
end;

function TPipeModClient.DescribeMeta(const pTable: string): TPipeModTableMeta;
var
  VMsg, VReply: TJSONObject;
begin
  if not HasCap(PM_CAP_FIELD_META) then
    raise EPipeModError.CreateCode(E_CAP_MISSING, Format('module %s (%s) does not list the %s capability',
      [FKind, FProcess.Exe, PM_CAP_FIELD_META])).At(pTable, '', -1, -1);
  VMsg := PmMessage(PM_T_DESCRIBE);
  VMsg.AddPair('table', pTable);
  VMsg.AddPair('meta', TJSONBool.Create(True));
  VReply := Request(VMsg, PM_T_DESCRIBED, FTimeouts.Done);
  try
    Result := PmTableMetaFromJson(VReply);
  finally
    VReply.Free;
  end;
end;

function TPipeModClient.Finish: TPipeModFinishInfo;
var
  VReply: TJSONObject;
begin
  if not HasCap(PM_CAP_FINISH) then
    raise EPipeModError.CreateCode(E_CAP_MISSING, Format('module %s (%s) does not list the %s capability',
      [FKind, FProcess.Exe, PM_CAP_FINISH]));
  VReply := Request(PmMessage(PM_T_FINISH), PM_T_FINISHED, FTimeouts.Done);
  try
    Result := PmFinishedFromJson(VReply);
  finally
    VReply.Free;
  end;
end;

function TPipeModClient.Count(const pTable: string): Int64;
var
  VMsg, VReply: TJSONObject;
begin
  VMsg := PmMessage(PM_T_COUNT);
  VMsg.AddPair('table', pTable);
  VReply := Request(VMsg, PM_T_COUNTED, FTimeouts.FirstFrame);
  try
    Result := PmInt(VReply, 'rows', -1);
  finally
    VReply.Free;
  end;
end;

procedure TPipeModClient.Truncate(const pTable: string);
var
  VMsg: TJSONObject;
begin
  VMsg := PmMessage(PM_T_TRUNCATE);
  VMsg.AddPair('table', pTable);
  Request(VMsg, PM_T_TRUNCATED, FTimeouts.FirstFrame).Free;
end;

function TPipeModClient.Cancel: Int64;
var
  VId: Int64;
  VItem: TPmInbound;
  VMsg: TJSONObject;
  VStart: UInt64;
  VLeft: Int64;
begin
  Result := NO_CANCEL_REPLY;
  if FClosed or not FStarted then
    Exit;
  try
    VId := Post(PmMessage(PM_T_CANCEL));
  except
    on E: EPipeModError do
    begin
      if Assigned(FLog) then
        FLog(Format('[%s] cancel: %s %s (killed)', [FKind, E.Code, Scrub(E.Message)]));
      FProcess.Kill;
      FClosed := True;
      Exit;
    end;
  end;
  VStart := GetTickCount64;
  repeat
    VLeft := Int64(FTimeouts.Close) - Int64(GetTickCount64 - VStart);
    if VLeft <= 0 then
      Break;
    VItem := FProcess.Receive(Cardinal(VLeft));
    if VItem.Result <> prFrame then
      Break;
    if VItem.Frame.Kind <> PM_FRAME_CONTROL then
      Continue; { the rest of the interrupted stream }
    try
      VMsg := PmParseMessage(VItem.Frame.Payload);
    except
      on E: EPipeModError do
      begin
        if Assigned(FLog) then
          FLog(Format('[%s] cancel: %s (killed)', [FKind, E.Message]));
        Break;
      end;
    end;
    try
      if (PmMessageName(VMsg) = PM_T_CANCELLED) and (PmMessageId(VMsg) = VId) then
        Exit(PmInt(VMsg, 'at_batch', -1));
      Handled(VMsg);
    finally
      VMsg.Free;
    end;
  until False;
  FProcess.Kill;
  FClosed := True;
end;

procedure TPipeModClient.Close;
var
  VReply: TJSONObject;
begin
  if FClosed or not FStarted then
    Exit;
  try
    VReply := Request(PmMessage(PM_T_CLOSE), PM_T_CLOSED, FTimeouts.Close);
    VReply.Free;
  except
    on E: EPipeModError do
      if Assigned(FLog) then { a module that does not close is killed below; the job already has its answer }
        FLog(Format('[%s] close: %s %s', [FKind, E.Code, Scrub(E.Message)]));
  end;
  if not FProcess.WaitExit(FTimeouts.Close) then
    FProcess.Kill;
  FClosed := True;
end;

procedure TPipeModClient.Kill;
begin
  FProcess.Kill;
  FClosed := True;
end;

function TPipeModClient.Detail: string;
begin
  Result := Format('kind=%s path=%s version=%s protocol=%d bitness=%d pid=%d', [FKind, FProcess.Exe, FModuleVersion,
    FProtocol, FBitness, FProcess.Pid]);
end;

end.
