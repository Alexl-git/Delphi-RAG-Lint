unit DRagLint.PipeMod.RegenAdapter;

{ drag-lint 1.67 lane PIPEMOD-FB (SPEC-PIPEMOD section 5.3): `repo regen-build --via-modules` moves its rows through
  data modules. TPipeModRowSource / TPipeModRowSink implement the regen row seam (IRegenRowSource / IRegenRowSink and
  their resumable siblings) over protocol `dl-data 1`:

    Source.BeginLoad      hello, open read (the module holds ONE read-only snapshot until close)
    Source.OpenTableAt    count; the read itself is sent at the first ReadBatch (batch_rows = its pMax, skip_rows)
    Source.ReadBatch      the next R frame (+ its B frames) decoded into TRgRowBatch by the table of section 3.5
    Source.CloseTable     drains to read-end (chain checked), or cancel when the table was abandoned
    Source.EndLoad        close, join
    Sink.OpenTableAt      remembers the table; write-begin goes with the first batch (its types name the wire types)
    Sink.WriteBatch       encode, send, wait for the ack of every R frame (one transaction per frame on the module)
    Sink.CloseTable       write-end (rows, batches, chain), returns the rows of write-done
    Sink.CommittedRows / Truncate / Chain    count / truncate / the host's chain of the table

  IPipeModLink is the frame channel to ONE module process: PmProcessLink spawns a module exe (stdio pipes, a job object
  with KILL_ON_JOB_CLOSE, a stderr reader); PmThreadLink runs a driver in-process on a thread over two pipes (tests).
  Reading frames happens on a reader thread with a BOUNDED queue, so the pipe's back-pressure holds and the host never
  buffers more than a few batches. Timeouts (3.6): hello 5 s, open 60 s, frames and acks 300 s, close 10 s; a timeout
  is E_MODULE_TIMEOUT and a kill. Every module error becomes one EPipeModError whose message reads
  'REFUSED <code> <kind> <table>: <msg>'. Not thread-safe: one build thread uses one source and one sink. }

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Data.DB,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.Driver,
  DRagLint.FieldRepo.RegenPlan,
  DRagLint.FieldRepo.RegenBuild;

const
  /// <summary>Module kind of the Firebird data module.</summary>
  PM_KIND_FIREBIRD = 'firebird';
  /// <summary>Module kind of the CSV data module.</summary>
  PM_KIND_CSV = 'csv';

