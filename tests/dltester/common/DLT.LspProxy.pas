unit DLT.LspProxy;

/// <summary>Reusable `lsp --proxy` session kit (1.70 PROXYTWINS): spawns a child (the engine's `lsp --proxy`, plain `lsp`, or the
/// stub server itself) with piped stdio and a per-call environment, DRAINS stdout and stderr continuously on two reader threads, writes
/// framed JSON-RPC input in the runners' order (all at once, after a reply id, after a gap), and splits / compares the reply stream the way
/// the run_lsp_proxy_*.ps1 runners did (Split-Frames, Strip-Notices, Same, ReplyOf, the stub's request log).</summary>
/// <remarks>Why reader threads: a child whose stdout pipe is full blocks in WriteFile, and a proxy blocked there stops reading stdin too
/// (TESTCONVA saw the server stall), so a test that writes a large input before it reads would deadlock. Both pipes are read the whole
/// time the child runs. Every child runs inside a kill-on-close Job Object: a timeout or Free terminates the child and every descendant
/// (the stub DelphiLSP stand-in included), never a process of another test. Not thread-safe: one session per thread.</remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.JSON,
  System.Generics.Collections;

const
  /// <summary>The runners' default WaitForExit limit of a merge session.</summary>
  DLP_EXIT_MS = 60000;
  /// <summary>How long a session waits for the reply its next write depends on.</summary>
  DLP_REPLY_MS = 30000;

