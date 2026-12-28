unit DLT.T4f.Common;

/// <summary>Shared helpers of the DTEST4F twins (1.68/1.69, lane DTEST4F): the runners blocked by a real DB, the lsp / serve (MCP)
/// stdio protocol, python, node or a VS Code profile. TT4fRpc runs one SPAWNED engine with its stdin read from a file and parses what it
/// wrote (LSP Content-Length frames or MCP JSON lines) -- the shape of retired lsp_stdio_helpers.ps1 LspSession and of every runner that uses
/// Start-Process -RedirectStandardInput. TT4fPipe is a live stdin/stdout session for the few runners that interleave writes and reads
/// (System.Diagnostics.Process with redirected streams). TT4fDb hands out scratch COPIES of a DB, one copy at a time per Windows session,
/// and refuses to give an engine a real index DB.</summary>
/// <remarks>Every child runs in a Job Object (KILL_ON_JOB_CLOSE): a timeout or a Free kills the whole tree. Scratch files live in the
/// caller's folder or under TDLWorkDir.Root and are deleted by their owner. Nothing here runs dcc, msbuild, python, node or VS Code.
/// Not thread-safe per instance; separate instances are independent.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Winapi.Windows,
  DLT.Process;

const
  /// <summary>Default hard limit of one scripted stdio session: 2 minutes.</summary>
  T4F_RPC_TIMEOUT_MS = 120000;
  /// <summary>The LspSession id of initialize.</summary>
  T4F_LSP_ID_INIT = 1;
  /// <summary>The LspSession id of shutdown.</summary>
  T4F_LSP_ID_SHUTDOWN = 2;
  /// <summary>The LspSession id of the first scripted request (the next ones count up).</summary>
  T4F_LSP_ID_FIRST = 11;