type
  /// <summary>Receives one log line (a module's stderr, prefixed with its kind).</summary>
  TPipeModLogProc = reference to procedure(const pLine: string);

  /// <summary>The frame channel to one running data module (SPEC-PIPEMOD 3.1 / 3.2).</summary>
  /// <remarks>
  /// One owner thread sends and receives; the link reads frames on its own thread into a bounded queue.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuildFb.pas), declaration (DRagLint.PipeMod.RegenAdapter.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.LinkTo (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.LoadViaModules (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.PipeMod.RegenAdapter.PmProcessLink (DRagLint.PipeMod.RegenAdapter.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuildFb, DRagLint.PipeMod.RegenAdapter</para>
  /// <para>Implemented by: TPipeLink, TProcessLink, TThreadLink</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IPipeModLink = interface
    ['{C61B7E24-8F3A-4D59-A0E2-5B9D1F4C7A83}']
    /// <summary>Sends one frame to the module.</summary>
    /// <param name="pKind">PM_FRAME_CONTROL / PM_FRAME_ROWS / PM_FRAME_BLOB.</param>
    /// <param name="pPayload">The payload.</param>
    /// <exception cref="EPipeModError">E_MODULE_DIED when the module's input is closed.</exception>
    procedure Send(pKind: Byte; const pPayload: TBytes);
    /// <summary>Sends the R frame of an encoded batch and the B frames of its blobs, folding them into a chain.</summary>
    /// <param name="pBatch">The batch (at least one row).</param>
    /// <param name="pChain">The table chain (EndBatch is called).</param>
    /// <exception cref="EPipeModError">E_MODULE_DIED when the module's input is closed.</exception>
    procedure SendBatch(const pBatch: TPipeModBatchWriter; const pChain: TPipeModChain);
    /// <summary>Waits for the next frame from the module.</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <param name="pFrame">The frame.</param>
    /// <returns>False when the module's output ended (it exited).</returns>
    /// <exception cref="EPipeModError">E_MODULE_TIMEOUT (the module is killed first); E_PROTOCOL for a malformed
    /// frame.</exception>
    function Receive(pTimeoutMs: Cardinal; out pFrame: TPipeModFrame): Boolean;
    /// <summary>Sets the negotiated max_frame for both directions.</summary>
    /// <param name="pMax">Bytes.</param>
    procedure SetMaxFrame(pMax: Cardinal);
    /// <summary>Ends the module: closes its input, waits for its exit, kills it when it does not exit in time.</summary>
    /// <param name="pTimeoutMs">Longest wait for the exit.</param>
    procedure Finish(pTimeoutMs: Cardinal);
    /// <summary>Kills the module at once (job object / thread abandon) and ends the link.</summary>
    procedure Kill;
    /// <summary>The module's exit code once it ended; -1 while it runs or when unknown.</summary>
    /// <returns>The code.</returns>
    function ExitCode: Integer;
    /// <summary>Where the module runs ('path=<exe> pid=<n>' or 'in-process'), for the MODULE journal line.</summary>
    /// <returns>The text.</returns>
    function Where: string;
    /// <summary>The last stderr lines of the module (for E_MODULE_DIED).</summary>
    /// <returns>Up to 20 lines.</returns>
    function LastLog: TArray<string>;
  end;

  /// <summary>Makes the link to a module of a kind (TRgBuildOptions test seam; nil = spawn the exe found by kind).</summary>
  TPipeModLinkFactory = reference to function(const pKind: string): IPipeModLink;

  /// <summary>The conversation with one module: hello, open, one request at a time, errors as exceptions.</summary>
  /// <remarks>
  /// Owns its link: Destroy closes the module (close, join, kill on timeout) and never raises.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.RegenAdapter.pas) ?, DRagLint.PipeMod.RegenAdapter.TPipeModRowSink.Create (DRagLint.PipeMod.RegenAdapter.pas), DRagLint.PipeMod.RegenAdapter.TPipeModRowSource.Create (DRagLint.PipeMod.RegenAdapter.pas)</para>
  /// <para>Used in units: DRagLint.PipeMod.RegenAdapter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPipeModSession = class
  private
    FLink: IPipeModLink;
    FKind: string;
    FNextId: Int64;
    FLog: TPipeModLogProc;
    FHello: TJSONObject;
    FOpen: Boolean;
    FClosed: Boolean;
    FSecrets: TArray<string>;
    function NextId: Int64;
    function Refused(const pMsg: TJSONObject): EPipeModError;
    function Died(const pWhat: string): EPipeModError;
  public
    /// <summary>Creates a session over a link.</summary>
    /// <param name="pLink">The link (the session ends the module).</param>
    /// <param name="pKind">The module kind expected in hello.</param>
    /// <param name="pLog">Receives warnings and progress lines; may be nil.</param>
    constructor Create(const pLink: IPipeModLink; const pKind: string; const pLog: TPipeModLogProc);
    /// <summary>Closes the module (close, 10 s join, kill) unless that happened.</summary>
    destructor Destroy; override;
    /// <summary>hello (5 s), checks protocol and kind; open (60 s) in a mode.</summary>
    /// <param name="pWrite">True for write-new.</param>
    /// <param name="pConn">The conn object (copied into the open frame; not owned).</param>
    /// <param name="pJob">The job.</param>
    /// <exception cref="EPipeModError">E_PROTOCOL_VERSION, E_PROTOCOL (wrong kind), the module's own refusal.</exception>
    procedure Start(pWrite: Boolean; const pConn: TJSONObject; const pJob: TPipeModJob);
    /// <summary>Sends a control message and waits for its reply.</summary>
    /// <param name="pMsg">The message; an "id" is added here; freed here.</param>
    /// <param name="pReply">The reply name expected.</param>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <returns>The reply; the caller frees it.</returns>
    /// <exception cref="EPipeModError">The module's error frame, a died / timed-out module, an unexpected frame.</exception>
    function Request(const pMsg: TJSONObject; const pReply: string; pTimeoutMs: Cardinal): TJSONObject;
    /// <summary>The next frame that is not progress / warning (those go to the log).</summary>
    /// <param name="pTimeoutMs">Longest wait.</param>
    /// <returns>The frame (an error control frame is raised, not returned).</returns>
    function NextFrame(pTimeoutMs: Cardinal): TPipeModFrame;
    /// <summary>close (10 s), then join or kill. Never raises.</summary>
    procedure Close;
    /// <summary>The detail of the MODULE journal line (role is the caller's).</summary>
    /// <returns>'kind=.. version=.. protocol=.. bitness=.. path=..'.</returns>
    function ModuleDetail: string;
    /// <summary>The module's capabilities (after Start).</summary>
    /// <returns>The names.</returns>
    function Caps: TArray<string>;
    /// <summary>The link (for sending R / B frames).</summary>
    property Link: IPipeModLink read FLink;
    /// <summary>The module kind.</summary>
    property Kind: string read FKind;
  end;

  /// <summary>Rows of a regeneration read from a data module (SPEC-PIPEMOD 5.3).</summary>
  /// <remarks>
  /// One build thread; the call order of IRegenRowSource. The batch size of a table is fixed by its first
  /// ReadBatch (a later pMax that differs is refused).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.RegenBuildFb.TBuild.LoadViaModules (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuildFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPipeModRowSource = class(TInterfacedObject, IRegenRowSource, IRegenRowSourceResumable)  // dl:ok high-response@8b74 -- REVIEWED 2026-12-05 v167 PIPEMOD-FB: one adapter class per regen seam direction (IRegenRowSource + the resumable sibling over the dl-data 1 protocol); splitting it would split one protocol conversation
  private
    FSession: TPipeModSession;
    FConn: TJSONObject;
    FJob: TPipeModJob;
    FLoad: TRgLoad;
    FSkip: Int64;
    FBatchRows: Integer;
    FReading, FEnded: Boolean;
    FColumns: TArray<TPipeModColumn>;
    FTypes: TArray<TFieldType>;
    FReader: TPipeModBatchReader;
    FChain: TPipeModChain;
    FRows: Int64;
    FReadId: Int64;
    procedure StartRead(pMax: Integer);
    procedure EndRead(const pMsg: TJSONObject);
    procedure Abandon;
  public
    /// <summary>Creates the source.</summary>
    /// <param name="pLink">The link to the module (owned by the source's session).</param>
    /// <param name="pKind">The module kind.</param>
    /// <param name="pConn">The conn object (owned by the source).</param>
    /// <param name="pJob">The job.</param>
    /// <param name="pLog">Receives module log lines; may be nil.</param>
    constructor Create(const pLink: IPipeModLink; const pKind: string; pConn: TJSONObject; const pJob: TPipeModJob;
      const pLog: TPipeModLogProc);
    /// <summary>Closes the module.</summary>
    destructor Destroy; override;
    /// <summary>hello + open read.</summary>
    procedure BeginLoad;
    /// <summary>OpenTableAt(pLoad, 0).</summary>
    /// <param name="pLoad">The load entry.</param>
    /// <returns>The table's row count.</returns>
    function OpenTable(const pLoad: TRgLoad): Int64;
    /// <summary>count, then remembers where the read starts.</summary>
    /// <param name="pLoad">The load entry.</param>
    /// <param name="pSkipRows">Rows to skip.</param>
    /// <returns>The table's row count (the whole table).</returns>
    function OpenTableAt(const pLoad: TRgLoad; pSkipRows: Int64): Int64;
    /// <summary>The next batch.</summary>
    /// <param name="pMax">Rows per batch; the first call fixes it for the table.</param>
    /// <param name="pBatch">The rows.</param>
    /// <returns>False after read-end.</returns>
    function ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
    /// <summary>Drains or cancels the read.</summary>
    procedure CloseTable;
    /// <summary>close, join.</summary>
    procedure EndLoad;
    /// <summary>The MODULE journal detail (after BeginLoad).</summary>
    /// <returns>The text.</returns>
    function ModuleDetail: string;
  end;

  /// <summary>Rows of a regeneration written through a data module into a job-owned target (SPEC-PIPEMOD 5.3).</summary>
  /// <remarks>
  /// Each WriteBatch is durable when it returns (the module commits every R frame and acks it).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.RegenBuildFb.TBuild.LoadViaModules (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuildFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPipeModRowSink = class(TInterfacedObject, IRegenRowSink, IRegenRowSinkResumable)
  private
    FSession: TPipeModSession;
    FConn: TJSONObject;
    FJob: TPipeModJob;
    FStarted: Boolean;
    FLoad: TRgLoad;
    FFrom: TRgBatchMark;
    FBegun: Boolean;
    FColumns: TArray<TPipeModColumn>;
    FWriter: TPipeModBatchWriter;
    FChain: TPipeModChain;
    FNextBatch: Cardinal;
    FRows, FBatches: Int64;
    procedure Started;
    procedure BeginTable(const pBatch: TRgRowBatch);
    procedure SendFrame;
  public
    /// <summary>Creates the sink.</summary>
    /// <param name="pLink">The link to the module (owned by the sink's session).</param>
    /// <param name="pKind">The module kind.</param>
    /// <param name="pConn">The conn object (owned by the sink).</param>
    /// <param name="pJob">The job (PlanHash = the INCOMPLETE mark the module checks).</param>
    /// <param name="pLog">Receives module log lines; may be nil.</param>
    constructor Create(const pLink: IPipeModLink; const pKind: string; pConn: TJSONObject; const pJob: TPipeModJob;
      const pLog: TPipeModLogProc);
    /// <summary>Closes the module.</summary>
    destructor Destroy; override;
    /// <summary>hello + open write-new (also done by the first call that needs the module).</summary>
    procedure Start;
    /// <summary>OpenTableAt with a fresh mark.</summary>
    /// <param name="pLoad">The load entry.</param>
    procedure OpenTable(const pLoad: TRgLoad);
    /// <summary>Remembers the table and where it continues.</summary>
    /// <param name="pLoad">The load entry.</param>
    /// <param name="pFrom">The last durable batch.</param>
    procedure OpenTableAt(const pLoad: TRgLoad; const pFrom: TRgBatchMark);
    /// <summary>Encodes and sends the rows; returns after the module acknowledged the commit.</summary>
    /// <param name="pBatch">The rows.</param>
    procedure WriteBatch(const pBatch: TRgRowBatch);
    /// <summary>write-end; the rows of write-done.</summary>
    /// <returns>Rows written in this session of the table.</returns>
    function CloseTable: Int64;
    /// <summary>count on the target.</summary>
    /// <param name="pLoad">The load entry.</param>
    /// <returns>The count.</returns>
    function CommittedRows(const pLoad: TRgLoad): Int64;
    /// <summary>truncate on the target.</summary>
    /// <param name="pLoad">The load entry.</param>
    procedure Truncate(const pLoad: TRgLoad);
    /// <summary>The host's chain of the table after the last acknowledged frame.</summary>
    /// <returns>Hex.</returns>
    function Chain: string;
    /// <summary>The MODULE journal detail (after Start).</summary>
    /// <returns>The text.</returns>
    function ModuleDetail: string;
    /// <summary>Closes the module now (close, join, kill on timeout), whoever still holds the sink; never raises.</summary>
    /// <remarks>
    /// After it the module has let go of the target file; any later call fails with E_MODULE_DIED.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.LoadViaModules (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
    /// <para>Calls: DRagLint.PipeMod.RegenAdapter.TPipeModSession.Close</para>
    /// <para>Reads: FSession</para>
    /// <seealso cref="DRagLint.PipeMod.RegenAdapter.TPipeModSession.Close"/>
    /// <seealso cref="DRagLint.PipeMod.RegenAdapter.TPipeModRowSink.BeginTable"/>
    /// <seealso cref="DRagLint.PipeMod.RegenAdapter.TPipeModRowSink.Chain"/>
    /// <seealso cref="DRagLint.PipeMod.RegenAdapter.TPipeModRowSink.CloseTable"/>
    /// <seealso cref="DRagLint.PipeMod.RegenAdapter.TPipeModRowSink.CommittedRows"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Finish;
  end;

/// <summary>A link that spawns a module exe with stdio pipes inside a kill-on-close job object.</summary>
/// <param name="pExe">Absolute path of dl-data-KIND.exe.</param>
/// <param name="pKind">The kind (stderr lines are prefixed with it).</param>
/// <param name="pLog">Receives the module's stderr lines; may be nil.</param>
/// <returns>The link.</returns>
/// <exception cref="EPipeModError">E_MODULE_DIED when the exe cannot be started.</exception>
function PmProcessLink(const pExe, pKind: string; const pLog: TPipeModLogProc): IPipeModLink;

/// <summary>A link that runs a driver in-process on its own thread over two pipes (the protocol is the real one).</summary>
/// <param name="pFactory">Makes the driver.</param>
/// <param name="pLog">Receives the skeleton's log lines; may be nil.</param>
/// <returns>The link.</returns>
function PmThreadLink(const pFactory: TPipeModDriverFactory; const pLog: TPipeModLogProc): IPipeModLink;  // dl:ok unused-public-symbol@f665 -- REVIEWED 2026-12-05 v167 PIPEMOD-FB: test seam: RegenBuildTests (DL_TEST_VIA_MODULES=thread) and PipeModFirebirdTests run the real protocol in-process through it

/// <summary>The installed module exe of a kind: &lt;exe dir&gt;\modules\dl-data-KIND.exe, then modules\x86\.</summary>
/// <param name="pKind">The kind.</param>
/// <param name="pExeDir">The engine's folder ('' = this process's exe folder).</param>
/// <returns>The path; '' when neither exists.</returns>
/// <remarks>
/// Never PATH, never the current directory (SPEC-PIPEMOD 5.6).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.DryRun (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.LinkTo (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.LoadViaModules (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Refusal (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: ParamStr, System.SysUtils.ExtractFileDir, System.SysUtils.FileExists, System.SysUtils.IncludeTrailingPathDelimiter</para>
/// <para>Returns: IncludeTrailingPathDelimiter(VDir) + VSub + PathDelim + MODULE_PREFIX + pKind + '.exe'; ''</para>
/// <seealso cref="System.SysUtils.ExtractFileDir"/>
/// <seealso cref="System.SysUtils.FileExists"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PmFindModuleExe(const pKind: string; const pExeDir: string = ''): string;