type
  /// <summary>What one finished session produced.</summary>
  TDLProxyRun = record
    /// <summary>Raw stdout bytes.</summary>
    Out: TBytes;
    /// <summary>Raw stderr bytes.</summary>
    Err: TBytes;
    /// <summary>Exit code; -999 when the session was killed on its timeout (the runners' value).</summary>
    Code: Integer;
    /// <summary>stdout decoded as UTF-8.</summary>
    /// <returns>The text.</returns>
    function OutText: string;
    /// <summary>stderr decoded as UTF-8.</summary>
    /// <returns>The text.</returns>
    function ErrText: string;
  end;

  /// <summary>One LSP frame cut out of a byte stream.</summary>
  TDLProxyFrame = record
    /// <summary>The Content-Length the header declared.</summary>
    Declared: Integer;
    /// <summary>The body bytes actually present (less than Declared when the stream ended early).</summary>
    Actual: Integer;
    /// <summary>The body, UTF-8 decoded.</summary>
    Body: string;
  end;

  /// <summary>A live child with piped stdin / stdout / stderr, both outputs drained continuously.</summary>
  TDLProxySession = class  // dl:ok high-response@7129 -- REVIEWED 2026-12-18 PROXYTWINS:
  strict private
    FJob, FProc, FInW: THandle;
    FOutR, FErrR: THandle;
    FOut, FErr: TBytesStream;
    FLock: TCriticalSection;
    FReaders: TObjectList<TThread>;
    FExitCode: Integer;
    FExited: Boolean;
    function Snapshot(pStream: TBytesStream): TBytes;
  public
    /// <summary>Starts pExe pArgs in pWorkDir with the environment of this process, minus the stub / merge test variables, plus pEnv.</summary>
    /// <param name="pExe">The program.</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pWorkDir">Child cwd ('' = ours).</param>
    /// <param name="pEnv">NAME=VALUE pairs to set for the child only.</param>
    /// <exception cref="EOSError">Pipe, job or process creation failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWorkDir: string; const pEnv: array of string);
    /// <summary>Kills the job when the child still runs, joins the readers, closes every handle.</summary>
    destructor Destroy; override;
    /// <summary>Writes pBytes to the child's stdin.</summary>
    /// <param name="pBytes">The bytes.</param>
    /// <returns>False when the write failed (stdin closed, child gone): the runners' try { } catch { }.</returns>
    function Write(const pBytes: TBytes): Boolean;
    /// <summary>Closes our end of stdin (EOF for the child).</summary>
    procedure CloseStdIn;
    /// <summary>Waits until stdout holds a frame whose "id" is pId (the runners' regex), the child exits or the deadline passes.</summary>
    /// <param name="pId">The id.</param>
    /// <param name="pTimeoutMs">How long to wait.</param>
    /// <returns>True when the reply was seen.</returns>
    function WaitReply(pId: Integer; pTimeoutMs: Cardinal): Boolean;
    /// <summary>Waits for the child to exit.</summary>
    /// <param name="pTimeoutMs">How long to wait.</param>
    /// <returns>True when it exited in time (ExitCode is then valid).</returns>
    function WaitExit(pTimeoutMs: Cardinal): Boolean;
    /// <summary>Terminates the job (child and every descendant) now.</summary>
    procedure Kill;
    /// <summary>The stdout bytes read so far.</summary>
    /// <returns>A copy.</returns>
    function OutBytes: TBytes;
    /// <summary>The stderr bytes read so far.</summary>
    /// <returns>A copy.</returns>
    function ErrBytes: TBytes;
    /// <summary>Closes stdin, waits pTimeoutMs for the exit (else kills the job), joins the readers and returns everything.</summary>
    /// <param name="pTimeoutMs">The exit deadline.</param>
    /// <returns>The run; Code -999 after a kill.</returns>
    function Finish(pTimeoutMs: Cardinal): TDLProxyRun;
    /// <summary>Process id of the child.</summary>
    /// <returns>The pid.</returns>
    function Pid: Cardinal;
    /// <summary>The exit code once WaitExit returned True; -1 before.</summary>
    property ExitCode: Integer read FExitCode;
  end;

  /// <summary>The runners' wire helpers: framing, splitting, comparing, invoking.</summary>
  TDLProxyWire = class  // dl:ok high-response@c183 -- REVIEWED 2026-12-18 PROXYTWINS:
  public
    /// <summary>One frame: [pExtraHeader] Content-Length: n CRLF CRLF body (the runners' Frame).</summary>
    /// <param name="pBody">The JSON body (UTF-8 on the wire).</param>
    /// <param name="pExtraHeader">A header line (with its CRLF) written BEFORE Content-Length, '' for none.</param>
    /// <returns>The bytes.</returns>
    class function Frame(const pBody: string; const pExtraHeader: string = ''): TBytes;
    /// <summary>Concatenates byte arrays.</summary>
    /// <param name="pParts">The parts in order.</param>
    /// <returns>One array.</returns>
    class function Cat(const pParts: array of TBytes): TBytes;
    /// <summary>Bytes as text, one char per byte (the runners' ASCII / Latin1 view; offsets stay byte offsets).</summary>
    /// <param name="pBytes">The bytes.</param>
    /// <returns>The text.</returns>
    class function Latin(const pBytes: TBytes): string;
    /// <summary>Text to bytes, one byte per char (inverse of Latin).</summary>
    /// <param name="pText">The text (chars below 256).</param>
    /// <returns>The bytes.</returns>
    class function Unlatin(const pText: string): TBytes;
    /// <summary>The runners' Split-Frames: every Content-Length frame, junk between frames skipped.</summary>
    /// <param name="pBytes">The stream.</param>
    /// <returns>The frames in order.</returns>
    class function Split(const pBytes: TBytes): TArray<TDLProxyFrame>;
    /// <summary>The runners' Strip-Notices: the stream without draglint/context and window/showMessage frames.</summary>
    /// <param name="pBytes">The stream.</param>
    /// <returns>The stream without those frames.</returns>
    class function StripNotices(const pBytes: TBytes): TBytes;
    /// <summary>The runners' Same: both streams non-empty and byte-identical once the notices are stripped.</summary>
    /// <param name="pA">One stream.</param>
    /// <param name="pB">The other.</param>
    /// <returns>True when the same.</returns>
    class function Same(const pA, pB: TBytes): Boolean;
    /// <summary>Byte equality (two empty arrays are equal).</summary>
    /// <param name="pA">One array.</param>
    /// <param name="pB">The other.</param>
    /// <returns>True when equal.</returns>
    class function BytesEqual(const pA, pB: TBytes): Boolean;
    /// <summary>The JSON objects of the replies to request pId: numeric id = pId and no "method" (and a "result" when pNeedResult).</summary>
    /// <param name="pBytes">The stream.</param>
    /// <param name="pId">The request id.</param>
    /// <param name="pNeedResult">Only replies that carry a result.</param>
    /// <param name="pKeep">Owns the parsed objects.</param>
    /// <param name="pFrames">The frames of the replies, in the same order.</param>
    /// <returns>The replies in stream order.</returns>
    class function Replies(const pBytes: TBytes; pId: Integer; pNeedResult: Boolean; pKeep: TObjectList<TJSONValue>;
      out pFrames: TArray<TDLProxyFrame>): TArray<TJSONObject>;
    /// <summary>The first reply to pId (Replies), nil when there is none.</summary>
    /// <param name="pBytes">The stream.</param>
    /// <param name="pId">The request id.</param>
    /// <param name="pNeedResult">Only a reply that carries a result.</param>
    /// <param name="pKeep">Owns the parsed object.</param>
    /// <param name="pFrame">Its frame.</param>
    /// <returns>The reply or nil.</returns>
    class function Reply(const pBytes: TBytes; pId: Integer; pNeedResult: Boolean; pKeep: TObjectList<TJSONValue>;
      out pFrame: TDLProxyFrame): TJSONObject;
    /// <summary>The runners' Invoke-Raw: writes pC1; when pC2 is not empty, waits for reply pAfterReplyId (when &gt; 0), sleeps pGapMs and
    /// writes pC2; closes stdin; waits pTimeoutMs for the exit (else kills the job, Code -999).</summary>
    /// <param name="pExe">The program.</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <param name="pEnv">NAME=VALUE pairs for the child.</param>
    /// <param name="pC1">The first write.</param>
    /// <param name="pC2">The second write ('' for none).</param>
    /// <param name="pGapMs">Pause before pC2.</param>
    /// <param name="pAfterReplyId">Reply to wait for before pC2 (0 = none).</param>
    /// <param name="pTimeoutMs">Exit deadline.</param>
    /// <returns>The run.</returns>
    class function Invoke(const pExe: string; const pArgs: array of string; const pWorkDir: string; const pEnv: array of string;
      const pC1: TBytes; const pC2: TBytes = nil; pGapMs: Integer = 0; pAfterReplyId: Integer = 0; pTimeoutMs: Cardinal = DLP_EXIT_MS): TDLProxyRun;
    /// <summary>The navigation runner's Invoke-Raw: writes each frame and, after a request ("id":n,"method"), waits for its reply.</summary>
    /// <param name="pExe">The program.</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <param name="pEnv">NAME=VALUE pairs for the child.</param>
    /// <param name="pFrames">The frames in order.</param>
    /// <returns>The run.</returns>
    class function InvokeSeq(const pExe: string; const pArgs: array of string; const pWorkDir: string; const pEnv: array of string;
      const pFrames: array of TBytes): TDLProxyRun;
    /// <summary>The methods (first column) of a stub request log, in order; empty when the file is missing.</summary>
    /// <param name="pLog">The DRAGLINT_STUB_LOG file.</param>
    /// <returns>The methods.</returns>
    class function LogMethods(const pLog: string): TArray<string>;
    /// <summary>How many lines of the stub log name pMethod.</summary>
    /// <param name="pLog">The log file.</param>
    /// <param name="pMethod">The method.</param>
    /// <returns>The count (0 when the file is missing).</returns>
    class function LogCount(const pLog, pMethod: string): Integer;
    /// <summary>The stub server tests\autotest\fixtures\lspproxy\LspStubServer.dpr, built ONCE per tester run with the runners' dcc64 line
    /// into a run-scoped scratch folder.</summary>
    /// <returns>The exe path, '' when the build failed.</returns>
    class function StubExe: string;
    /// <summary>A file:/// URI of a Windows path (the runners' Uri).</summary>
    /// <param name="pPath">The path.</param>
    /// <returns>The URI.</returns>
    class function Uri(const pPath: string): string;
    /// <summary>A JSON string literal (ConvertTo-Json of a string).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The quoted, escaped literal.</returns>
    class function JStr(const pText: string): string;
    /// <summary>Writes a stub script (TSV method, delay, result) as ASCII with CRLF line ends.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pLines">One element per line: method #9 delay #9 result.</param>
    class procedure WriteScript(const pPath: string; const pLines: array of string);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  JOB_KILL_ON_CLOSE = $00002000;
  JOB_EXT_LIMIT_CLASS = 9;
  READ_CHUNK = 65536;
  JOIN_MS = 5000;
  POLL_MS = 50;
  KILLED_CODE = -999;
  FRAME_RX = '(?is)Content-Length:\s*(\d+)[^\r]*\r\n(?:[^\r]*\r\n)*?\r\n';
  NOTICE_RX = '"method"\s*:\s*"(draglint/context|window/showMessage)"';
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-18 PROXYTWINS:
  CLEARED: array[0..6] of string = ('DRAGLINT_STUB_PUBLISH_FILE', 'DRAGLINT_STUB_SCRIPT', 'DRAGLINT_STUB_LOG', 'DRAGLINT_STUB_LINGER',
    'DRAGLINT_MERGE_TEST_EMPTY_REPLACEMENT', 'DRAGLINT_MERGE_TEST_HOVER_AFTER_REPLY', 'DRAGLINT_MERGE_TEST_ANSWER_INLINE');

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

  { Copies one pipe into a stream until EOF. }
  TDrain = class(TThread)
  strict private
    FPipe: THandle;
    FDest: TBytesStream;
    FLock: TCriticalSection;
    FError: string;
  protected
    procedure Execute; override;
  public
    constructor Create(pPipe: THandle; pDest: TBytesStream; pLock: TCriticalSection);
    property Error: string read FError;
  end;