type
  /// <summary>One request or notification of a scripted LSP session.</summary>
  TT4fLspReq = record
    /// <summary>JSON-RPC method.</summary>
    Method: string;
    /// <summary>Raw JSON of params ('{}' when empty).</summary>
    ParamsJson: string;
    /// <summary>True = a notification (no id, not counted in the id sequence).</summary>
    Notify: Boolean;
    /// <summary>A request (gets the next id from T4F_LSP_ID_FIRST on).</summary>
    /// <param name="pMethod">JSON-RPC method.</param>
    /// <param name="pParamsJson">Raw JSON of params.</param>
    /// <returns>The request.</returns>
    class function Req(const pMethod, pParamsJson: string): TT4fLspReq; static;
    /// <summary>A notification (no id).</summary>
    /// <param name="pMethod">JSON-RPC method.</param>
    /// <param name="pParamsJson">Raw JSON of params.</param>
    /// <returns>The notification.</returns>
    class function Note(const pMethod, pParamsJson: string): TT4fLspReq; static;
  end;

  /// <summary>Every message one stdio session produced, in order, plus the process result.</summary>
  /// <remarks>Owns its JSON objects; free the result when done.</remarks>
  TT4fRpcResult = class
  strict private
    FMessages: TObjectList<TJSONObject>;
    FProc: TDLProcResult;
  public
    /// <summary>An empty result.</summary>
    constructor Create;
    /// <summary>Frees the messages.</summary>
    destructor Destroy; override;
    /// <summary>Takes ownership of pMsg and appends it.</summary>
    /// <param name="pMsg">A parsed message; nil is ignored.</param>
    procedure Add(pMsg: TJSONObject);
    /// <summary>The messages in arrival order (owned by this result).</summary>
    /// <returns>The messages.</returns>
    function Messages: TArray<TJSONObject>;
    /// <summary>The response with this numeric id (the last one when there are several).</summary>
    /// <param name="pId">The request id.</param>
    /// <returns>The response object, or nil when none arrived.</returns>
    function Response(pId: Integer): TJSONObject;
    /// <summary>The "result" member of the response with this id.</summary>
    /// <param name="pId">The request id.</param>
    /// <returns>The result value (TJSONNull for a JSON null), or nil when no response or an error response.</returns>
    function ResultOf(pId: Integer): TJSONValue;
    /// <summary>The "error" member of the response with this id.</summary>
    /// <param name="pId">The request id.</param>
    /// <returns>The error object, or nil.</returns>
    function ErrorOf(pId: Integer): TJSONObject;
    /// <summary>True when request pId was answered with a JSON null result (retired lsp_stdio_helpers IsNull).</summary>
    /// <param name="pId">The request id.</param>
    /// <returns>True for a null result.</returns>
    function IsNullResult(pId: Integer): Boolean;
    /// <summary>The server-to-client notifications with this method (e.g. textDocument/publishDiagnostics).</summary>
    /// <param name="pMethod">The method.</param>
    /// <returns>The notifications in order (owned by this result).</returns>
    function Notifications(const pMethod: string): TArray<TJSONObject>;
    /// <summary>How many messages carry an "id" and a "result" or "error" (answered requests).</summary>
    /// <returns>The reply count.</returns>
    function ReplyCount: Integer;
    /// <summary>Exit code, raw stdout / stderr, elapsed time and timeout flag of the child.</summary>
    property Proc: TDLProcResult read FProc write FProc;
  end;

  /// <summary>Scripted stdio sessions: one spawned engine, stdin from a file, output parsed after exit.</summary>
  TT4fRpc = class
  public
    /// <summary>One LSP frame: `Content-Length: n` CRLF CRLF json, n = the UTF-8 byte count of pJson.</summary>
    /// <param name="pJson">The message JSON.</param>
    /// <returns>The framed message.</returns>
    class function Frame(const pJson: string): string;
    /// <summary>The JSON of a request (pId &gt; 0) or a notification (pId = 0).</summary>
    /// <param name="pId">The id, 0 for a notification.</param>
    /// <param name="pMethod">The method.</param>
    /// <param name="pParamsJson">Raw JSON of params.</param>
    /// <returns>The message JSON.</returns>
    class function Msg(pId: Integer; const pMethod, pParamsJson: string): string;
    /// <summary>Parses Content-Length framed output into pInto (frames that do not parse as JSON objects are skipped).</summary>
    /// <param name="pRaw">The child's stdout.</param>
    /// <param name="pInto">Receives the messages.</param>
    class procedure ParseFramed(const pRaw: string; pInto: TT4fRpcResult);
    /// <summary>Parses JSON-lines output (MCP `serve`) into pInto: every line that parses as a JSON object.</summary>
    /// <param name="pRaw">The child's stdout.</param>
    /// <param name="pInto">Receives the messages.</param>
    class procedure ParseLines(const pRaw: string; pInto: TT4fRpcResult);
    /// <summary>Runs pExe pArgs with pStdIn as its stdin (written UTF-8, no BOM, to a file in pWorkDir) and returns the raw result.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pStdIn">The complete stdin text.</param>
    /// <param name="pWorkDir">Child cwd; the stdin file is written here and deleted after the run.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>The process result.</returns>
    /// <exception cref="EOSError">The spawn failed.</exception>
    class function RunText(const pExe: string; const pArgs: array of string; const pStdIn, pWorkDir: string;
      pTimeoutMs: Cardinal = T4F_RPC_TIMEOUT_MS): TDLProcResult;  // dl:ok default-parameter@0d2a -- REVIEWED 2026-12-06 DTEST4F: the default mirrors TDLProcess.Run (a test helper: every twin passes the same timeout; no shipped caller to recompile)
    /// <summary>A scripted session: RunText, then ParseFramed (pFramed) or ParseLines.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pArgs">Its arguments (e.g. ['lsp', '--db', Db]).</param>
    /// <param name="pStdIn">The complete stdin text.</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <param name="pFramed">True for LSP framing, False for JSON lines.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>A new result; the caller frees it.</returns>
    class function Script(const pExe: string; const pArgs: array of string; const pStdIn, pWorkDir: string; pFramed: Boolean;
      pTimeoutMs: Cardinal = T4F_RPC_TIMEOUT_MS): TT4fRpcResult;  // dl:ok default-parameter@7a46 -- REVIEWED 2026-12-06 DTEST4F: the default mirrors TDLProcess.Run (a test helper: every twin passes the same timeout; no shipped caller to recompile)
    /// <summary>retired lsp_stdio_helpers.ps1 LspSession: initialize (id 1), initialized, pReqs (ids 11.. for requests), shutdown (id 2);
    /// `lsp --db pDb` plus pExtra; stdin EOF ends the server.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <param name="pDb">The --db value (a scratch DB; never a real one -- see TT4fDb.Guard).</param>
    /// <param name="pReqs">The scripted requests / notifications.</param>
    /// <param name="pExtra">Extra arguments after --db.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>A new result; the caller frees it.</returns>
    /// <exception cref="EArgumentException">pDb is a real index DB.</exception>
    class function LspSession(const pExe, pWorkDir, pDb: string; const pReqs: array of TT4fLspReq; const pExtra: array of string;
      pTimeoutMs: Cardinal = T4F_RPC_TIMEOUT_MS): TT4fRpcResult;  // dl:ok default-parameter@7a46 -- REVIEWED 2026-12-06 DTEST4F: the default mirrors TDLProcess.Run (a test helper: every twin passes the same timeout; no shipped caller to recompile)
    /// <summary>A `serve` (MCP) session: pLines written one per line (CRLF, as StreamWriter.WriteLine), stdin EOF ends the server.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <param name="pDb">The --db value (a scratch DB).</param>
    /// <param name="pLines">The JSON-RPC lines.</param>
    /// <param name="pExtra">Extra arguments after --db.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>A new result; the caller frees it.</returns>
    /// <exception cref="EArgumentException">pDb is a real index DB.</exception>
    class function McpSession(const pExe, pWorkDir, pDb: string; const pLines: array of string; const pExtra: array of string;
      pTimeoutMs: Cardinal = T4F_RPC_TIMEOUT_MS): TT4fRpcResult;  // dl:ok default-parameter@7a46 -- REVIEWED 2026-12-06 DTEST4F: the default mirrors TDLProcess.Run (a test helper: every twin passes the same timeout; no shipped caller to recompile)
    /// <summary>retired lsp_stdio_helpers.ps1 PosParams: {"textDocument":{"uri":..},"position":{"line":..,"character":..}}.</summary>
    /// <param name="pUri">Document URI.</param>
    /// <param name="pLine">0-based line.</param>
    /// <param name="pCol">0-based character.</param>
    /// <returns>The params JSON.</returns>
    class function PosParams(const pUri: string; pLine, pCol: Integer): string;
    /// <summary>A file URI the way .NET [Uri]::new(path).AbsoluteUri writes it: file:///C:/dir/name.pas, spaces as %20.</summary>
    /// <param name="pPath">An absolute Windows path.</param>
    /// <returns>The URI.</returns>
    class function FileUri(const pPath: string): string;
    /// <summary>A JSON string literal (quotes and escapes included).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The literal.</returns>
    class function JStr(const pText: string): string;
  end;

  /// <summary>A live child with piped stdin and stdout (stderr to a file): the runners' ProcessStartInfo sessions.</summary>
  /// <remarks>Free kills the child's job if it still runs and deletes the stderr file. Reads poll the pipe (PeekNamedPipe) until
  /// their own deadline; there is no reader thread.</remarks>
  TT4fPipe = class  // dl:ok high-response@66f2 -- REVIEWED 2026-12-06 DTEST4F: one class per OS resource (process + pipes + job); splitting it would scatter one handle lifecycle
  strict private
    FJob, FProc, FInW, FOutR: THandle;
    FErrPath: string;
    FBuf: TBytes;
    FEof: Boolean;
    FExitCode: Integer;
    FExited: Boolean;
    function Pump: Boolean;
    function TakeBytes(pCount: Integer): TBytes;
    function IndexOfBytes(const pNeedle: TBytes): Integer;
  public
    /// <summary>Starts pExe pArgs in pWorkDir with both stdio pipes open.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pWorkDir">Child cwd ('' = ours).</param>
    /// <exception cref="EOSError">Pipe, job or process creation failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWorkDir: string); overload;
    /// <summary>The same with pipes that hold more than the default of Windows (4 KB), for a test that sends very many requests: each hand-over between
    /// two processes waits for a processor, and on a full machine the hand-overs took longer than the work.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pWorkDir">Child cwd ('' = ours).</param>
    /// <param name="pBufferBytes">The size of each pipe's buffer; 0 = the default of Windows.</param>
    /// <exception cref="EOSError">Pipe, job or process creation failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWorkDir: string; pBufferBytes: Cardinal); overload;
    /// <summary>Kills the job (if still running), closes every handle, deletes the stderr file.</summary>
    destructor Destroy; override;
    /// <summary>Writes pText (UTF-8) to the child's stdin.</summary>
    /// <param name="pText">The bytes to send, as text.</param>
    /// <returns>False when the write failed (stdin closed / child gone) -- the runners' try { } catch { }.</returns>
    function Send(const pText: string): Boolean;
    /// <summary>Send(pText + CRLF): StreamWriter.WriteLine.</summary>
    /// <param name="pText">The line.</param>
    /// <returns>False when the write failed.</returns>
    function SendLine(const pText: string): Boolean;
    /// <summary>Closes our end of the child's stdin (EOF for the child).</summary>
    procedure CloseStdIn;
    /// <summary>Closes our end of the child's stdout: every later child write hits a broken pipe.</summary>
    procedure CloseStdOut;
    /// <summary>The next LSP frame as a JSON object (nil on timeout, EOF or a frame that is not a JSON object).</summary>
    /// <param name="pTimeoutMs">How long to wait.</param>
    /// <returns>A new object; the caller frees it.</returns>
    function ReadFrame(pTimeoutMs: Cardinal): TJSONObject;
    /// <summary>The next stdout line (CR/LF stripped).</summary>
    /// <param name="pTimeoutMs">How long to wait.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>False on timeout or EOF without a full line.</returns>
    function ReadLine(pTimeoutMs: Cardinal; out pLine: string): Boolean;
    /// <summary>Everything still unread until stdout reaches EOF or the deadline.</summary>
    /// <param name="pTimeoutMs">How long to wait.</param>
    /// <returns>The text (UTF-8 decoded).</returns>
    function ReadToEnd(pTimeoutMs: Cardinal): string;
    /// <summary>Waits for the child to exit.</summary>
    /// <param name="pTimeoutMs">How long to wait.</param>
    /// <returns>True when it exited in time (ExitCode is then valid).</returns>
    function WaitExit(pTimeoutMs: Cardinal): Boolean;
    /// <summary>Terminates the job (child + descendants) now.</summary>
    procedure Kill;
    /// <summary>The child's stderr so far (read from its file).</summary>
    /// <returns>The text.</returns>
    function StdErr: string;
    /// <summary>The exit code once WaitExit returned True; -1 before.</summary>
    property ExitCode: Integer read FExitCode;
    /// <summary>True once the child was seen to exit.</summary>
    property Exited: Boolean read FExited;
  end;

  /// <summary>Scratch copies of index DBs, and the guard that keeps real ones away from an engine.</summary>
  TT4fDb = class
  public
    /// <summary>True when pPath is a real index DB location: under C:\Projects and inside a _D-RAG folder, or under C:\Projects\.drag-lint.</summary>
    /// <param name="pPath">A path.</param>
    /// <returns>True for a real index DB path.</returns>
    class function IsReal(const pPath: string): Boolean;
    /// <summary>Raises when pDb is a real index DB; else returns it unchanged. Call it on every --db a twin passes.</summary>
    /// <param name="pDb">The DB path.</param>
    /// <returns>pDb.</returns>
    /// <exception cref="EArgumentException">pDb is a real index DB.</exception>
    class function Guard(const pDb: string): string;
    /// <summary>Copies pSource (and its -wal when present) into pDestDir, one copy at a time per Windows session (named mutex).</summary>
    /// <param name="pSource">The DB to copy; only READ (opened shared, never by an engine).</param>
    /// <param name="pDestDir">A scratch folder of the caller (a TC4Fx / TDLTemp test dir); created when missing (1.68.3: a fresh P('realcopy') made the copy raise "path not found"); it owns and deletes the copy.</param>
    /// <returns>The path of the copy, or '' when pSource does not exist (the runners' SKIP).</returns>
    /// <exception cref="EInOutError">The destination is a real index location or the disk has less free space than 2x the source + 1 GB.</exception>
    class function ScratchCopy(const pSource, pDestDir: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.Diagnostics,
  DLT.WorkDir;

const
  HDR = 'Content-Length:';
  CH_CR = 13;
  CH_LF = 10;
  DEC_BASE = 10;
  BLANK_LINE_LEN = 4;  { CR LF CR LF }
  PIPE_POLL_MS = 5;
  COPY_MUTEX = 'Local\DLTester-T4f-DbCopy';
  COPY_WAIT_MS = 1_800_000;  { 30 min: another twin's copy of the 3.3 GB library DB }
  ONE_GB = Int64(1) shl 30;
  KILL_WAIT_MS = 10000;
  JOB_KILL_ON_CLOSE = $00002000;
  JOB_EXT_LIMIT_CLASS = 9;
  REAL_ROOT = 'C:\Projects\';  // dl:ok hardcoded-absolute-path@7af1 -- REVIEWED 2026-12-06 DTEST4F: a real index path the guard must recognise or refuse; the path is never opened or written
  REAL_LIB = 'C:\Projects\.drag-lint\';  // dl:ok hardcoded-absolute-path@aadd -- REVIEWED 2026-12-06 DTEST4F: a real index path the guard must recognise or refuse; the path is never opened or written

type
  TIoCnt = record
    R1, R2, R3, R4, R5, R6: UInt64;
  end;
  TJobBasic = record
    PerProcessUserTimeLimit, PerJobUserTimeLimit: Int64;
    LimitFlags: DWORD;
    MinimumWorkingSetSize, MaximumWorkingSetSize: NativeUInt;
    ActiveProcessLimit: DWORD;
    Affinity: NativeUInt;
    PriorityClass, SchedulingClass: DWORD;
  end;
  TJobExt = record
    Basic: TJobBasic;
    Io: TIoCnt;
    ProcessMemoryLimit, JobMemoryLimit, PeakProcessMemoryUsed, PeakJobMemoryUsed: NativeUInt;
  end;

function CreateJobObjectW(lpJobAttributes: PSecurityAttributes; lpName: PWideChar): THandle; stdcall; external kernel32;
function SetInformationJobObject(hJob: THandle; JobObjectInfoClass: Integer; lpJobObjectInfo: Pointer;
  cbJobObjectInfoLength: DWORD): BOOL; stdcall; external kernel32;
function AssignProcessToJobObject(hJob, hProcess: THandle): BOOL; stdcall; external kernel32;
function TerminateJobObject(hJob: THandle; uExitCode: UINT): BOOL; stdcall; external kernel32;

{ TT4fLspReq }

class function TT4fLspReq.Req(const pMethod, pParamsJson: string): TT4fLspReq;
begin
  Result.Method:= pMethod;
  Result.ParamsJson:= pParamsJson;
  Result.Notify:= False;
end;

class function TT4fLspReq.Note(const pMethod, pParamsJson: string): TT4fLspReq;
begin
  Result:= Req(pMethod, pParamsJson);
  Result.Notify:= True;
end;

{ TT4fRpcResult }

constructor TT4fRpcResult.Create;
begin
  inherited Create;
  FMessages:= TObjectList<TJSONObject>.Create(True);
end;

destructor TT4fRpcResult.Destroy;
begin
  FMessages.Free;
  inherited;
end;

procedure TT4fRpcResult.Add(pMsg: TJSONObject);
begin
  if pMsg <> nil then FMessages.Add(pMsg);
end;

function TT4fRpcResult.Messages: TArray<TJSONObject>;
begin
  Result:= FMessages.ToArray;
end;

function TT4fRpcResult.Response(pId: Integer): TJSONObject;
begin
  Result:= nil;
  for var M: TJSONObject in FMessages do
  begin
    var Id: TJSONValue:= M.GetValue('id');
    if (Id is TJSONNumber) and (TJSONNumber(Id).AsInt = pId) and
      ((M.GetValue('result') <> nil) or (M.GetValue('error') <> nil)) then
      Result:= M;
  end;
end;

function TT4fRpcResult.ResultOf(pId: Integer): TJSONValue;
begin
  var R: TJSONObject:= Response(pId);
  Result:= if R = nil then nil else R.GetValue('result');
end;

function TT4fRpcResult.ErrorOf(pId: Integer): TJSONObject;
begin
  Result:= nil;
  var R: TJSONObject:= Response(pId);
  if R <> nil then
  begin
    var E: TJSONValue:= R.GetValue('error');
    if E is TJSONObject then Result:= TJSONObject(E);
  end;
end;

function TT4fRpcResult.IsNullResult(pId: Integer): Boolean;
begin
  Result:= ResultOf(pId) is TJSONNull;
end;

function TT4fRpcResult.Notifications(const pMethod: string): TArray<TJSONObject>;
begin
  var L: TList<TJSONObject>:= TList<TJSONObject>.Create;
  try
    for var M: TJSONObject in FMessages do
      if (M.GetValue('id') = nil) and (M.GetValue<string>('method', '') = pMethod) then L.Add(M);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function TT4fRpcResult.ReplyCount: Integer;
begin
  Result:= 0;
  for var M: TJSONObject in FMessages do
    if (M.GetValue('id') <> nil) and ((M.GetValue('result') <> nil) or (M.GetValue('error') <> nil)) then Inc(Result);
end;

{ TT4fRpc }

class function TT4fRpc.Frame(const pJson: string): string;
begin
  Result:= Format('%s %d'#13#10#13#10'%s', [HDR, TEncoding.UTF8.GetByteCount(pJson), pJson]);
end;

class function TT4fRpc.Msg(pId: Integer; const pMethod, pParamsJson: string): string;
begin
  var P: string:= if pParamsJson = '' then '{}' else pParamsJson;
  Result:= if pId > 0 then
    Format('{"jsonrpc":"2.0","id":%d,"method":%s,"params":%s}', [pId, JStr(pMethod), P])
  else
    Format('{"jsonrpc":"2.0","method":%s,"params":%s}', [JStr(pMethod), P]);
end;


function ParseObject(const pText: string): TJSONObject;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  if V is TJSONObject then Exit(TJSONObject(V));
  V.Free;
  Result:= nil;
end;

class procedure TT4fRpc.ParseFramed(const pRaw: string; pInto: TT4fRpcResult);
begin
  var B: TBytes:= TEncoding.UTF8.GetBytes(pRaw);
  var HdrB: TBytes:= TEncoding.ASCII.GetBytes(HDR);
  var I: Integer:= 0;
  while I < Length(B) do
  begin
    { find the next header }
    var H: Integer:= -1;
    for var J: Integer:= I to Length(B) - Length(HdrB) do
      if CompareMem(@B[J], @HdrB[0], Length(HdrB)) then
      begin
        H:= J;
        Break;
      end;
    if H < 0 then Exit;
    var K: Integer:= H + Length(HdrB);
    var N: Integer:= 0;
    while (K < Length(B)) and (B[K] = Ord(' ')) do Inc(K);
    while (K < Length(B)) and (B[K] >= Ord('0')) and (B[K] <= Ord('9')) do
    begin
      N:= N * DEC_BASE + B[K] - Ord('0');
      Inc(K);
    end;
    { the blank line that ends the header block }
    var Body: Integer:= -1;
    for var J: Integer:= K to Length(B) - BLANK_LINE_LEN do
      if (B[J] = CH_CR) and (B[J + 1] = CH_LF) and (B[J + 2] = CH_CR) and (B[J + 3] = CH_LF) then
      begin
        Body:= J + BLANK_LINE_LEN;
        Break;
      end;
    if Body < 0 then Exit;
    if Body + N > Length(B) then N:= Length(B) - Body;
    pInto.Add(ParseObject(TEncoding.UTF8.GetString(B, Body, N)));
    I:= Body + N;
  end;
end;

class procedure TT4fRpc.ParseLines(const pRaw: string; pInto: TT4fRpcResult);
begin
  for var L: string in pRaw.Split([#10]) do
  begin
    var T: string:= L.Trim;
    if T.StartsWith('{') then pInto.Add(ParseObject(T));
  end;
end;

class function TT4fRpc.RunText(const pExe: string; const pArgs: array of string; const pStdIn, pWorkDir: string;
  pTimeoutMs: Cardinal): TDLProcResult;
begin
  var InF: string:= TPath.Combine(if pWorkDir = '' then TDLWorkDir.Root else pWorkDir,
    Format('t4f-stdin-%d-%s.txt', [GetCurrentProcessId, TDLWorkDir.UniqueTag]));
  TFile.WriteAllBytes(InF, TEncoding.UTF8.GetBytes(pStdIn));
  try
    Result:= TDLProcess.RunStdIn(pExe, pArgs, InF, pWorkDir, pTimeoutMs);
  finally
    System.SysUtils.DeleteFile(InF);
  end;
end;

class function TT4fRpc.Script(const pExe: string; const pArgs: array of string; const pStdIn, pWorkDir: string; pFramed: Boolean;  // dl:ok boolean-flag-parameter@fd14 -- REVIEWED 2026-12-06 DTEST4F: a private two-way switch between the two stdio wire formats; both callers name the format
  pTimeoutMs: Cardinal): TT4fRpcResult;
begin
  Result:= TT4fRpcResult.Create;
  try
    Result.Proc:= RunText(pExe, pArgs, pStdIn, pWorkDir, pTimeoutMs);
    if pFramed then ParseFramed(Result.Proc.StdOut, Result) else ParseLines(Result.Proc.StdOut, Result);
  except
    Result.Free;
    raise;
  end;
end;

function JoinArgs(const pHead, pTail: array of string): TArray<string>;
begin
  SetLength(Result, Length(pHead) + Length(pTail));
  for var I: Integer:= 0 to High(pHead) do Result[I]:= pHead[I];
  for var I: Integer:= 0 to High(pTail) do Result[Length(pHead) + I]:= pTail[I];
end;

class function TT4fRpc.LspSession(const pExe, pWorkDir, pDb: string; const pReqs: array of TT4fLspReq; const pExtra: array of string;
  pTimeoutMs: Cardinal): TT4fRpcResult;
begin
  TT4fDb.Guard(pDb);
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    SB.Append(Frame(Msg(T4F_LSP_ID_INIT, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')));
    SB.Append(Frame(Msg(0, 'initialized', '{}')));
    var Id: Integer:= T4F_LSP_ID_FIRST - 1;
    for var Q: TT4fLspReq in pReqs do
      if Q.Notify then SB.Append(Frame(Msg(0, Q.Method, Q.ParamsJson)))
      else
      begin
        Inc(Id);
        SB.Append(Frame(Msg(Id, Q.Method, Q.ParamsJson)));
      end;
    SB.Append(Frame(Msg(T4F_LSP_ID_SHUTDOWN, 'shutdown', '{}')));
    Result:= Script(pExe, JoinArgs(['lsp', '--db', pDb], pExtra), SB.ToString, pWorkDir, True, pTimeoutMs);
  finally
    SB.Free;
  end;
end;

class function TT4fRpc.McpSession(const pExe, pWorkDir, pDb: string; const pLines: array of string; const pExtra: array of string;
  pTimeoutMs: Cardinal): TT4fRpcResult;
begin
  TT4fDb.Guard(pDb);
  var S: string:= '';
  for var L: string in pLines do S:= S + L + #13#10;
  Result:= Script(pExe, JoinArgs(['serve', '--db', pDb], pExtra), S, pWorkDir, False, pTimeoutMs);
end;

class function TT4fRpc.PosParams(const pUri: string; pLine, pCol: Integer): string;
begin
  Result:= Format('{"textDocument":{"uri":%s},"position":{"line":%d,"character":%d}}', [JStr(pUri), pLine, pCol]);
end;

class function TT4fRpc.FileUri(const pPath: string): string;
begin
  Result:= 'file:///' + TPath.GetFullPath(pPath).Replace('\', '/').Replace(' ', '%20');
end;

class function TT4fRpc.JStr(const pText: string): string;
begin
  var S: TJSONString:= TJSONString.Create(pText);
  try
    Result:= S.ToJSON;
  finally
    S.Free;
  end;
end;

{ TT4fPipe }

function MakePipe(out pRead, pWrite: THandle; pBufferBytes: Cardinal; pChildReads: Boolean): Boolean;  // dl:ok boolean-flag-parameter@7f86 -- REVIEWED 2026-12-07 TWINLINT: a private two-way switch between the two stdio wire formats; both callers name the format
var
  Sa: TSecurityAttributes;
begin
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  Result:= CreatePipe(pRead, pWrite, @Sa, pBufferBytes);
  if Result then
    { our end must not leak into the child }
    if pChildReads then SetHandleInformation(pWrite, HANDLE_FLAG_INHERIT, 0)
    else SetHandleInformation(pRead, HANDLE_FLAG_INHERIT, 0);
end;

{ Reads whatever the pipe holds now; False when nothing was read. }
function TT4fPipe.Pump: Boolean;
var
  Avail, Got: DWORD;
begin
  Result:= False;
  if FEof or (FOutR = 0) then Exit;
  if not PeekNamedPipe(FOutR, nil, 0, nil, @Avail, nil) then
  begin
    FEof:= True;  { broken pipe: the child closed stdout / exited }
    Exit;
  end;
  if Avail = 0 then Exit;
  var Old: Integer:= Length(FBuf);  // dl:ok index-possibly-out-of-range@f610 -- REVIEWED 2026-12-07 TWINLINT: FBuf was grown by Avail (> 0, checked above) right before, so FBuf[Old] is the first new byte
  SetLength(FBuf, Old + Integer(Avail));
  if not ReadFile(FOutR, FBuf[Old], Avail, Got, nil) then Got:= 0;
  SetLength(FBuf, Old + Integer(Got));
  Result:= Got > 0;
end;

function TT4fPipe.TakeBytes(pCount: Integer): TBytes;
begin
  Result:= Copy(FBuf, 0, pCount);
  FBuf:= Copy(FBuf, pCount, Length(FBuf) - pCount);
end;

function TT4fPipe.IndexOfBytes(const pNeedle: TBytes): Integer;
begin
  for var J: Integer:= 0 to Length(FBuf) - Length(pNeedle) do
    if CompareMem(@FBuf[J], @pNeedle[0], Length(pNeedle)) then Exit(J);
  Result:= -1;
end;

constructor TT4fPipe.Create(const pExe: string; const pArgs: array of string; const pWorkDir: string);
begin
  Create(pExe, pArgs, pWorkDir, 0);
end;

constructor TT4fPipe.Create(const pExe: string; const pArgs: array of string; const pWorkDir: string; pBufferBytes: Cardinal);
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
  Limit: TJobExt;
  InR, OutW, HErr: THandle;
  Sa: TSecurityAttributes;
begin
  inherited Create;
  FExitCode:= -1;
  FJob:= CreateJobObjectW(nil, nil);
  if FJob = 0 then RaiseLastOSError;
  Limit:= Default(TJobExt);
  Limit.Basic.LimitFlags:= JOB_KILL_ON_CLOSE;
  if not SetInformationJobObject(FJob, JOB_EXT_LIMIT_CLASS, @Limit, SizeOf(Limit)) then RaiseLastOSError;
  if not MakePipe(InR, FInW, pBufferBytes, True) then RaiseLastOSError;
  if not MakePipe(FOutR, OutW, pBufferBytes, False) then RaiseLastOSError;
  FErrPath:= TPath.Combine(TDLWorkDir.Root, Format('t4f-pipe-%d-%s.err', [GetCurrentProcessId, TDLWorkDir.UniqueTag]));
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  HErr:= CreateFile(PChar(FErrPath), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, CREATE_ALWAYS, 0, 0);
  if HErr = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    var CmdLine: string:= TDLProcess.QuoteArg(pExe);
    for var A: string in pArgs do CmdLine:= CmdLine + ' ' + TDLProcess.QuoteArg(A);
    UniqueString(CmdLine);
    Si:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= InR;
    Si.hStdOutput:= OutW;
    Si.hStdError:= HErr;
    if not CreateProcess(PChar(pExe), PChar(CmdLine), nil, nil, True, CREATE_SUSPENDED or CREATE_NO_WINDOW, nil,
      if pWorkDir = '' then nil else PChar(pWorkDir), Si, Pi) then RaiseLastOSError;
    TDLProcess.NoteSpawn;  { book the child for the P4 evidence (results.tsv engine_spawns) }
    FProc:= Pi.hProcess;
    AssignProcessToJobObject(FJob, Pi.hProcess);
    ResumeThread(Pi.hThread);
    CloseHandle(Pi.hThread);
  finally
    { the child holds its own copies now }
    CloseHandle(InR);
    CloseHandle(OutW);
    CloseHandle(HErr);
  end;
end;

destructor TT4fPipe.Destroy;
begin
  if (FProc <> 0) and not FExited then Kill;
  CloseStdIn;
  CloseStdOut;
  if FProc <> 0 then CloseHandle(FProc);
  if FJob <> 0 then CloseHandle(FJob);
  if FErrPath <> '' then System.SysUtils.DeleteFile(FErrPath);
  inherited;
end;

function TT4fPipe.Send(const pText: string): Boolean;
var
  Written: DWORD;
begin
  if FInW = 0 then Exit(False);
  var B: TBytes:= TEncoding.UTF8.GetBytes(pText);
  Result:= (Length(B) = 0) or (WriteFile(FInW, B[0], Length(B), Written, nil) and (Integer(Written) = Length(B)));
end;

function TT4fPipe.SendLine(const pText: string): Boolean;
begin
  Result:= Send(pText + #13#10);
end;

procedure TT4fPipe.CloseStdIn;
begin
  if FInW <> 0 then CloseHandle(FInW);
  FInW:= 0;
end;

procedure TT4fPipe.CloseStdOut;
begin
  if FOutR <> 0 then CloseHandle(FOutR);
  FOutR:= 0;
  FEof:= True;
end;

function TT4fPipe.ReadFrame(pTimeoutMs: Cardinal): TJSONObject;
begin
  Result:= nil;
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var Sep: TBytes:= TBytes.Create(CH_CR, CH_LF, CH_CR, CH_LF);
  repeat
    var E: Integer:= IndexOfBytes(Sep);
    if E >= 0 then
    begin
      var Head: string:= TEncoding.ASCII.GetString(FBuf, 0, E);
      var P: Integer:= Head.IndexOf(HDR);
      var N: Integer:= if P < 0 then 0 else StrToIntDef(Head.Substring(P + Length(HDR)).Split([#13])[0].Trim, 0);
      if Length(FBuf) >= E + BLANK_LINE_LEN + N then
      begin
        TakeBytes(E + BLANK_LINE_LEN);
        Exit(ParseObject(TEncoding.UTF8.GetString(TakeBytes(N))));
      end;
    end;
    if not Pump then
    begin
      if FEof then Exit;
      Sleep(PIPE_POLL_MS);
    end;
  until Sw.ElapsedMilliseconds >= pTimeoutMs;
end;

function TT4fPipe.ReadLine(pTimeoutMs: Cardinal; out pLine: string): Boolean;
begin
  pLine:= '';
  var Sw: TStopwatch:= TStopwatch.StartNew;
  repeat
    for var J: Integer:= 0 to High(FBuf) do
      if FBuf[J] = CH_LF then
      begin
        pLine:= TEncoding.UTF8.GetString(TakeBytes(J + 1)).TrimRight([#13, #10]);
        Exit(True);
      end;
    if not Pump then
    begin
      if FEof then Exit(False);
      Sleep(PIPE_POLL_MS);
    end;
  until Sw.ElapsedMilliseconds >= pTimeoutMs;
  Result:= False;
end;

function TT4fPipe.ReadToEnd(pTimeoutMs: Cardinal): string;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while not FEof and (Sw.ElapsedMilliseconds < pTimeoutMs) do
    if not Pump then Sleep(PIPE_POLL_MS);
  Result:= TEncoding.UTF8.GetString(TakeBytes(Length(FBuf)));
end;

function TT4fPipe.WaitExit(pTimeoutMs: Cardinal): Boolean;
var
  Code: DWORD;
begin
  if FExited then Exit(True);
  Result:= WaitForSingleObject(FProc, pTimeoutMs) = WAIT_OBJECT_0;
  if Result then
  begin
    FExited:= True;
    if GetExitCodeProcess(FProc, Code) then FExitCode:= Integer(Code);
  end;
end;

procedure TT4fPipe.Kill;
begin
  if FJob <> 0 then TerminateJobObject(FJob, Cardinal(-1));
  if FProc <> 0 then WaitForSingleObject(FProc, KILL_WAIT_MS);
end;

function TT4fPipe.StdErr: string;
begin
  Result:= if TFile.Exists(FErrPath) then TDLWorkDir.ReadShared(FErrPath) else '';
end;

{ TT4fDb }

class function TT4fDb.IsReal(const pPath: string): Boolean;
begin
  var F: string:= TPath.GetFullPath(pPath);
  Result:= F.StartsWith(REAL_LIB, True) or (F.StartsWith(REAL_ROOT, True) and F.ToUpper.Contains('\_D-RAG\'));
end;

class function TT4fDb.Guard(const pDb: string): string;
begin
  if IsReal(pDb) then raise EArgumentException.CreateFmt('DTEST4F guard: refusing a real index DB: %s', [pDb]);
  Result:= pDb;
end;

class function TT4fDb.ScratchCopy(const pSource, pDestDir: string): string;
var
  FreeAvail, Total, FreeAll: Int64;
begin
  if not TFile.Exists(pSource) then Exit('');
  Result:= TPath.Combine(pDestDir, TPath.GetFileName(pSource));
  if IsReal(Result) then raise EInOutError.CreateFmt('DTEST4F: scratch copy target is a real index location: %s', [Result]);
  TDirectory.CreateDirectory(pDestDir);
  var Size: Int64:= TFile.GetSize(pSource);
  if GetDiskFreeSpaceEx(PChar(IncludeTrailingPathDelimiter(pDestDir)), FreeAvail, Total, @FreeAll) and
    (FreeAvail < 2 * Size + ONE_GB) then
    raise EInOutError.CreateFmt('DTEST4F: not enough free disk for a copy of %s (%d bytes)', [pSource, Size]);
  var M: THandle:= CreateMutex(nil, False, COPY_MUTEX);
  if M = 0 then RaiseLastOSError;
  try
    if WaitForSingleObject(M, COPY_WAIT_MS) = WAIT_TIMEOUT then
      raise EInOutError.Create('DTEST4F: timed out waiting for another DB copy');
    try
      TFile.Copy(pSource, Result, True);
      if TFile.Exists(pSource + '-wal') then TFile.Copy(pSource + '-wal', Result + '-wal', True);
    finally
      if not ReleaseMutex(M) then RaiseLastOSError;
    end;
  finally
    CloseHandle(M);
  end;
end;

end.