/// <summary>The firebird conn object (SPEC-PIPEMOD 8.1) of a FireDAC connection string.</summary>
/// <param name="pFireDac">'Database=..;User_Name=..;Password=..' pairs.</param>
/// <param name="pClientLibrary">The fbclient.dll the module must load ('' = its default).</param>
/// <returns>A new object; the caller owns it. Keys other than the section 8.1 ones go into "params".</returns>
function PmFbConnOf(const pFireDac, pClientLibrary: string): TJSONObject;

/// <summary>The fbclient.dll this process has loaded ('' when none): the module then reads with the same client.</summary>
/// <returns>The full path.</returns>
function PmLoadedFbClient: string;

implementation

uses
  Winapi.Windows,
  System.SyncObjs,
  System.Variants,
  System.Generics.Collections,
  Data.FmtBcd,
  Data.SqlTimSt,
  DRagLint.Core.Model,
  DRagLint.PipeMod.ModuleMain;

const
  MODULES_DIR = 'modules';
  MODULES_X86 = 'x86';
  MODULE_PREFIX = 'dl-data-';
  HELLO_MS = 5000;
  OPEN_MS = 60000;
  FRAME_MS = 300000;
  CLOSE_MS = 10000;
  QUEUE_FRAMES = 4;
  LOG_LINES = 20;
  PIPE_BUFFER = 1024 * 1024;
  KEY_MODE = 'mode';
  KEY_CONN = 'conn';
  KEY_JOB = 'job';
  KEY_TABLE = 'table';
  KEY_ROWS = 'rows';
  KEY_BATCH = 'batch';
  KEY_BATCHES = 'batches';
  KEY_CHAIN = 'chain';
  KEY_CODE = 'code';
  KEY_MSG = 'msg';
  KEY_NATIVE = 'native';
  MODE_READ = 'read';
  FB_KEYS: array[0..6] of string = ('Database', 'Server', 'Port', 'User_Name', 'Password', 'RoleName', 'CharacterSet');
  CONN_KEYS: array[0..6] of string = ('database', 'server', 'port', 'user', 'password', 'role', 'charset');
  FB_CLIENT_DLL = 'fbclient.dll';
  MS_PER_SEC = 1000;
  UNITS_PER_MS = 10;
  SEC_PER_MIN = 60;
  MIN_PER_HOUR = 60;
  UNITS_PER_DAY = 864000000.0;
  STDERR_CHUNK = 64 * 1024;
  LF_BYTE = 10;

{ ---- frame queue + links -------------------------------------------------------------------------------------------- }