var
  GStub: string;
  GStubTried: Boolean;

function CreateJobObjectW(lpJobAttributes: PSecurityAttributes; lpName: PWideChar): THandle; stdcall; external kernel32;
function SetInformationJobObject(hJob: THandle; JobObjectInfoClass: Integer; lpJobObjectInfo: Pointer;
  cbJobObjectInfoLength: DWORD): BOOL; stdcall; external kernel32;
function AssignProcessToJobObject(hJob, hProcess: THandle): BOOL; stdcall; external kernel32;
function TerminateJobObject(hJob: THandle; uExitCode: UINT): BOOL; stdcall; external kernel32;

{ An inheritable pipe whose PARENT end is not inherited. }
function MakePipe(out pRead, pWrite: THandle; pChildReads: Boolean): Boolean;
var
  Sa: TSecurityAttributes;
begin
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  Result:= CreatePipe(pRead, pWrite, @Sa, 0);
  if Result then
    if pChildReads then
      SetHandleInformation(pWrite, HANDLE_FLAG_INHERIT, 0)
    else
      SetHandleInformation(pRead, HANDLE_FLAG_INHERIT, 0);
end;

{ The environment block of this process without the CLEARED names, plus pEnv (NAME=VALUE). }
function EnvBlock(const pEnv: array of string): string;
begin
  var Vars: TStringList:= TStringList.Create;
  try
    var P: PChar:= GetEnvironmentStrings;
    try
      var Q: PChar:= P;
      while Q^ <> #0 do
      begin
        var S: string:= Q;
        Inc(Q, Length(S) + 1);
        var Name: string:= S.Substring(0, S.IndexOf('=', 1));
        var Drop: Boolean:= False;
        for var C: string in CLEARED do
          if SameText(Name, C) then
            Drop:= True;
        for var E: string in pEnv do
          if SameText(Name, E.Substring(0, E.IndexOf('='))) then
            Drop:= True;
        if not Drop then
          Vars.Add(S);
      end;
    finally
      FreeEnvironmentStrings(P);
    end;
    for var E: string in pEnv do
      Vars.Add(E);
    Result:= '';
    for var S: string in Vars do
      Result:= Result + S + #0;
    Result:= Result + #0;
  finally
    Vars.Free;
  end;
