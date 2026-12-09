unit DLT.T4fs6.Common;

/// <summary>Shared helpers of the t4fs6 twins (DTEST4F slice 6, 1.68/1.69): reading repo files, JSON extraction from CLI output and a live LSP
/// session with a millisecond clock for the deferred-hover and watched-files runners.</summary>
/// <remarks>Every engine call is spawned (DLTESTER_ENGINE_EXE, no drag-lint.json beside it). Nothing here touches a real DB, runs node or code, or
/// starts python. Category t4fs6.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T4f.Common;

const
  /// <summary>Default hard limit of one node run: 2 minutes.</summary>
  NODE_DEFAULT_MS = 120000;

type
  /// <summary>Static helpers of the t4fs6 twins.</summary>
  TS6 = class
  public
    /// <summary>Reads a repo file (path relative to the worktree) as UTF-8 text; '' when absent.</summary>
    /// <param name="pRel">Repo-relative path.</param>
    /// <returns>The text or ''.</returns>
    class function Repo(const pRel: string): string;
    /// <summary>The first complete JSON object in pText (first '{' up to the last '}'), parsed.</summary>
    /// <param name="pText">CLI output that may carry non-JSON lines around the object.</param>
    /// <returns>A new object the caller frees, or nil when none parses.</returns>
    class function ObjIn(const pText: string): TJSONObject;
    /// <summary>Number of elements of the array member pKey of pObj (0 when absent or not an array).</summary>
    /// <param name="pObj">Object or nil.</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The element count.</returns>
    class function ArrCount(pObj: TJSONValue; const pKey: string): Integer;
    /// <summary>True when pPattern (.NET regex) matches pText.</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Regex.</param>
    /// <returns>Whether it matches.</returns>
    class function Has(const pText, pPattern: string): Boolean;
    /// <summary>Number of matches of pPattern in pText.</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Regex.</param>
    /// <returns>The match count.</returns>
    class function Count(const pText, pPattern: string): Integer;
    /// <summary>The 0-based line of the first line of pText matching pPattern and the character of pWord on it plus one (the runners' PosOf).</summary>
    /// <param name="pText">Document text (CRLF or LF lines).</param>
    /// <param name="pPattern">Regex for the line.</param>
    /// <param name="pWord">Word whose index + 1 is the character.</param>
    /// <param name="pLine">The 0-based line, -1 when none matches.</param>
    /// <param name="pChar">The character.</param>
    class procedure PosOf(const pText, pPattern, pWord: string; out pLine, pChar: Integer);
    /// <summary>The LSP position JSON {"line":..,"character":..}.</summary>
    /// <param name="pLine">Line.</param>
    /// <param name="pChar">Character.</param>
    /// <returns>The JSON text.</returns>
    class function PosJson(pLine, pChar: Integer): string;
    /// <summary>True when pV is nil or JSON null (PowerShell $null -eq on a parsed member).</summary>
    /// <param name="pV">A parsed value or nil.</param>
    /// <returns>Whether it is absent.</returns>
    class function Absent(pV: TJSONValue): Boolean;
    /// <summary>Process ids of the live children of THIS process whose image file name is pImage (Toolhelp snapshot).</summary>
    /// <param name="pImage">Image file name, e.g. drag-lint.exe.</param>
    /// <returns>The pids.</returns>
    class function ChildPids(const pImage: string): TArray<Cardinal>;
    /// <summary>The pid of the child that appeared since pBefore (the engine just spawned), 0 when none.</summary>
    /// <param name="pImage">Image file name.</param>
    /// <param name="pBefore">ChildPids taken before the spawn.</param>
    /// <returns>The new pid or 0.</returns>
    class function NewChild(const pImage: string; const pBefore: TArray<Cardinal>): Cardinal;
    /// <summary>The text of constant pName declared as NAME = 'text'; in pSrc, '' when absent.</summary>
    /// <param name="pSrc">Source text.</param>
    /// <param name="pName">The constant name.</param>
    /// <returns>The text between the quotes.</returns>
    class function ConstText(const pSrc, pName: string): string;
    /// <summary>True when `node` starts (it is on PATH).</summary>
    /// <returns>Whether node answered `--version` with exit 0.</returns>
    class function NodeFound: Boolean;
    /// <summary>Runs `node pArgs` with stdout and stderr captured (the runners' `node x 2&gt;&amp;1`).</summary>
    /// <param name="pArgs">node arguments (a script path first, or -e and the code).</param>
    /// <param name="pWorkDir">Working directory; '' = this process's.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>Exit code and merged output; ExitCode -1 when node is missing.</returns>
    class function NodeRun(const pArgs: array of string; const pWorkDir: string = ''; pTimeoutMs: Cardinal = NODE_DEFAULT_MS): TDLProcResult;  // dl:ok default-parameter@0001 -- REVIEWED 2026-12-09 TC: mirrors TDLProcess.Run; every caller is rebuilt with it
    /// <summary>The sorted file names matching pMask directly under a repo folder.</summary>
    /// <param name="pRelDir">Repo-relative folder.</param>
    /// <param name="pMask">File mask, e.g. *.test.js.</param>
    /// <returns>File names only (no path); empty when the folder is absent.</returns>
    class function FilesIn(const pRelDir, pMask: string): TArray<string>;
  end;

  /// <summary>One message read from a live session with the session clock (ms) at which it arrived.</summary>
  TS6Seen = record
    /// <summary>The parsed message; owned by the session.</summary>
    O: TJSONObject;
    /// <summary>Session clock in ms at arrival.</summary>
    Ms: Int64;
  end;

  /// <summary>A live LSP session over TT4fPipe with a millisecond clock: every frame read is kept with its arrival time (the C# reader thread and
  /// BlockingCollection of the deferred-hover runners).</summary>
  /// <remarks>Not thread-safe. Destroy kills the child and frees every kept message.</remarks>
  TS6Live = class  // dl:ok high-response@dd41 -- REVIEWED 2026-12-08 DTEST4F: one static helper class per area, mirroring the runners helper functions; splitting it would scatter one fixture lifecycle
  strict private
    FPipe: TT4fPipe;
    FSeen: TList<TS6Seen>;
    FStart: UInt64;
    FPid: Cardinal;
    procedure Take(pMsg: TJSONObject);
    function IsReplyTo(pMsg: TJSONObject; pId: Integer): Boolean;
  public
    /// <summary>Starts pExe pArgs in pWorkDir with both stdio pipes live.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <exception cref="EOSError">The spawn failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWorkDir: string);
    /// <summary>Kills the child and frees the kept messages.</summary>
    destructor Destroy; override;
    /// <summary>The session clock.</summary>
    /// <returns>Milliseconds since the session started.</returns>
    function Now: Int64;
    /// <summary>Sends one LSP frame.</summary>
    /// <param name="pJson">The message JSON.</param>
    procedure Send(const pJson: string);
    /// <summary>Reads (and keeps) whatever arrives within pMs.</summary>
    /// <param name="pMs">How long to listen.</param>
    procedure Pump(pMs: Integer);
    /// <summary>Waits for the reply with id pId (a response, not a server request).</summary>
    /// <param name="pId">The request id.</param>
    /// <param name="pMs">Limit in milliseconds.</param>
    /// <returns>The kept index, or -1 when none arrived in time.</returns>
    function WaitId(pId, pMs: Integer): Integer;
    /// <summary>A kept message.</summary>
    /// <param name="pIndex">0-based index.</param>
    /// <returns>The record.</returns>
    function Item(pIndex: Integer): TS6Seen;
    /// <summary>The result object of the kept reply at pIndex.</summary>
    /// <param name="pIndex">Kept index (-1 = none).</param>
    /// <returns>The object (owned by the session) or nil when none, an error or not an object.</returns>
    function Res(pIndex: Integer): TJSONObject;
    /// <summary>The error code of the kept reply at pIndex.</summary>
    /// <param name="pIndex">Kept index (-1 = none).</param>
    /// <returns>The code, 0 when there is no error.</returns>
    function ErrCode(pIndex: Integer): Integer;
    /// <summary>The JSON text of the kept reply at pIndex, or 'no reply'.</summary>
    /// <param name="pIndex">Kept index (-1 = none).</param>
    /// <returns>The text.</returns>
    function RawAt(pIndex: Integer): string;
    /// <summary>Milliseconds from pT (session clock) to the arrival of the kept reply at pIndex.</summary>
    /// <param name="pIndex">Kept index (-1 = none).</param>
    /// <param name="pT">Session clock reading at the request.</param>
    /// <returns>The elapsed ms, -1 when none.</returns>
    function MsSince(pIndex: Integer; pT: Int64): Int64;
    /// <summary>How many kept messages are replies to id pId.</summary>
    /// <param name="pId">The id.</param>
    /// <returns>The count.</returns>
    function CountId(pId: Integer): Integer;
    /// <summary>Number of kept publishDiagnostics notifications for pUri.</summary>
    /// <param name="pUri">Document uri.</param>
    /// <returns>The count.</returns>
    function PubCount(const pUri: string): Integer;
    /// <summary>The newest publishDiagnostics params for pUri.</summary>
    /// <param name="pUri">Document uri.</param>
    /// <returns>The params object (owned by the session) or nil.</returns>
    function LastPub(const pUri: string): TJSONObject;
    /// <summary>Waits until more than pBefore publishes for pUri exist.</summary>
    /// <param name="pUri">Document uri.</param>
    /// <param name="pBefore">The count seen before the trigger.</param>
    /// <param name="pMs">Limit in milliseconds.</param>
    /// <returns>The newest params object or nil when none new arrived.</returns>
    function WaitPub(const pUri: string; pBefore, pMs: Integer): TJSONObject;
    /// <summary>Sends shutdown and exit, waits for the child.</summary>
    procedure Shutdown;
    /// <summary>The child's process id (the child that appeared during Create; 0 when it could not be told apart).</summary>
    /// <returns>The pid.</returns>
    function Pid: Cardinal;
    /// <summary>The child's stderr so far.</summary>
    /// <returns>The text.</returns>
    function StdErr: string;
    /// <summary>Waits for the child to exit (0 = just look).</summary>
    /// <param name="pMs">Limit in milliseconds.</param>
    /// <returns>True when it has exited.</returns>
    function WaitExit(pMs: Cardinal): Boolean;
    /// <summary>The exit code once WaitExit returned True.</summary>
    /// <returns>The code, -1 before.</returns>
    function ExitCode: Integer;
    /// <summary>Terminates the child now (TerminateProcess, no cleanup code in it).</summary>
    procedure Kill;
  end;

  /// <summary>A one-shot verb run as a child whose pid is known (the control channel audit names the ASKING pid): stdin is closed at once, stdout
  /// is collected until the verb ends, stderr is read from its file.</summary>
  /// <remarks>Not thread-safe. The pid is told apart by the Toolhelp diff of this process's children, so run one verb at a time.</remarks>
  TS6Verb = class
  strict private
    FPipe: TT4fPipe;
    FPid: Cardinal;
    FOut: string;
  public
    /// <summary>Starts pExe pArgs in pWorkDir and closes its stdin.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pArgs">The verb and its arguments.</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <exception cref="EOSError">The spawn failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWorkDir: string);
    /// <summary>Kills the child if still running and frees the pipe.</summary>
    destructor Destroy; override;
    /// <summary>Collects the output for up to pMs (the verb's EOF ends the slice early) and appends it to Out.</summary>
    /// <param name="pMs">Slice length in milliseconds.</param>
    /// <returns>True when the verb has exited.</returns>
    function Finish(pMs: Cardinal): Boolean;
    /// <summary>The verb's pid.</summary>
    /// <returns>The pid (0 when it ended before it could be told apart).</returns>
    function Pid: Cardinal;
    /// <summary>The verb's exit code (valid after Finish returned True).</summary>
    /// <returns>The code.</returns>
    function ExitCode: Integer;
    /// <summary>The verb's stdout.</summary>
    /// <returns>The text collected by Finish.</returns>
    function Out: string;
    /// <summary>The verb's stderr.</summary>
    /// <returns>The text.</returns>
    function Err: string;
  end;


implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.Math,
  Winapi.Windows,
  Winapi.TlHelp32,
  DLT.Paths;

const
  VERB_DRAIN_MS = 300;

class function TS6.NodeFound: Boolean;
begin
  var R: TDLProcResult:= NodeRun(['--version']);
  Result:= (R.ExitCode = 0) and not R.TimedOut;
end;

class function TS6.NodeRun(const pArgs: array of string; const pWorkDir: string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  try
    Result:= TDLProcess.Run('node.exe', pArgs, pWorkDir, pTimeoutMs);
  except
    on EOSError do
    begin
      Result:= Default(TDLProcResult);
      Result.ExitCode:= -1;
      Result.StdErr:= 'node not found';
    end;
  end;
end;

class function TS6.FilesIn(const pRelDir, pMask: string): TArray<string>;
begin
  var Dir: string:= TDLPaths.Repo(pRelDir);
  Result:= nil;
  if not TDirectory.Exists(Dir) then Exit;
  for var F: string in TDirectory.GetFiles(Dir, pMask) do
    Result:= Result + [TPath.GetFileName(F)];
  TArray.Sort<string>(Result);
end;
class function TS6.Repo(const pRel: string): string;
begin
  var P: string:= TDLPaths.Repo(pRel);
  Result:= (if TFile.Exists(P) then TFile.ReadAllText(P, TEncoding.UTF8) else '');
end;

class function TS6.ObjIn(const pText: string): TJSONObject;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf('{');
  var B: Integer:= pText.LastIndexOf('}');
  if (A < 0) or (B < A) then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
  if V is TJSONObject then
    Result:= TJSONObject(V)
  else
    V.Free;
end;

class function TS6.ArrCount(pObj: TJSONValue; const pKey: string): Integer;
begin
  Result:= 0;
  if pObj is not TJSONObject then
    Exit;
  var A: TJSONArray:= TJSONObject(pObj).GetValue<TJSONArray>(pKey, nil);
  if A <> nil then
    Result:= A.Count;
end;

class function TS6.Has(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TS6.Count(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class procedure TS6.PosOf(const pText, pPattern, pWord: string; out pLine, pChar: Integer);
begin
  pLine:= -1;
  pChar:= 0;
  var Ls: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pPattern) then
    begin
      pLine:= I;
      pChar:= Ls[I].IndexOf(pWord) + 1;
      Exit;
    end;
end;

class function TS6.PosJson(pLine, pChar: Integer): string;
begin
  Result:= Format('{"line":%d,"character":%d}', [pLine, pChar]);
end;

class function TS6.Absent(pV: TJSONValue): Boolean;
begin
  Result:= (pV = nil) or (pV is TJSONNull);
end;

class function TS6.ChildPids(const pImage: string): TArray<Cardinal>;
begin
  Result:= nil;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    var Me: Cardinal:= GetCurrentProcessId;
    if Process32First(Snap, E) then
      repeat
        if (E.th32ParentProcessID = Me) and SameText(E.szExeFile, pImage) then
          Result:= Result + [E.th32ProcessID];
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

class function TS6.NewChild(const pImage: string; const pBefore: TArray<Cardinal>): Cardinal;
begin
  Result:= 0;
  for var P: Cardinal in ChildPids(pImage) do
  begin
    var Known: Boolean:= False;
    for var B: Cardinal in pBefore do
      if B = P then
        Known:= True;
    if not Known then
      Exit(P);
  end;
end;

class function TS6.ConstText(const pSrc, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pSrc, '(?m)^\s*' + pName + '\s*=\s*''([^'']*)'';');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

procedure TS6Live.Take(pMsg: TJSONObject);
begin
  var S: TS6Seen;
  S.O:= pMsg;
  S.Ms:= Now;
  FSeen.Add(S);
end;

function TS6Live.IsReplyTo(pMsg: TJSONObject; pId: Integer): Boolean;
begin
  Result:= (pMsg.GetValue('method') = nil) and (pMsg.GetValue('id') <> nil) and (pMsg.GetValue<Integer>('id', -1) = pId);
end;

constructor TS6Live.Create(const pExe: string; const pArgs: array of string; const pWorkDir: string);
begin
  inherited Create;
  FSeen:= TList<TS6Seen>.Create;
  FStart:= GetTickCount64;
  var Before: TArray<Cardinal>:= TS6.ChildPids(ExtractFileName(pExe));
  FPipe:= TT4fPipe.Create(pExe, pArgs, pWorkDir);
  FPid:= TS6.NewChild(ExtractFileName(pExe), Before);
end;

destructor TS6Live.Destroy;
begin
  if FPipe <> nil then
  begin
    FPipe.Kill;
    FPipe.Free;
  end;
  for var S: TS6Seen in FSeen do
    S.O.Free;
  FSeen.Free;
  inherited Destroy;
end;

function TS6Live.Now: Int64;
begin
  Result:= Int64(GetTickCount64 - FStart);
end;

procedure TS6Live.Send(const pJson: string);
begin
  FPipe.Send(TT4fRpc.Frame(pJson));
end;

procedure TS6Live.Pump(pMs: Integer);
begin
  var Deadline: Int64:= Now + pMs;
  while Now < Deadline do
  begin
    var M: TJSONObject:= FPipe.ReadFrame(Cardinal(Max(1, Deadline - Now)));
    if M <> nil then
      Take(M)
    else if FPipe.Exited then
      Break;
  end;
end;

function TS6Live.WaitId(pId, pMs: Integer): Integer;
begin
  var Deadline: Int64:= Now + pMs;
  while True do
  begin
    for var I: Integer:= 0 to FSeen.Count - 1 do
      if IsReplyTo(FSeen[I].O, pId) then
        Exit(I);
    if Now >= Deadline then
      Exit(-1);
    var M: TJSONObject:= FPipe.ReadFrame(Cardinal(Min(50, Max(1, Deadline - Now))));  // dl:ok magic-literal@8841 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    if M <> nil then
      Take(M)
    else if FPipe.Exited then
      Exit(-1);
  end;
end;

function TS6Live.Item(pIndex: Integer): TS6Seen;
begin
  Result:= FSeen[pIndex];
end;

function TS6Live.Res(pIndex: Integer): TJSONObject;
begin
  Result:= nil;
  if pIndex < 0 then
    Exit;
  var V: TJSONValue:= FSeen[pIndex].O.GetValue('result');
  if V is TJSONObject then
    Result:= TJSONObject(V);
end;

function TS6Live.ErrCode(pIndex: Integer): Integer;
begin
  Result:= 0;
  if pIndex < 0 then
    Exit;
  var V: TJSONValue:= FSeen[pIndex].O.GetValue('error');
  if V is TJSONObject then
    Result:= TJSONObject(V).GetValue<Integer>('code', 0);
end;

function TS6Live.RawAt(pIndex: Integer): string;
begin
  Result:= (if pIndex < 0 then 'no reply' else FSeen[pIndex].O.ToJSON);
end;

function TS6Live.MsSince(pIndex: Integer; pT: Int64): Int64;
begin
  Result:= (if pIndex < 0 then -1 else FSeen[pIndex].Ms - pT);
end;

function TS6Live.CountId(pId: Integer): Integer;
begin
  Result:= 0;
  for var S: TS6Seen in FSeen do
    if IsReplyTo(S.O, pId) then
      Inc(Result);
end;

function TS6Live.PubCount(const pUri: string): Integer;
begin
  Result:= 0;
  for var S: TS6Seen in FSeen do
    if (S.O.GetValue<string>('method', '') = 'textDocument/publishDiagnostics') and (S.O.GetValue<string>('params.uri', '') = pUri) then
      Inc(Result);
end;

function TS6Live.LastPub(const pUri: string): TJSONObject;
begin
  Result:= nil;
  for var S: TS6Seen in FSeen do
    if (S.O.GetValue<string>('method', '') = 'textDocument/publishDiagnostics') and (S.O.GetValue<string>('params.uri', '') = pUri) then
      Result:= S.O.GetValue('params') as TJSONObject;
end;

function TS6Live.WaitPub(const pUri: string; pBefore, pMs: Integer): TJSONObject;
begin
  var Deadline: Int64:= Now + pMs;
  Result:= nil;
  while Now < Deadline do
  begin
    Pump(500);  // dl:ok large-magic-number@050b, magic-literal@050b -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    if PubCount(pUri) > pBefore then
      Exit(LastPub(pUri));
  end;
end;

procedure TS6Live.Shutdown;
begin
  Send(TT4fRpc.Msg(99, 'shutdown', '{}'));  // dl:ok large-magic-number@a2fc -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check
  Send(TT4fRpc.Msg(0, 'exit', '{}'));
  FPipe.WaitExit(15000);  // dl:ok large-magic-number@4334, magic-literal@4334 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
end;

function TS6Live.Pid: Cardinal;
begin
  Result:= FPid;
end;

function TS6Live.StdErr: string;
begin
  Result:= FPipe.StdErr;
end;

function TS6Live.WaitExit(pMs: Cardinal): Boolean;
begin
  Result:= FPipe.WaitExit(pMs);
end;

function TS6Live.ExitCode: Integer;
begin
  Result:= FPipe.ExitCode;
end;

procedure TS6Live.Kill;
begin
  FPipe.Kill;
end;

constructor TS6Verb.Create(const pExe: string; const pArgs: array of string; const pWorkDir: string);
begin
  inherited Create;
  var Before: TArray<Cardinal>:= TS6.ChildPids(ExtractFileName(pExe));
  FPipe:= TT4fPipe.Create(pExe, pArgs, pWorkDir);
  FPid:= TS6.NewChild(ExtractFileName(pExe), Before);
  FPipe.CloseStdIn;
end;

destructor TS6Verb.Destroy;
begin
  if FPipe <> nil then
  begin
    FPipe.Kill;
    FPipe.Free;
  end;
  inherited Destroy;
end;

function TS6Verb.Finish(pMs: Cardinal): Boolean;
begin
  FOut:= FOut + FPipe.ReadToEnd(pMs);
  Result:= FPipe.WaitExit(0);
  if Result then
    FOut:= FOut + FPipe.ReadToEnd(VERB_DRAIN_MS);  // output written between the last slice and the exit is still in the pipe
end;

function TS6Verb.Pid: Cardinal;
begin
  Result:= FPid;
end;

function TS6Verb.ExitCode: Integer;
begin
  Result:= FPipe.ExitCode;
end;

function TS6Verb.Out: string;
begin
  Result:= FOut;
end;

function TS6Verb.Err: string;
begin
  Result:= FPipe.StdErr;
end;

end.