type
  { bounded: the reader thread waits while QUEUE_FRAMES frames are unread, so the pipe's back-pressure reaches the module }
  TFrameQueue = class
  private
    FLock: TCriticalSection;
    FItems: TQueue<TPipeModFrame>;
    FFull, FReady: THandle;
    FEnded: Boolean;
    FError: string;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Push(const pFrame: TPipeModFrame);
    procedure Finish(const pError: string);
    function Pop(pTimeoutMs: Cardinal; out pFrame: TPipeModFrame; out pTimedOut: Boolean): Boolean;
  end;

  TFrameReaderThread = class(TThread)
  private
    FReader: TPipeModFrameReader;
    FQueue: TFrameQueue;
  protected
    procedure Execute; override;
  public
    constructor Create(const pReader: TPipeModFrameReader; const pQueue: TFrameQueue);
  end;

  TLineReaderThread = class(TThread)
  private
    FHandle: THandle;
    FPrefix: string;
    FLog: TPipeModLogProc;
    FLines: TList<string>;
    FLock: TCriticalSection;
    procedure Collect(const pChunk: TBytes; var pPending: TBytes);
  protected
    procedure Execute; override;
  public
    constructor Create(pHandle: THandle; const pPrefix: string; const pLog: TPipeModLogProc);
    destructor Destroy; override;
    function Last: TArray<string>;
  end;

  TPipeLink = class(TInterfacedObject, IPipeModLink)
  protected
    FToModule, FFromModule: THandle;
    FOut, FIn: THandleStream;
    FWriter: TPipeModFrameWriter;
    FReader: TPipeModFrameReader;
    FQueue: TFrameQueue;
    FReaderThread: TFrameReaderThread;
    FEnded: Boolean;
    procedure StartReading;
    procedure CloseInput;
    function WaitExit(pTimeoutMs: Cardinal): Boolean; virtual; abstract;
    procedure KillModule; virtual; abstract;
    procedure StopReading;
  public
    destructor Destroy; override;
    procedure Send(pKind: Byte; const pPayload: TBytes);
    procedure SendBatch(const pBatch: TPipeModBatchWriter; const pChain: TPipeModChain);
    function Receive(pTimeoutMs: Cardinal; out pFrame: TPipeModFrame): Boolean;
    procedure SetMaxFrame(pMax: Cardinal);
    procedure Finish(pTimeoutMs: Cardinal);
    procedure Kill;
    function ExitCode: Integer; virtual; abstract;
    function Where: string; virtual; abstract;
    function LastLog: TArray<string>; virtual; abstract;
  end;

  TProcessLink = class(TPipeLink)
  private
    FExe: string;
    FProcess, FThreadHandle, FJob, FErrRead: THandle;
    FPid: Cardinal;
    FErrThread: TLineReaderThread;
  protected
    function WaitExit(pTimeoutMs: Cardinal): Boolean; override;
    procedure KillModule; override;
  public
    constructor Create(const pExe, pKind: string; const pLog: TPipeModLogProc);
    destructor Destroy; override;
    function ExitCode: Integer; override;
    function Where: string; override;
    function LastLog: TArray<string>; override;
  end;

  TModuleThread = class(TThread)
  private
    FFactory: TPipeModDriverFactory;
    FInput, FOutput: THandle;
    FLog: TPipeModLogProc;
    FLines: TList<string>;
    FLock: TCriticalSection;
    FCode: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(const pFactory: TPipeModDriverFactory; pInput, pOutput: THandle; const pLog: TPipeModLogProc);
    destructor Destroy; override;
    function Last: TArray<string>;
  end;

  TThreadLink = class(TPipeLink)
  private
    FModule: TModuleThread;
  protected
    function WaitExit(pTimeoutMs: Cardinal): Boolean; override;
    procedure KillModule; override;
  public
    constructor Create(const pFactory: TPipeModDriverFactory; const pLog: TPipeModLogProc);
    destructor Destroy; override;
    function ExitCode: Integer; override;
    function Where: string; override;
    function LastLog: TArray<string>; override;
  end;

function LinkError(const pCode, pMsg: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(pCode, pMsg);
end;

procedure MakePipe(out pRead, pWrite: THandle; pInheritRead, pInheritWrite: Boolean);
var
  VSecurity: TSecurityAttributes;
begin
  VSecurity := Default(TSecurityAttributes);
  VSecurity.nLength := SizeOf(VSecurity);
  VSecurity.bInheritHandle := True;
  if not CreatePipe(pRead, pWrite, @VSecurity, PIPE_BUFFER) then
    RaiseLastOSError;
  if not pInheritRead then
    SetHandleInformation(pRead, HANDLE_FLAG_INHERIT, 0);
  if not pInheritWrite then
    SetHandleInformation(pWrite, HANDLE_FLAG_INHERIT, 0);
end;

procedure CloseIf(var pHandle: THandle);
begin
  if (pHandle <> 0) and (pHandle <> INVALID_HANDLE_VALUE) then
    CloseHandle(pHandle);
  pHandle := 0;
end;

{ TFrameQueue }

constructor TFrameQueue.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FItems := TQueue<TPipeModFrame>.Create;
  FFull := CreateSemaphore(nil, QUEUE_FRAMES, QUEUE_FRAMES, nil);
  FReady := CreateSemaphore(nil, 0, MaxInt, nil);
end;

destructor TFrameQueue.Destroy;
begin
  CloseHandle(FFull);
  CloseHandle(FReady);
  FItems.Free;
  FLock.Free;
  inherited;
end;

procedure TFrameQueue.Push(const pFrame: TPipeModFrame);
begin
  WaitForSingleObject(FFull, INFINITE);
  FLock.Enter;
  try
    FItems.Enqueue(pFrame);
  finally
    FLock.Leave;
  end;
  ReleaseSemaphore(FReady, 1, nil);
end;

procedure TFrameQueue.Finish(const pError: string);
begin
  FLock.Enter;
  try
    FEnded := True;
    FError := pError;
  finally
    FLock.Leave;
  end;
  ReleaseSemaphore(FReady, 1, nil);
end;

function TFrameQueue.Pop(pTimeoutMs: Cardinal; out pFrame: TPipeModFrame; out pTimedOut: Boolean): Boolean;
begin
  pFrame := Default(TPipeModFrame);
  pTimedOut := WaitForSingleObject(FReady, pTimeoutMs) <> WAIT_OBJECT_0;
  if pTimedOut then
    Exit(False);
  FLock.Enter;
  try
    Result := FItems.Count > 0;
    if Result then
      pFrame := FItems.Dequeue
    else
    begin
      ReleaseSemaphore(FReady, 1, nil); { the end stays visible to the next Pop }
      if FError <> '' then
        raise LinkError(E_PROTOCOL, FError);
    end;
  finally
    FLock.Leave;
  end;
  if Result then
    ReleaseSemaphore(FFull, 1, nil);
end;

{ TFrameReaderThread }

constructor TFrameReaderThread.Create(const pReader: TPipeModFrameReader; const pQueue: TFrameQueue);
begin
  FReader := pReader;
  FQueue := pQueue;
  inherited Create(False);
end;

procedure TFrameReaderThread.Execute;
var
  VFrame: TPipeModFrame;
begin
  try
    while FReader.ReadFrame(VFrame) do
      FQueue.Push(VFrame);
    FQueue.Finish('');
  except
    on E: Exception do
      FQueue.Finish(E.Message);
  end;
end;

{ TLineReaderThread }

constructor TLineReaderThread.Create(pHandle: THandle; const pPrefix: string; const pLog: TPipeModLogProc);
begin
  FHandle := pHandle;
  FPrefix := pPrefix;
  FLog := pLog;
  FLines := TList<string>.Create;
  FLock := TCriticalSection.Create;
  inherited Create(False);
end;

destructor TLineReaderThread.Destroy;
begin
  inherited;
  FLines.Free;
  FLock.Free;
end;

procedure TLineReaderThread.Execute;
var
  VBuffer: TBytes;
  VRead: DWORD;
  VPending: TBytes;
begin
  try
    SetLength(VBuffer, STDERR_CHUNK);
    VPending := nil;
    while ReadFile(FHandle, VBuffer[0], Length(VBuffer), VRead, nil) and (VRead > 0) do
      Collect(Copy(VBuffer, 0, VRead), VPending);
  except
    on E: Exception do
      if Assigned(FLog) then
        FLog(FPrefix + 'the stderr reader stopped: ' + PmAscii(E.Message)); { the module's frames are unaffected }
  end;
end;

procedure TLineReaderThread.Collect(const pChunk: TBytes; var pPending: TBytes);
var
  VLine: string;
  VAt: Integer;
begin
  pPending := pPending + pChunk;
  repeat
    VAt := -1;
    for var i := 0 to High(pPending) do
      if pPending[i] = LF_BYTE then
      begin
        VAt := i;
        Break;
      end;
    if VAt < 0 then
      Break;
    VLine := TEncoding.UTF8.GetString(pPending, 0, VAt).TrimRight([#13]);
    pPending := Copy(pPending, VAt + 1, MaxInt);
    FLock.Enter;
    try
      FLines.Add(VLine);
      if FLines.Count > LOG_LINES then
        FLines.Delete(0);
    finally
      FLock.Leave;
    end;
    if Assigned(FLog) then
      FLog(FPrefix + PmAscii(VLine));
  until False;
end;

function TLineReaderThread.Last: TArray<string>;
begin
  FLock.Enter;
  try
    Result := FLines.ToArray;
  finally
    FLock.Leave;
  end;
end;

{ TPipeLink }

procedure TPipeLink.StartReading;
begin
  FOut := THandleStream.Create(FToModule);
  FIn := THandleStream.Create(FFromModule);
  FWriter := TPipeModFrameWriter.Create(FOut);
  FReader := TPipeModFrameReader.Create(FIn);
  FQueue := TFrameQueue.Create;
  FReaderThread := TFrameReaderThread.Create(FReader, FQueue);
end;

procedure TPipeLink.CloseInput;
begin
  CloseIf(FToModule);
end;

procedure TPipeLink.StopReading;
begin
  if FReaderThread <> nil then
  begin
    { the module ended (its output closed) or was killed: the reader sees the end of the pipe; unblock a full queue }
    while not FReaderThread.Finished do
    begin
      ReleaseSemaphore(FQueue.FFull, 1, nil);
      CancelSynchronousIo(FReaderThread.Handle); { a ReadFile still waiting on a pipe whose writer did not close }
      Sleep(1);
    end;
    FReaderThread.WaitFor;
    FreeAndNil(FReaderThread);
  end;
end;

destructor TPipeLink.Destroy;
begin
  if not FEnded then
    Kill;
  StopReading;
  FWriter.Free;
  FReader.Free;
  FOut.Free;
  FIn.Free;
  FQueue.Free;
  CloseIf(FToModule);
  CloseIf(FFromModule);
  inherited;
end;

procedure TPipeLink.Send(pKind: Byte; const pPayload: TBytes);
begin
  if FToModule = 0 then
    raise LinkError(E_MODULE_DIED, 'the module''s input is closed');
  try
    FWriter.WriteFrame(pKind, pPayload);
  except
    on E: EPipeModError do
      raise;
    on E: Exception do
      raise LinkError(E_MODULE_DIED, 'the module stopped reading its input: ' + E.Message);
  end;
end;

procedure TPipeLink.SendBatch(const pBatch: TPipeModBatchWriter; const pChain: TPipeModChain);
begin
  if FToModule = 0 then
    raise LinkError(E_MODULE_DIED, 'the module''s input is closed');
  try
    PmSendBatch(FWriter, pBatch, pChain);
  except
    on E: EPipeModError do
      raise;
    on E: Exception do
      raise LinkError(E_MODULE_DIED, 'the module stopped reading its input: ' + E.Message);
  end;
end;

function TPipeLink.Receive(pTimeoutMs: Cardinal; out pFrame: TPipeModFrame): Boolean;
var
  VTimedOut: Boolean;
begin
  Result := FQueue.Pop(pTimeoutMs, pFrame, VTimedOut);
  if VTimedOut then
  begin
    Kill;
    raise LinkError(E_MODULE_TIMEOUT, Format('no frame from the module within %d s -- it was killed',
      [pTimeoutMs div MS_PER_SEC]));
  end;
end;

procedure TPipeLink.SetMaxFrame(pMax: Cardinal);
begin
  FWriter.MaxFrame := pMax;
  FReader.MaxFrame := pMax; { read on the reader thread: a Cardinal store, picked up by the next frame }
end;

procedure TPipeLink.Finish(pTimeoutMs: Cardinal);
begin
  if FEnded then
    Exit;
  CloseInput;
  if not WaitExit(pTimeoutMs) then
    KillModule;
  FEnded := True;
  StopReading;
end;

procedure TPipeLink.Kill;
begin
  if FEnded then
    Exit;
  CloseInput;
  KillModule;
  FEnded := True;
end;

{ TProcessLink }

constructor TProcessLink.Create(const pExe, pKind: string; const pLog: TPipeModLogProc);
var
  VInRead, VOutWrite, VErrWrite: THandle;
  VStartup: TStartupInfo;
  VInfo: TProcessInformation;
  VLimit: TJobObjectExtendedLimitInformation;
  VCommand: string;
begin
  inherited Create;
  FExe := pExe;
  MakePipe(VInRead, FToModule, True, False);
  MakePipe(FFromModule, VOutWrite, False, True);
  MakePipe(FErrRead, VErrWrite, False, True);
  try
    FJob := CreateJobObject(nil, nil);
    VLimit := Default(TJobObjectExtendedLimitInformation);
    VLimit.BasicLimitInformation.LimitFlags := JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    SetInformationJobObject(FJob, JobObjectExtendedLimitInformation, @VLimit, SizeOf(VLimit));
    VStartup := Default(TStartupInfo);
    VStartup.cb := SizeOf(VStartup);
    VStartup.dwFlags := STARTF_USESTDHANDLES;
    VStartup.hStdInput := VInRead;
    VStartup.hStdOutput := VOutWrite;
    VStartup.hStdError := VErrWrite;
    VCommand := '"' + pExe + '"';
    UniqueString(VCommand);
    if not CreateProcess(nil, PChar(VCommand), nil, nil, True, CREATE_NO_WINDOW or CREATE_SUSPENDED, nil,
      PChar(ExtractFileDir(pExe)), VStartup, VInfo) then
      raise LinkError(E_MODULE_DIED, Format('cannot start %s: %s', [PmAscii(pExe), SysErrorMessage(GetLastError)]));
    FProcess := VInfo.hProcess;
    FThreadHandle := VInfo.hThread;
    FPid := VInfo.dwProcessId;
    AssignProcessToJobObject(FJob, FProcess);
    ResumeThread(FThreadHandle);
  finally
    CloseIf(VInRead);
    CloseIf(VOutWrite);
    CloseIf(VErrWrite);
  end;
  FErrThread := TLineReaderThread.Create(FErrRead, pKind + ': ', pLog);
  StartReading;
end;

destructor TProcessLink.Destroy;
begin
  inherited;
  if FErrThread <> nil then
  begin
    FErrThread.WaitFor;
    FreeAndNil(FErrThread);
  end;
  CloseIf(FErrRead);
  CloseIf(FThreadHandle);
  CloseIf(FProcess);
  CloseIf(FJob); { KILL_ON_JOB_CLOSE: nothing outlives the link (S9) }
end;

function TProcessLink.WaitExit(pTimeoutMs: Cardinal): Boolean;
begin
  Result := WaitForSingleObject(FProcess, pTimeoutMs) = WAIT_OBJECT_0;
end;

procedure TProcessLink.KillModule;
begin
  TerminateJobObject(FJob, PM_EXIT_DIED);
  WaitForSingleObject(FProcess, CLOSE_MS);
end;

function TProcessLink.ExitCode: Integer;
var
  VCode: DWORD;
begin
  Result := if (FProcess <> 0) and GetExitCodeProcess(FProcess, VCode) and (VCode <> STILL_ACTIVE) then Integer(VCode) else -1;
end;

function TProcessLink.Where: string;
begin
  Result := Format('path=%s pid=%d', [FExe, FPid]);
end;

function TProcessLink.LastLog: TArray<string>;
begin
  Result := if FErrThread = nil then nil else FErrThread.Last;
end;

{ TModuleThread }

constructor TModuleThread.Create(const pFactory: TPipeModDriverFactory; pInput, pOutput: THandle;
  const pLog: TPipeModLogProc);
begin
  FFactory := pFactory;
  FInput := pInput;
  FOutput := pOutput;
  FLog := pLog;
  FLines := TList<string>.Create;
  FLock := TCriticalSection.Create;
  FCode := -1;
  inherited Create(False);
end;

destructor TModuleThread.Destroy;
begin
  inherited;
  FLines.Free;
  FLock.Free;
end;

procedure TModuleThread.Execute;
var
  VIn, VOut: THandleStream;
begin
  try
    VIn := THandleStream.Create(FInput);
    try
      VOut := THandleStream.Create(FOutput);
      try
        FCode := RunProtocol(FFactory, VIn, VOut,
          procedure(const pLine: string)
          begin
            FLock.Enter;
            try
              FLines.Add(pLine);
              if FLines.Count > LOG_LINES then
                FLines.Delete(0);
            finally
              FLock.Leave;
            end;
            if Assigned(FLog) then
              FLog('in-process: ' + pLine);
          end);
      finally
        VOut.Free;
      end;
    finally
      VIn.Free;
    end;
  except
    on E: Exception do
    begin
      FCode := PM_EXIT_FAILED; { the host sees the end of the output and reports E_MODULE_DIED with this code }
      if Assigned(FLog) then
        FLog('in-process: ' + E.ClassName + ': ' + PmAscii(E.Message));
    end;
  end;
  CloseIf(FOutput); { the host's reader sees the end of the module's output }
  CloseIf(FInput);
end;

function TModuleThread.Last: TArray<string>;
begin
  FLock.Enter;
  try
    Result := FLines.ToArray;
  finally
    FLock.Leave;
  end;
end;

{ TThreadLink }

constructor TThreadLink.Create(const pFactory: TPipeModDriverFactory; const pLog: TPipeModLogProc);
var
  VInRead, VOutWrite: THandle;
begin
  inherited Create;
  MakePipe(VInRead, FToModule, False, False);
  MakePipe(FFromModule, VOutWrite, False, False);
  FModule := TModuleThread.Create(pFactory, VInRead, VOutWrite, pLog);
  StartReading;
end;

destructor TThreadLink.Destroy;
begin
  inherited;
  if FModule <> nil then
  begin
    FModule.WaitFor;
    FreeAndNil(FModule);
  end;
end;

function TThreadLink.WaitExit(pTimeoutMs: Cardinal): Boolean;
begin
  Result := WaitForSingleObject(FModule.Handle, pTimeoutMs) = WAIT_OBJECT_0;
end;

procedure TThreadLink.KillModule;
begin
  { a thread cannot be killed safely: closing both host ends makes the skeleton's reads and writes fail, it ends }
  CloseIf(FFromModule);
  WaitForSingleObject(FModule.Handle, CLOSE_MS);
end;

function TThreadLink.ExitCode: Integer;
begin
  Result := if FModule.Finished then FModule.FCode else -1;
end;

function TThreadLink.Where: string;
begin
  Result := 'in-process';
end;

function TThreadLink.LastLog: TArray<string>;
begin
  Result := FModule.Last;
end;

function PmProcessLink(const pExe, pKind: string; const pLog: TPipeModLogProc): IPipeModLink;
begin
  Result := TProcessLink.Create(pExe, pKind, pLog);
end;

function PmThreadLink(const pFactory: TPipeModDriverFactory; const pLog: TPipeModLogProc): IPipeModLink;
begin
  Result := TThreadLink.Create(pFactory, pLog);
end;

function PmFindModuleExe(const pKind: string; const pExeDir: string): string;
var
  VDir: string;
begin
  VDir := if pExeDir = '' then ExtractFileDir(ParamStr(0)) else pExeDir;
  for var VSub in [MODULES_DIR, MODULES_DIR + PathDelim + MODULES_X86] do
  begin
    Result := IncludeTrailingPathDelimiter(VDir) + VSub + PathDelim + MODULE_PREFIX + pKind + '.exe';
    if FileExists(Result) then
      Exit;
  end;
  Result := '';
end;

function PmFbConnOf(const pFireDac, pClientLibrary: string): TJSONObject;
var
  VParams: TJSONObject;
  VKey, VValue: string;
  VAt: Integer;
begin
  Result := TJSONObject.Create;
  VParams := TJSONObject.Create;
  try
    for var VPair in pFireDac.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    begin
      if not VPair.Contains('=') then
        Continue;
      VKey := Trim(Copy(VPair, 1, Pos('=', VPair) - 1));
      VValue := Trim(Copy(VPair, Pos('=', VPair) + 1, MaxInt));
      VAt := -1;
      for var i := 0 to High(FB_KEYS) do
        if SameText(VKey, FB_KEYS[i]) then
          VAt := i;
      if VAt >= 0 then
        Result.AddPair(CONN_KEYS[VAt], VValue)
      else if not SameText(VKey, 'DriverID') then
        VParams.AddPair(VKey, VValue);
    end;
    if pClientLibrary <> '' then
      Result.AddPair('client_library', pClientLibrary);
    if VParams.Count > 0 then
      Result.AddPair('params', VParams)
    else
      VParams.Free;
  except
    Result.Free;
    raise;
  end;
end;

function PmLoadedFbClient: string;
var
  VModule: HMODULE;
  VPath: array[0..MAX_PATH] of Char;
begin
  Result := '';
  VModule := GetModuleHandle(FB_CLIENT_DLL);
  if (VModule <> 0) and (GetModuleFileName(VModule, VPath, Length(VPath)) > 0) then
    Result := VPath;
end;

{ ---- values -------------------------------------------------------------------------------------------------------- }

function PmWireOfFieldType(pType: TFieldType; out pFixed: Boolean): TPipeModWireType;
begin
  pFixed := pType in [ftFixedChar, ftFixedWideChar];
  case pType of
    ftBoolean:
      Result := pwBool;
    ftSmallint, ftShortint, ftByte:
      Result := pwI16;
    ftInteger, ftWord, ftAutoInc:
      Result := pwI32;
    ftLargeint, ftLongWord:
      Result := pwI64;
    ftSingle:
      Result := pwF32;
    ftFloat, ftExtended:
      Result := pwF64;
    ftBCD, ftFMTBcd, ftCurrency:
      Result := pwDec;
    ftDate:
      Result := pwDate;
    ftTime:
      Result := pwTime;
    ftDateTime, ftTimeStamp:
      Result := pwTs;
    ftString, ftWideString, ftFixedChar, ftFixedWideChar:
      Result := pwText;
    ftBytes, ftVarBytes, ftGuid:
      Result := pwBytes;
    ftBlob, ftGraphic, ftOraBlob:
      Result := pwBlob;
    ftMemo, ftWideMemo, ftFmtMemo, ftOraClob:
      Result := pwMemo;
  else
    Result := pwUnsupported;
  end;
end;

function PmFieldTypeOfColumn(const pColumn: TPipeModColumn): TFieldType;
begin
  case pColumn.Wire of
    pwBool:
      Result := ftBoolean;
    pwI16:
      Result := ftSmallint;
    pwI32:
      Result := ftInteger;
    pwI64:
      Result := ftLargeint;
    pwF32:
      Result := ftSingle;
    pwF64:
      Result := ftFloat;
    pwDec:
      Result := ftFMTBcd;
    pwDate:
      Result := ftDate;
    pwTime:
      Result := ftTime;
    pwTs:
      Result := ftTimeStamp;
    pwTsTz, pwTimeTz:
      Result := ftTimeStampOffset;
    pwText:
      Result := if pColumn.Fixed then ftFixedWideChar else ftWideString;
    pwBytes:
      Result := ftVarBytes;
    pwBlob:
      Result := ftBlob;
    pwMemo:
      Result := ftWideMemo;
  else
    Result := ftUnknown;
  end;
end;

function UnitsOf(pHour, pMinute, pSecond, pMilli: Word): Cardinal;
begin
  Result := ((Cardinal(pHour) * MIN_PER_HOUR + pMinute) * SEC_PER_MIN + pSecond) * (MS_PER_SEC * UNITS_PER_MS) +
    Cardinal(pMilli) * UNITS_PER_MS;
end;

function StampOf(pDays: Int32; pUnits: Cardinal): TSQLTimeStamp;
var
  VMs: Cardinal;
begin
  Result := DateTimeToSQLTimeStamp(PmDateTimeOf(pDays, 0));
  VMs := pUnits div UNITS_PER_MS;
  Result.Fractions := VMs mod MS_PER_SEC;
  VMs := VMs div MS_PER_SEC;
  Result.Second := VMs mod SEC_PER_MIN;
  VMs := VMs div SEC_PER_MIN;
  Result.Minute := VMs mod MIN_PER_HOUR;
  Result.Hour := VMs div MIN_PER_HOUR;
end;

function BytesVariant(const pBytes: TBytes): Variant;
begin
  if pBytes = nil then
    Exit(''); { lesson 3: a zero-length BLOB is the value '' (the in-engine pump's form), never NULL }
  Result := VarArrayCreate([0, High(pBytes)], varByte);
  Move(pBytes[0], VarArrayLock(Result)^, Length(pBytes));
  VarArrayUnlock(Result);
end;

function VariantBytes(const pValue: Variant): TBytes;
var
  VCount: Integer;
begin
  if VarIsStr(pValue) then
    Exit(TEncoding.UTF8.GetBytes(VarToStr(pValue)));
  if not VarIsArray(pValue) then
    raise LinkError(E_TYPE_UNSUPPORTED, 'a binary column holds a ' + VarTypeAsText(VarType(pValue)));
  VCount := VarArrayHighBound(pValue, 1) - VarArrayLowBound(pValue, 1) + 1;
  SetLength(Result, VCount);
  if VCount > 0 then
  begin
    Move(VarArrayLock(pValue)^, Result[0], VCount);
    VarArrayUnlock(pValue);
  end;
end;

function PmVariantOfValue(const pValue: TPipeModValue; const pColumn: TPipeModColumn): Variant;
var
  VBytes: TBytes;
begin
  if pValue.IsNull then
    Exit(Null);
  case pColumn.Wire of
    pwBool:
      Result := pValue.AsInt <> 0;
    pwI16, pwI32:
      Result := Integer(pValue.AsInt);
    pwI64:
      Result := pValue.AsInt;
    pwF32:
      Result := Single(pValue.AsFloat);
    pwF64:
      Result := pValue.AsFloat;
    pwDec:
      Result := VarFMTBcdCreate(StrToBcd(pValue.AsText, TFormatSettings.Invariant));
    pwDate:
      Result := VarFromDateTime(PmDateTimeOf(pValue.Days, 0));
    pwTime:
      Result := VarFromDateTime(pValue.TimeUnits / UNITS_PER_DAY);
    pwTs:
      Result := VarSQLTimeStampCreate(StampOf(pValue.Days, pValue.TimeUnits));
    pwText:
      Result := pValue.AsText;
    pwBytes:
      Result := BytesVariant(pValue.AsBytes);
    pwBlob, pwMemo:
      begin
        VBytes := if pValue.Blob <> nil then PmBlobBytes(pValue.Blob) else pValue.AsBytes;
        if (pColumn.Wire = pwMemo) and (VBytes = nil) then
          Result := pValue.AsText
        else if pColumn.Wire = pwMemo then
          Result := TEncoding.UTF8.GetString(VBytes)
        else
          Result := BytesVariant(VBytes);
      end;
  else
    raise LinkError(E_TYPE_UNSUPPORTED, Format('column %s: wire type %s has no row batch form',
      [PmAscii(pColumn.Name), PmWireName(pColumn.Wire)]));
  end;
end;

function DecText(const pValue: Variant): string;
begin
  if VarIsFMTBcd(pValue) then
    Result := BcdToStr(VarToBcd(pValue), TFormatSettings.Invariant)
  else if VarType(pValue) = varCurrency then
    Result := CurrToStr(Currency(pValue), TFormatSettings.Invariant)
  else if VarType(pValue) in [varSingle, varDouble] then
    Result := FloatToStr(Double(pValue), TFormatSettings.Invariant)
  else
    Result := VarToStr(pValue);
end;

function PmValueOfVariant(const pValue: Variant; pWire: TPipeModWireType): TPipeModValue;
var
  VStamp: TSQLTimeStamp;
  VHour, VMinute, VSecond, VMilli: Word;
begin
  if VarIsNull(pValue) or VarIsEmpty(pValue) then
    Exit(TPipeModValue.Null);
  case pWire of
    pwBool:
      Result := TPipeModValue.OfBool(Boolean(pValue));
    pwI16, pwI32, pwI64:
      Result := TPipeModValue.OfInt(pValue);
    pwF32, pwF64:
      Result := TPipeModValue.OfFloat(Double(pValue));
    pwDec:
      Result := TPipeModValue.OfText(DecText(pValue));
    pwDate:
      Result := TPipeModValue.OfStamp(PmDaysOf(VarToDateTime(pValue)), 0);
    pwTime:
      begin
        DecodeTime(VarToDateTime(pValue), VHour, VMinute, VSecond, VMilli);
        Result := TPipeModValue.OfStamp(0, UnitsOf(VHour, VMinute, VSecond, VMilli));
      end;
    pwTs:
      begin
        VStamp := if VarIsSQLTimeStamp(pValue) then VarToSQLTimeStamp(pValue) else
          DateTimeToSQLTimeStamp(VarToDateTime(pValue));
        Result := TPipeModValue.OfStamp(PmDaysOf(EncodeDate(VStamp.Year, VStamp.Month, VStamp.Day)),
          UnitsOf(VStamp.Hour, VStamp.Minute, VStamp.Second, VStamp.Fractions));
      end;
    pwText:
      Result := TPipeModValue.OfText(VarToStr(pValue));
    pwBytes, pwBlob:
      Result := TPipeModValue.OfBytes(VariantBytes(pValue));
    pwMemo:
      Result := TPipeModValue.OfBytes(TEncoding.UTF8.GetBytes(VarToStr(pValue)));
  else
    raise LinkError(E_TYPE_UNSUPPORTED, 'wire type ' + PmWireName(pWire) + ' has no row batch form');
  end;
end;

{ ---- TPipeModSession ----------------------------------------------------------------------------------------------- }

constructor TPipeModSession.Create(const pLink: IPipeModLink; const pKind: string; const pLog: TPipeModLogProc);
begin
  inherited Create;
  FLink := pLink;
  FKind := pKind;
  FLog := pLog;
end;

destructor TPipeModSession.Destroy;
begin
  Close;
  FHello.Free;
  inherited;
end;

function TPipeModSession.NextId: Int64;
begin
  Inc(FNextId);
  Result := FNextId;
end;

function TPipeModSession.Refused(const pMsg: TJSONObject): EPipeModError;
var
  VTable, VNative: string;
begin
  VTable := PmStr(pMsg, KEY_TABLE);
  VNative := PmScrub(PmStr(pMsg, KEY_NATIVE), FSecrets);
  Result := EPipeModError.CreateCode(PmStr(pMsg, KEY_CODE, E_INTERNAL), Format('REFUSED %s %s %s: %s%s',
    [PmStr(pMsg, KEY_CODE, E_INTERNAL), FKind, if VTable = '' then '-' else VTable, PmScrub(PmStr(pMsg, KEY_MSG), FSecrets),
    if VNative = '' then '' else ' (' + VNative + ')'])).At(VTable, PmStr(pMsg, 'column'), PmInt(pMsg, KEY_BATCH, -1),
    PmInt(pMsg, 'row', -1)).WithNative(VNative);
end;

function TPipeModSession.Died(const pWhat: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(E_MODULE_DIED, Format('REFUSED %s %s -: the module ended %s (exit code %d)%s',
    [E_MODULE_DIED, FKind, pWhat, FLink.ExitCode, if FLink.LastLog = nil then '' else ' -- last log: ' +
    PmScrub(string.Join(' | ', FLink.LastLog), FSecrets)]));
end;

function TPipeModSession.NextFrame(pTimeoutMs: Cardinal): TPipeModFrame;
var
  VMsg: TJSONObject;
  VName: string;
begin
  repeat
    if not FLink.Receive(pTimeoutMs, Result) then
      raise Died('while the host waited for a frame');
    if Result.Kind <> PM_FRAME_CONTROL then
      Exit;
    VMsg := PmParseMessage(Result.Payload);
    try
      VName := PmMessageName(VMsg);
      if VName = PM_T_ERROR then
        raise Refused(VMsg);
      if (VName = PM_T_WARNING) and Assigned(FLog) then
        FLog(Format('%s: warning %s %s.%s: %s', [FKind, PmStr(VMsg, KEY_CODE), PmStr(VMsg, KEY_TABLE),
          PmStr(VMsg, 'column'), PmScrub(PmStr(VMsg, KEY_MSG), FSecrets)]));
      if (VName <> PM_T_WARNING) and (VName <> PM_T_PROGRESS) then
        Exit;
    finally
      VMsg.Free;
    end;
  until False;
end;

function TPipeModSession.Request(const pMsg: TJSONObject; const pReply: string; pTimeoutMs: Cardinal): TJSONObject;
var
  VId: Int64;
  VFrame: TPipeModFrame;
begin
  VId := NextId;
  try
    pMsg.AddPair('id', TJSONNumber.Create(VId));
    FLink.Send(PM_FRAME_CONTROL, PmJsonBytes(pMsg));
  finally
    pMsg.Free;  // dl:ok free-of-parameter@bb89 -- REVIEWED 2026-12-05 v167 PIPEMOD-FB: Request takes ownership of the message by contract (documented on the declaration: "freed here"); every caller passes a fresh PmMessage
  end;
  VFrame := NextFrame(pTimeoutMs);
  if VFrame.Kind <> PM_FRAME_CONTROL then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s -: a data frame where "%s" was due',
      [E_PROTOCOL, FKind, pReply]));
  Result := PmParseMessage(VFrame.Payload);
  if PmMessageName(Result) <> pReply then
  begin
    var VName := PmMessageName(Result);
    Result.Free;
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s -: "%s" where "%s" was due', [E_PROTOCOL, FKind,
      PmAscii(VName), pReply]));
  end;
end;

procedure TPipeModSession.Start(pWrite: Boolean; const pConn: TJSONObject; const pJob: TPipeModJob);
var
  VMsg, VReply: TJSONObject;
begin
  FSecrets := PmConnSecrets(pConn);
  VMsg := PmMessage(PM_T_HELLO);
  VMsg.AddPair('protocol', TJSONNumber.Create(PM_PROTOCOL));
  VMsg.AddPair('host_version', DRAGLINT_VERSION);
  VMsg.AddPair('max_frame', TJSONNumber.Create(PM_DEFAULT_MAX_FRAME));
  FHello := Request(VMsg, PM_T_HELLO, HELLO_MS);
  if (PmInt(FHello, 'protocol_min', -1) > PM_PROTOCOL) or (PmInt(FHello, 'protocol', -1) < PM_PROTOCOL) then
    raise EPipeModError.CreateCode(E_PROTOCOL_VERSION, Format('REFUSED %s %s -: the module speaks protocol %d..%d, ' +
      'this engine %d (%s)', [E_PROTOCOL_VERSION, FKind, PmInt(FHello, 'protocol_min', -1), PmInt(FHello, 'protocol', -1),
      PM_PROTOCOL, FLink.Where]));
  if PmStr(FHello, 'kind') <> FKind then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s -: the module says it is kind "%s"',
      [E_PROTOCOL, FKind, PmAscii(PmStr(FHello, 'kind'))]));
  FLink.SetMaxFrame(PmUInt32(FHello, 'max_frame', PM_DEFAULT_MAX_FRAME));
  VMsg := PmMessage(PM_T_OPEN);
  VMsg.AddPair(KEY_MODE, if pWrite then PM_CAP_WRITE_NEW else MODE_READ);
  VMsg.AddPair(KEY_CONN, TJSONObject(pConn.Clone));
  VMsg.AddPair(KEY_JOB, PmJobToJson(pJob));
  VReply := Request(VMsg, PM_T_OPENED, OPEN_MS);
  VReply.Free;
  FOpen := True;
end;

procedure TPipeModSession.Close;
var
  VReply: TJSONObject;
begin
  if FClosed then
    Exit;
  FClosed := True;
  try
    VReply := Request(PmMessage(PM_T_CLOSE), PM_T_CLOSED, CLOSE_MS);
    VReply.Free;
  except
    on E: Exception do
      if Assigned(FLog) then
        FLog(FKind + ': close was not answered (' + PmAscii(E.Message) + ') -- the module is ended');
  end;
  try
    FLink.Finish(CLOSE_MS);
  except
    on E: Exception do
    begin
      if Assigned(FLog) then
        FLog(FKind + ': the module did not end (' + PmAscii(E.Message) + ') -- killed');
      FLink.Kill;
    end;
  end;
end;

function TPipeModSession.ModuleDetail: string;
begin
  Result := Format('kind=%s version=%s protocol=%d bitness=%d %s', [FKind, PmStr(FHello, 'module_version'),
    PmInt(FHello, 'protocol', -1), PmInt(FHello, 'bitness', -1), FLink.Where]);
end;

function TPipeModSession.Caps: TArray<string>;
begin
  Result := PmStrArray(FHello, 'caps');
end;

{ ---- TPipeModRowSource --------------------------------------------------------------------------------------------- }

constructor TPipeModRowSource.Create(const pLink: IPipeModLink; const pKind: string; pConn: TJSONObject;
  const pJob: TPipeModJob; const pLog: TPipeModLogProc);
begin
  inherited Create;
  FSession := TPipeModSession.Create(pLink, pKind, pLog);
  FConn := pConn;
  FJob := pJob;
end;

destructor TPipeModRowSource.Destroy;
begin
  FReader.Free;
  FChain.Free;
  FSession.Free;
  FConn.Free;
  inherited;
end;

procedure TPipeModRowSource.BeginLoad;
begin
  FSession.Start(False, FConn, FJob);
end;

function TPipeModRowSource.OpenTable(const pLoad: TRgLoad): Int64;
begin
  Result := OpenTableAt(pLoad, 0);
end;

function TPipeModRowSource.OpenTableAt(const pLoad: TRgLoad; pSkipRows: Int64): Int64;
var
  VMsg, VReply: TJSONObject;
begin
  FLoad := pLoad;
  FSkip := pSkipRows;
  FBatchRows := 0;
  FReading := False;
  FEnded := False;
  FRows := 0;
  VMsg := PmMessage(PM_T_COUNT);
  VMsg.AddPair(KEY_TABLE, pLoad.Table);
  VReply := FSession.Request(VMsg, PM_T_COUNTED, FRAME_MS);
  try
    Result := PmInt(VReply, KEY_ROWS, -1);
  finally
    VReply.Free;
  end;
end;

procedure TPipeModRowSource.StartRead(pMax: Integer);
var
  VRead: TPipeModRead;
  VMsg, VReply: TJSONObject;
begin
  VRead := PmDefaultRead(FLoad.Table);
  for var VColumn in LoadedColumns(FLoad) do
  begin
    var VItem := Default(TPipeModReadColumn);
    VItem.Name := VColumn.Name;
    VItem.Expr := VColumn.Expression;
    VRead.Columns := VRead.Columns + [VItem];
  end;
  { a kind without order-by (csv) delivers its file order; asking it to order is E_UNSUPPORTED }
  if PmHasCap(FSession.Caps, PM_CAP_ORDER_BY) then
    VRead.OrderBy := FLoad.OrderBy;
  VRead.SkipRows := FSkip;
  VRead.BatchRows := pMax;
  FReadId := 0;
  VMsg := PmReadToJson(VRead, -1);
  VReply := FSession.Request(VMsg, PM_T_READ_BEGIN, FRAME_MS);
  try
    FColumns := PmColumnsFromJson(VReply, 'columns');
  finally
    VReply.Free;
  end;
  FTypes := nil;
  for var VColumn in FColumns do
    FTypes := FTypes + [PmFieldTypeOfColumn(VColumn)];
  FreeAndNil(FReader);
  FreeAndNil(FChain);
  FReader := TPipeModBatchReader.Create(FColumns);
  FChain := TPipeModChain.Create(FLoad.Table);
  FBatchRows := pMax;
  FReading := True;
end;

procedure TPipeModRowSource.EndRead(const pMsg: TJSONObject);
begin
  FReading := False;
  FEnded := True;
  if (PmInt(pMsg, KEY_ROWS, -1) <> FRows) or not SameText(PmStr(pMsg, KEY_CHAIN), FChain.Hex) then
    raise EPipeModError.CreateCode(E_CHECKSUM, Format('REFUSED %s %s %s: the module read %d row(s) / chain %s, the ' +
      'host received %d / %s', [E_CHECKSUM, FSession.Kind, FLoad.Table, PmInt(pMsg, KEY_ROWS, -1),
      PmAscii(PmStr(pMsg, KEY_CHAIN)), FRows, FChain.Hex]));
end;

function TPipeModRowSource.ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
var
  VFrame: TPipeModFrame;
  VMsg: TJSONObject;
  VRow: TArray<Variant>;
begin
  if FEnded then
  begin
    pBatch.Types := FTypes;
    pBatch.Rows := nil;
    Exit(False);
  end;
  if not FReading then
    StartRead(pMax)
  else if pMax <> FBatchRows then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s %s: the batch size changed mid-table (%d, then %d)',
      [E_PROTOCOL, FSession.Kind, FLoad.Table, FBatchRows, pMax]));
  pBatch.Types := FTypes;
  pBatch.Rows := nil;
  VFrame := FSession.NextFrame(FRAME_MS);
  if VFrame.Kind = PM_FRAME_CONTROL then
  begin
    VMsg := PmParseMessage(VFrame.Payload);
    try
      if PmMessageName(VMsg) <> PM_T_READ_END then
        raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s %s: "%s" inside a read', [E_PROTOCOL,
          FSession.Kind, FLoad.Table, PmAscii(PmMessageName(VMsg))]));
      EndRead(VMsg);
    finally
      VMsg.Free;
    end;
    Exit(False);
  end;
  if VFrame.Kind <> PM_FRAME_ROWS then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s %s: a blob chunk without its row batch',
      [E_PROTOCOL, FSession.Kind, FLoad.Table]));
  FReader.Decode(VFrame.Payload);
  FChain.AddRows(VFrame.Payload);
  while FReader.NeedsBlobs do
  begin
    VFrame := FSession.NextFrame(FRAME_MS);
    if VFrame.Kind <> PM_FRAME_BLOB then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s %s: the blob chunks of batch %d are incomplete',
        [E_PROTOCOL, FSession.Kind, FLoad.Table, FReader.Batch]));
    FReader.AddChunk(VFrame.Payload);
    FChain.AddBlob(VFrame.Payload);
  end;
  FChain.EndBatch;
  for var VWire in FReader.Rows do
  begin
    SetLength(VRow, Length(FColumns));
    for var i := 0 to High(FColumns) do
      VRow[i] := PmVariantOfValue(VWire[i], FColumns[i]);
    pBatch.Rows := pBatch.Rows + [VRow];
    VRow := nil;
  end;
  Inc(FRows, Length(pBatch.Rows));
  Result := True;