end;

{ TDrain }

constructor TDrain.Create(pPipe: THandle; pDest: TBytesStream; pLock: TCriticalSection);
begin
  FPipe:= pPipe;
  FDest:= pDest;
  FLock:= pLock;
  inherited Create(False);
end;

procedure TDrain.Execute;
var
  Buf: array[0..READ_CHUNK - 1] of Byte;
  Got: DWORD;
begin
  try
    while ReadFile(FPipe, Buf[0], READ_CHUNK, Got, nil) and (Got > 0) do
    begin
      FLock.Enter;
      try
        FDest.Seek(0, soEnd);
        FDest.WriteBuffer(Buf[0], Got);
      finally
        FLock.Leave;
      end;
    end;
  except  // dl:ok try-except-swallowed@2189 -- REVIEWED 2026-12-18 PROXYTWINS:
    on E: Exception do
      FError:= E.ClassName + ': ' + E.Message;  // the stream keeps what was read; the session's Finish still joins this thread
  end;
end;

{ TDLProxyRun }

function TDLProxyRun.OutText: string;
begin
  Result:= TEncoding.UTF8.GetString(Out);
end;

function TDLProxyRun.ErrText: string;
begin
  Result:= TEncoding.UTF8.GetString(Err);
end;

{ TDLProxySession }