end;

procedure TPipeModRowSource.Abandon;
var
  VFrame: TPipeModFrame;
  VMsg: TJSONObject;
  VName: string;
begin
  { 3.7: cancel, then skip the frames in flight until the module says where it stopped }
  VMsg := PmMessage(PM_T_CANCEL);
  try
    FSession.Link.Send(PM_FRAME_CONTROL, PmJsonBytes(VMsg));
  finally
    VMsg.Free;
  end;
  repeat
    try
      VFrame := FSession.NextFrame(CLOSE_MS);
    except
      on E: EPipeModError do
        if E.Code = E_CANCELLED then
          Continue
        else
          raise;
    end;
    if VFrame.Kind <> PM_FRAME_CONTROL then
      Continue;
    VMsg := PmParseMessage(VFrame.Payload);
    try
      VName := PmMessageName(VMsg);
    finally
      VMsg.Free;
    end;
  until VName = PM_T_CANCELLED;
end;

procedure TPipeModRowSource.CloseTable;
begin
  if not FReading then
    Exit;
  FReading := False;
  try
    Abandon;
  except  // dl:ok try-except-swallowed@3a67 -- REVIEWED 2026-12-05 v167 PIPEMOD-FB: CloseTable runs in the pump's finally: raising here would hide the error that abandoned the table; the module is killed instead and the build reports the first error
    on E: Exception do
      FSession.Link.Kill; { the module could not stop cleanly: end it; the build's error path reports the first error }
  end;
end;

procedure TPipeModRowSource.EndLoad;
begin
  FSession.Close;
end;

function TPipeModRowSource.ModuleDetail: string;
begin
  Result := FSession.ModuleDetail;
end;

{ ---- TPipeModRowSink ----------------------------------------------------------------------------------------------- }

constructor TPipeModRowSink.Create(const pLink: IPipeModLink; const pKind: string; pConn: TJSONObject;
  const pJob: TPipeModJob; const pLog: TPipeModLogProc);
begin
  inherited Create;
  FSession := TPipeModSession.Create(pLink, pKind, pLog);
  FConn := pConn;
  FJob := pJob;
end;

destructor TPipeModRowSink.Destroy;
begin
  FWriter.Free;
  FChain.Free;
  FSession.Free;
  FConn.Free;
  inherited;
end;

procedure TPipeModRowSink.Start;
begin
  if FStarted then
    Exit;
  FSession.Start(True, FConn, FJob);
  FStarted := True;
end;

procedure TPipeModRowSink.Started;
begin
  if not FStarted then
    Start;
end;

procedure TPipeModRowSink.OpenTable(const pLoad: TRgLoad);
var
  VFresh: TRgBatchMark;
begin
  VFresh := Default(TRgBatchMark);
  VFresh.Batch := -1;
  OpenTableAt(pLoad, VFresh);
end;

procedure TPipeModRowSink.OpenTableAt(const pLoad: TRgLoad; const pFrom: TRgBatchMark);
begin
  Started;
  FLoad := pLoad;
  FFrom := pFrom;
  FBegun := False;
  FRows := 0;
  FBatches := 0;
  FreeAndNil(FChain);
  FChain := if pFrom.Chain <> '' then TPipeModChain.FromHex(pFrom.Chain) else TPipeModChain.Create(pLoad.Table);
  FNextBatch := pFrom.Batch + 1;
end;

procedure TPipeModRowSink.BeginTable(const pBatch: TRgRowBatch);
var
  VWrite: TPipeModWrite;
  VColumns: TArray<TRgLoadColumn>;
  VFixed: Boolean;
  VReply: TJSONObject;
begin
  VColumns := LoadedColumns(FLoad);
  if Length(VColumns) <> Length(pBatch.Types) then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s %s: %d column type(s) for %d loaded column(s)',
      [E_PROTOCOL, FSession.Kind, FLoad.Table, Length(pBatch.Types), Length(VColumns)]));
  FColumns := nil;
  for var i := 0 to High(VColumns) do
  begin
    var VColumn := Default(TPipeModColumn);
    VColumn.Name := VColumns[i].Name;
    VColumn.Wire := PmWireOfFieldType(pBatch.Types[i], VFixed);
    VColumn.Fixed := VFixed;
    VColumn.Nullable := True;
    if VColumn.Wire = pwUnsupported then
      raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, Format('REFUSED %s %s %s: column %s of type %s has no wire type',
        [E_TYPE_UNSUPPORTED, FSession.Kind, FLoad.Table, VColumn.Name, FieldTypeNames[pBatch.Types[i]]]));
    FColumns := FColumns + [VColumn];
  end;
  VWrite := Default(TPipeModWrite);
  VWrite.Table := FLoad.Table;
  VWrite.Columns := FColumns;
  VWrite.IdentityAlways := FLoad.IdentityAlways;
  VWrite.FirstBatch := FNextBatch;
  VWrite.Chain := FFrom.Chain;
  VReply := FSession.Request(PmWriteToJson(VWrite, -1), PM_T_WRITE_READY, FRAME_MS);
  VReply.Free;
  FreeAndNil(FWriter);
  FWriter := TPipeModBatchWriter.Create(FColumns);
  FWriter.Start(FNextBatch);
  FBegun := True;
end;

{ sends the R frame (+ B frames) of the rows added since Start, folds them into the chain, waits for the ack }
procedure TPipeModRowSink.SendFrame;
var
  VFrame: TPipeModFrame;
  VMsg: TJSONObject;
  VRows: Cardinal;
begin
  VRows := FWriter.RowCount;
  FSession.Link.SendBatch(FWriter, FChain);
  VFrame := FSession.NextFrame(FRAME_MS);
  VMsg := PmParseMessage(VFrame.Payload);
  try
    if (VFrame.Kind <> PM_FRAME_CONTROL) or (PmMessageName(VMsg) <> PM_T_ACK) or
      (PmInt(VMsg, KEY_BATCH, -1) <> FWriter.Batch) then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('REFUSED %s %s %s: no ack for batch %d', [E_PROTOCOL,
        FSession.Kind, FLoad.Table, FWriter.Batch]));
  finally
    VMsg.Free;
  end;
  Inc(FRows, VRows);
  Inc(FBatches);
  FNextBatch := FWriter.Batch + 1;
  FWriter.Start(FNextBatch);
end;

procedure TPipeModRowSink.WriteBatch(const pBatch: TRgRowBatch);
var
  VRow: TPipeModRow;
begin
  if Length(pBatch.Rows) = 0 then
    Exit;
  if not FBegun then
    BeginTable(pBatch);
  for var VSource in pBatch.Rows do
  begin
    SetLength(VRow, Length(FColumns));
    for var i := 0 to High(FColumns) do
      VRow[i] := PmValueOfVariant(VSource[i], FColumns[i].Wire);
    { one R frame per WriteBatch unless the frame would pass max_batch_bytes / max_frame: then every frame is its own
      acknowledged transaction (a crash between them is the lost-ack case of the resume) }
    if (FWriter.RowCount > 0) and ((FWriter.Size >= PM_DEFAULT_MAX_BATCH_BYTES) or FWriter.LastRowHadBlobRef) then
      SendFrame;
    if not FWriter.AddRow(VRow) then
    begin
      SendFrame;
      FWriter.AddRow(VRow);
    end;
  end;
  if FWriter.RowCount > 0 then
    SendFrame;