constructor TDLProxySession.Create(const pExe: string; const pArgs: array of string; const pWorkDir: string; const pEnv: array of string);
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
  Limit: TJobExt;
  InR, OutW, ErrW: THandle;
begin
  inherited Create;
  FExitCode:= -1;
  FLock:= TCriticalSection.Create;
  FOut:= TBytesStream.Create;
  FErr:= TBytesStream.Create;
  FReaders:= TObjectList<TThread>.Create(True);
  FJob:= CreateJobObjectW(nil, nil);
  if FJob = 0 then
    RaiseLastOSError;
  Limit:= Default(TJobExt);
  Limit.Basic.LimitFlags:= JOB_KILL_ON_CLOSE;
  if not SetInformationJobObject(FJob, JOB_EXT_LIMIT_CLASS, @Limit, SizeOf(Limit)) then
    RaiseLastOSError;
  if not MakePipe(InR, FInW, True) then
    RaiseLastOSError;
  if not MakePipe(FOutR, OutW, False) then
    RaiseLastOSError;
  if not MakePipe(FErrR, ErrW, False) then
    RaiseLastOSError;
  try
    var CmdLine: string:= TDLProcess.QuoteArg(pExe);
    for var A: string in pArgs do
      CmdLine:= CmdLine + ' ' + TDLProcess.QuoteArg(A);
    UniqueString(CmdLine);
    var Env: string:= EnvBlock(pEnv);
    Si:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= InR;
    Si.hStdOutput:= OutW;
    Si.hStdError:= ErrW;
    if not CreateProcess(PChar(pExe), PChar(CmdLine), nil, nil, True, CREATE_SUSPENDED or CREATE_NO_WINDOW or CREATE_UNICODE_ENVIRONMENT,
      PChar(Env), (if pWorkDir = '' then nil else PChar(pWorkDir)), Si, Pi) then
      RaiseLastOSError;
    TDLProcess.NoteSpawn;
    FProc:= Pi.hProcess;
    AssignProcessToJobObject(FJob, Pi.hProcess);
    ResumeThread(Pi.hThread);
    CloseHandle(Pi.hThread);
  finally
    { the child holds its own copies now }
    CloseHandle(InR);
    CloseHandle(OutW);
    CloseHandle(ErrW);
  end;
  FReaders.Add(TDrain.Create(FOutR, FOut, FLock));
  FReaders.Add(TDrain.Create(FErrR, FErr, FLock));
end;

destructor TDLProxySession.Destroy;
begin
  if (FProc <> 0) and not FExited then
    Kill;
  CloseStdIn;
  if FJob <> 0 then
    TerminateJobObject(FJob, 1);  // a descendant that still holds an output pipe would keep a reader alive
  for var T: TThread in FReaders do
    T.WaitFor;
  FReaders.Free;
  if FOutR <> 0 then
    CloseHandle(FOutR);
  if FErrR <> 0 then
    CloseHandle(FErrR);
  if FProc <> 0 then
    CloseHandle(FProc);
  if FJob <> 0 then
    CloseHandle(FJob);
  FOut.Free;
  FErr.Free;
  FLock.Free;
  inherited;