end;

function TPipeModRowSink.CloseTable: Int64;
var
  VMsg, VReply: TJSONObject;
begin
  if not FBegun then
    Exit(0); { no row reached the sink: the module never heard of the table }
  VMsg := PmMessage(PM_T_WRITE_END);
  VMsg.AddPair(KEY_ROWS, TJSONNumber.Create(FRows));
  VMsg.AddPair(KEY_BATCHES, TJSONNumber.Create(FBatches));
  VMsg.AddPair(KEY_CHAIN, FChain.Hex);
  VReply := FSession.Request(VMsg, PM_T_WRITE_DONE, FRAME_MS);
  try
    Result := PmInt(VReply, KEY_ROWS, -1);
  finally
    VReply.Free;
  end;
  FBegun := False;
end;

function TPipeModRowSink.CommittedRows(const pLoad: TRgLoad): Int64;
var
  VMsg, VReply: TJSONObject;
begin
  Started;
  VMsg := PmMessage(PM_T_COUNT);
  VMsg.AddPair(KEY_TABLE, pLoad.Table);
  VReply := FSession.Request(VMsg, PM_T_COUNTED, FRAME_MS);
  try
    Result := PmInt(VReply, KEY_ROWS, -1);
  finally
    VReply.Free;
  end;
end;

procedure TPipeModRowSink.Truncate(const pLoad: TRgLoad);
var
  VMsg, VReply: TJSONObject;
begin
  Started;
  VMsg := PmMessage(PM_T_TRUNCATE);
  VMsg.AddPair(KEY_TABLE, pLoad.Table);
  VReply := FSession.Request(VMsg, PM_T_TRUNCATED, FRAME_MS);
  VReply.Free;
end;

function TPipeModRowSink.Chain: string;
begin
  Result := if FChain = nil then '' else FChain.Hex;
end;

function TPipeModRowSink.ModuleDetail: string;
begin
  Result := FSession.ModuleDetail;
end;

procedure TPipeModRowSink.Finish;
begin
  FSession.Close;
end;

end.