end;

function TDLProxySession.Snapshot(pStream: TBytesStream): TBytes;
begin
  FLock.Enter;
  try
    Result:= Copy(pStream.Bytes, 0, pStream.Size);
  finally
    FLock.Leave;
  end;
end;

function TDLProxySession.Write(const pBytes: TBytes): Boolean;
var
  Written: DWORD;
begin
  if FInW = 0 then
    Exit(False);
  Result:= (Length(pBytes) = 0) or (WriteFile(FInW, pBytes[0], Length(pBytes), Written, nil) and (Integer(Written) = Length(pBytes)));
end;

procedure TDLProxySession.CloseStdIn;
begin
  if FInW <> 0 then
    CloseHandle(FInW);
  FInW:= 0;
end;

function TDLProxySession.WaitReply(pId: Integer; pTimeoutMs: Cardinal): Boolean;
begin
  var Rx: TRegEx:= TRegEx.Create('"id"\s*:\s*' + IntToStr(pId) + '\s*[,}]');
  var Deadline: UInt64:= GetTickCount64 + pTimeoutMs;
  repeat
    if Rx.IsMatch(TEncoding.UTF8.GetString(Snapshot(FOut))) then
      Exit(True);
    if WaitExit(0) then
      Exit(False);
    Sleep(POLL_MS);
  until GetTickCount64 >= Deadline;
  Result:= False;
end;

function TDLProxySession.WaitExit(pTimeoutMs: Cardinal): Boolean;
var
  Code: DWORD;
begin
  if FExited then
    Exit(True);
  Result:= WaitForSingleObject(FProc, pTimeoutMs) = WAIT_OBJECT_0;
  if Result then
  begin
    FExited:= True;
    if GetExitCodeProcess(FProc, Code) then
      FExitCode:= Integer(Code);
  end;
end;

procedure TDLProxySession.Kill;
begin
  TerminateJobObject(FJob, 1);
  WaitForSingleObject(FProc, JOIN_MS);
end;

function TDLProxySession.OutBytes: TBytes;
begin
  Result:= Snapshot(FOut);
end;

function TDLProxySession.ErrBytes: TBytes;
begin
  Result:= Snapshot(FErr);
end;

function TDLProxySession.Pid: Cardinal;
begin
  Result:= GetProcessId(FProc);
end;

function TDLProxySession.Finish(pTimeoutMs: Cardinal): TDLProxyRun;
begin
  CloseStdIn;
  var Done: Boolean:= WaitExit(pTimeoutMs);
  if not Done then
    Kill;
  { the runners' $outT.Wait(5000): give the readers the tail, then end whatever still holds a pipe }
  var Deadline: UInt64:= GetTickCount64 + JOIN_MS;
  while (GetTickCount64 < Deadline) and ((not FReaders[0].Finished) or (not FReaders[1].Finished)) do
    Sleep(POLL_MS);
  TerminateJobObject(FJob, 1);
  for var T: TThread in FReaders do
    T.WaitFor;
  Result.Out:= Snapshot(FOut);
  Result.Err:= Snapshot(FErr);
  for var T: TThread in FReaders do
    if TDrain(T).Error <> '' then  // a reader that died is reported, never a silently short stream
      Result.Err:= Result.Err + TEncoding.UTF8.GetBytes(sLineBreak + 'DLT.LspProxy reader: ' + TDrain(T).Error);
  Result.Code:= if Done then FExitCode else KILLED_CODE;
end;

{ TDLProxyWire }

class function TDLProxyWire.Frame(const pBody, pExtraHeader: string): TBytes;
begin
  var B: TBytes:= TEncoding.UTF8.GetBytes(pBody);
  Result:= Cat([TEncoding.ASCII.GetBytes(pExtraHeader + 'Content-Length: ' + IntToStr(Length(B)) + #13#10#13#10), B]);
end;

class function TDLProxyWire.Cat(const pParts: array of TBytes): TBytes;
begin
  Result:= nil;
  for var P: TBytes in pParts do
    Result:= Result + P;
end;

class function TDLProxyWire.Latin(const pBytes: TBytes): string;
begin
  SetLength(Result, Length(pBytes));
  for var I: Integer:= 0 to High(pBytes) do
    Result[I + 1]:= Char(pBytes[I]);
end;

class function TDLProxyWire.Unlatin(const pText: string): TBytes;
begin
  SetLength(Result, Length(pText));
  for var I: Integer:= 1 to Length(pText) do
    Result[I - 1]:= Byte(Ord(pText[I]));
end;

class function TDLProxyWire.Split(const pBytes: TBytes): TArray<TDLProxyFrame>;
begin
  Result:= nil;
  var S: string:= Latin(pBytes);
  var Rx: TRegEx:= TRegEx.Create(FRAME_RX);
  var Pos0: Integer:= 0;  { 0-based byte offset }
  while True do
  begin
    var M: TMatch:= Rx.Match(S.Substring(Pos0));
    if not M.Success then
      Break;
    var Start: Integer:= Pos0 + M.Index - 1 + M.Length;
    var F: TDLProxyFrame;
    F.Declared:= StrToInt(M.Groups[1].Value);
    F.Actual:= F.Declared;
    if Length(pBytes) - Start < F.Actual then
      F.Actual:= Length(pBytes) - Start;
    F.Body:= TEncoding.UTF8.GetString(pBytes, Start, F.Actual);
    Result:= Result + [F];
    Pos0:= Start + F.Actual;
  end;
end;

class function TDLProxyWire.StripNotices(const pBytes: TBytes): TBytes;
begin
  var S: string:= Latin(pBytes);
  var Rx: TRegEx:= TRegEx.Create('\A' + FRAME_RX.Substring(Length('(?is)')), [roIgnoreCase, roSingleLine]);
  var Notice: TRegEx:= TRegEx.Create(NOTICE_RX);
  var O: TStringBuilder:= TStringBuilder.Create;
  try
    var Pos0: Integer:= 0;
    while Pos0 < S.Length do
    begin
      var Rest: string:= S.Substring(Pos0);
      var M: TMatch:= Rx.Match(Rest);
      if not M.Success then
      begin
        O.Append(Rest);
        Break;
      end;
      var Stop: Integer:= Pos0 + M.Length + StrToInt(M.Groups[1].Value);
      if Stop > S.Length then
        Stop:= S.Length;
      var Fr: string:= S.Substring(Pos0, Stop - Pos0);
      if not Notice.IsMatch(Fr) then
        O.Append(Fr);
      Pos0:= Stop;
    end;
    Result:= Unlatin(O.ToString);
  finally
    O.Free;
  end;
end;

class function TDLProxyWire.BytesEqual(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

class function TDLProxyWire.Same(const pA, pB: TBytes): Boolean;
begin
  var A: TBytes:= StripNotices(pA);
  var B: TBytes:= StripNotices(pB);
  Result:= (Length(A) > 0) and BytesEqual(A, B);
end;

class function TDLProxyWire.Replies(const pBytes: TBytes; pId: Integer; pNeedResult: Boolean; pKeep: TObjectList<TJSONValue>;
  out pFrames: TArray<TDLProxyFrame>): TArray<TJSONObject>;
begin
  Result:= nil;
  pFrames:= nil;
  for var F: TDLProxyFrame in Split(pBytes) do
  begin
    var V: TJSONValue:= TJSONObject.ParseJSONValue(F.Body);
    if V = nil then
      Continue;
    pKeep.Add(V);
    if V is not TJSONObject then
      Continue;
    var O: TJSONObject:= TJSONObject(V);
    var IdV: TJSONValue:= O.GetValue('id');
    if not ((IdV is TJSONNumber) and (TJSONNumber(IdV).AsInt64 = pId)) then
      Continue;
    if O.GetValue('method') <> nil then
      Continue;
    if pNeedResult and (O.GetValue('result') = nil) then
      Continue;
    Result:= Result + [O];
    pFrames:= pFrames + [F];
  end;
end;

class function TDLProxyWire.Reply(const pBytes: TBytes; pId: Integer; pNeedResult: Boolean; pKeep: TObjectList<TJSONValue>;
  out pFrame: TDLProxyFrame): TJSONObject;
var
  Fs: TArray<TDLProxyFrame>;
begin
  var Rs: TArray<TJSONObject>:= Replies(pBytes, pId, pNeedResult, pKeep, Fs);
  pFrame:= Default(TDLProxyFrame);
  if Length(Rs) = 0 then
    Exit(nil);
  pFrame:= Fs[0];
  Result:= Rs[0];
end;

class function TDLProxyWire.Invoke(const pExe: string; const pArgs: array of string; const pWorkDir: string; const pEnv: array of string;  // dl:ok too-many-parameters@0981 -- REVIEWED 2026-12-18 PROXYTWINS:
  const pC1, pC2: TBytes; pGapMs, pAfterReplyId: Integer; pTimeoutMs: Cardinal): TDLProxyRun;
begin
  var S: TDLProxySession:= TDLProxySession.Create(pExe, pArgs, pWorkDir, pEnv);
  try
    if S.Write(pC1) and (Length(pC2) > 0) then
    begin
      if pAfterReplyId > 0 then
        S.WaitReply(pAfterReplyId, DLP_REPLY_MS);
      if pGapMs > 0 then
        Sleep(pGapMs);
      S.Write(pC2);
    end;
    Result:= S.Finish(pTimeoutMs);
  finally
    S.Free;
  end;
end;

class function TDLProxyWire.InvokeSeq(const pExe: string; const pArgs: array of string; const pWorkDir: string; const pEnv: array of string;
  const pFrames: array of TBytes): TDLProxyRun;
begin
  var Rx: TRegEx:= TRegEx.Create('"id":(\d+),"method"');
  var S: TDLProxySession:= TDLProxySession.Create(pExe, pArgs, pWorkDir, pEnv);
  try
    for var F: TBytes in pFrames do
    begin
      if not S.Write(F) then
        Break;
      var M: TMatch:= Rx.Match(TEncoding.UTF8.GetString(F));
      if M.Success then
        S.WaitReply(StrToInt(M.Groups[1].Value), DLP_REPLY_MS);
    end;
    Result:= S.Finish(DLP_EXIT_MS);
  finally
    S.Free;
  end;
end;

class function TDLProxyWire.LogMethods(const pLog: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pLog) then
    Exit;
  for var L: string in TDLWorkDir.ReadShared(pLog).Split([#13#10, #10]) do
    if L <> '' then
      Result:= Result + [L.Split([#9])[0]];
end;

class function TDLProxyWire.LogCount(const pLog, pMethod: string): Integer;
begin
  Result:= 0;
  for var M: string in LogMethods(pLog) do
    if M = pMethod then
      Inc(Result);
end;

class function TDLProxyWire.StubExe: string;
begin
  if GStubTried then
    Exit(GStub);
  GStubTried:= True;
  var OutDir: string:= TDLWorkDir.New('lspstub');
  var Fixture: string:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy');
  var Bat: string:= TPath.Combine(OutDir, 'build_stub.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + Fixture + '"'#13#10 +
    'dcc64 -CC -E"' + OutDir + '" -N0"' + OutDir + '" LspStubServer.dpr'#13#10'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  TDLProcess.Run('cmd.exe', ['/c', Bat], OutDir);
  GStub:= TPath.Combine(OutDir, 'LspStubServer.exe');
  if not TFile.Exists(GStub) then
    GStub:= '';
  Result:= GStub;
end;

class function TDLProxyWire.Uri(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/');
end;

class function TDLProxyWire.JStr(const pText: string): string;
begin
  var S: TJSONString:= TJSONString.Create(pText);
  try
    Result:= S.ToJSON;
  finally
    S.Free;
  end;
end;

class procedure TDLProxyWire.WriteScript(const pPath: string; const pLines: array of string);
begin
  var T: string:= '';
  for var L: string in pLines do
    T:= T + L + #13#10;
  TFile.WriteAllText(pPath, T, TEncoding.ASCII);
end;

end.
