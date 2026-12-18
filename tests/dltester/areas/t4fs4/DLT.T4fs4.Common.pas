unit DLT.T4fs4.Common;

/// <summary>Shared helpers of the t4fs4 twins (DTEST4F slice 4, 1.68/1.69): the LSP message frames the lsp guard runners write by hand, the
/// published-diagnostics reader, a private engine copy with its own manifest, and process-environment scoping around a spawned child.</summary>
/// <remarks>Every engine call is spawned (DLTESTER_ENGINE_EXE, no drag-lint.json beside it); an engine COPY with a manifest lives in a TC4Fx
/// scratch folder only. Nothing here touches a real DB. Category t4fs4.</remarks>

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common,
  DLT.T4f.Common;

type
  /// <summary>Static helpers of the t4fs4 twins.</summary>
  TS4 = class  // dl:ok high-response@ef9a -- REVIEWED 2026-12-08 DTEST4F: one static helper class per area, mirroring the runners helper functions; splitting it would scatter one fixture lifecycle
  public
    /// <summary>The initialize (id 1) and initialized frames.</summary>
    /// <returns>The framed text.</returns>
    class function Hdr: string;
    /// <summary>A textDocument/didOpen notification frame (version 1, languageId pascal).</summary>
    /// <param name="pUri">Document uri.</param>
    /// <param name="pText">Document text.</param>
    /// <returns>The framed text.</returns>
    class function Open(const pUri, pText: string): string;
    /// <summary>The shutdown request (id pId) and the exit notification frames.</summary>
    /// <param name="pId">Id of the shutdown request.</param>
    /// <returns>The framed text.</returns>
    class function Tail(pId: Integer): string;
    /// <summary>Runs `lsp` with pArgs and pStdin (cwd = the fixture folder, framed output) with a 3 minute limit.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Arguments after `lsp` (--db values are passed through TT4fDb.Guard by the caller).</param>
    /// <param name="pStdin">The complete stdin text.</param>
    /// <returns>A new result; the caller frees it.</returns>
    class function Lsp(pFx: TC4Fx; const pArgs: array of string; const pStdin: string): TT4fRpcResult;
    /// <summary>The publishDiagnostics params objects of a result, in order (clones; the caller frees each).</summary>
    /// <param name="pR">The session result.</param>
    /// <returns>The params objects.</returns>
    class function Pubs(pR: TT4fRpcResult): TArray<TJSONObject>;
    /// <summary>The diagnostics of the LAST publish for pUri (all publishes when pUri = ''); clones, the caller frees each.</summary>
    /// <param name="pR">The session result.</param>
    /// <param name="pUri">Wanted uri or ''.</param>
    /// <returns>The diagnostic objects.</returns>
    class function LastDiags(pR: TT4fRpcResult; const pUri: string): TArray<TJSONObject>;
    /// <summary>Frees every object of an array.</summary>
    /// <param name="pItems">Objects owned by the caller.</param>
    class procedure FreeAll(const pItems: TArray<TJSONObject>);
    /// <summary>The file uri of a path the way the runners write it: file:/// + the path with / separators (no escaping).</summary>
    /// <param name="pPath">An absolute Windows path.</param>
    /// <returns>The uri.</returns>
    class function Uri(const pPath: string): string;
    /// <summary>Copies the engine under test into pDir and (re)writes its manifest: pManifest = '' leaves NO drag-lint.json beside it.</summary>
    /// <param name="pDir">Folder to fill; the caller owns it (a TC4Fx subfolder).</param>
    /// <param name="pManifest">The drag-lint.json text, or ''.</param>
    /// <returns>The path of the copied drag-lint.exe.</returns>
    class function Engine(const pDir, pManifest: string): string;
    /// <summary>Sets a process environment variable (nil value = unset) so a spawned child inherits it.</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">Value; '' unsets.</param>
    class procedure SetEnv(const pName, pValue: string);
    /// <summary>JSON text of a path: backslashes doubled (a defaults / manifest file value).</summary>
    /// <param name="pPath">Path.</param>
    /// <returns>The path with each backslash doubled.</returns>
    class function JPath(const pPath: string): string;
    /// <summary>Spawns pExe with stdin from a file and stdout / stderr to files and measures the child's PROCESS CPU time (user + kernel; the loose-open
    /// scaling runner compares CPU, not wall, because the battery runs beside other lanes).</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pStdinFile">File fed to stdin.</param>
    /// <param name="pWorkDir">Child cwd; the two output files are written here.</param>
    /// <param name="pTimeoutMs">Hard limit; the child is terminated when it fires.</param>
    /// <param name="pStdout">Receives the child's stdout (UTF-8 text).</param>
    /// <param name="pKilled">True when the limit fired.</param>
    /// <returns>CPU milliseconds the child used.</returns>
    /// <exception cref="EOSError">The spawn failed.</exception>
    class function RunCpu(const pExe: string; const pArgs: array of string; const pStdinFile, pWorkDir: string; pTimeoutMs: Cardinal;
      out pStdout: string; out pKilled: Boolean): Int64;
    /// <summary>Counts live processes whose image file is exactly pExePath (the runners' Get-OwnStubProcess: matched by image PATH, never by name alone).</summary>
    /// <param name="pExePath">Full path of the image.</param>
    /// <returns>The number of live processes started from that file.</returns>
    class function CountAt(const pExePath: string): Integer;
  end;

  /// <summary>One spawned child that the twin must kill, wait on and watch by PID (the proxy-lifecycle runners): stdout / stderr go to NUL,
  /// stdin is an optional pipe the twin closes. Identifies the child's children by PARENT pid, never by image name across the machine.</summary>
  /// <remarks>Not thread-safe. The destructor closes the handles but does not kill the child; call Kill.</remarks>
  TS4Proc = class
  strict private
    FProc: THandle;
    FStdIn: THandle;
    FOutR: THandle;
    FErrR: THandle;
    FPid: Cardinal;
  public
    /// <summary>Spawns pExe.</summary>
    /// <param name="pExe">Image to start.</param>
    /// <param name="pArgs">Arguments (quoted by the class).</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <param name="pStdin">True = redirect stdin to a pipe (CloseStdin ends it); False = stdin from NUL.</param>
    /// <exception cref="EOSError">The spawn failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWorkDir: string; pStdin: Boolean);
    /// <summary>Closes the handles (the child keeps running).</summary>
    destructor Destroy; override;
    /// <summary>Closes the stdin pipe (a client shutting down).</summary>
    procedure CloseStdin;
    /// <summary>Waits for the child to exit.</summary>
    /// <param name="pMs">Limit in milliseconds.</param>
    /// <returns>True when it exited within the limit.</returns>
    function WaitExit(pMs: Cardinal): Boolean;
    /// <summary>TerminateProcess on the child (runs no cleanup code in it).</summary>
    procedure Kill;
    /// <summary>The child's process id.</summary>
    property Pid: Cardinal read FPid;
    /// <summary>True while a process with this id is running.</summary>
    /// <param name="pPid">Process id.</param>
    /// <returns>Liveness.</returns>
    class function Alive(pPid: Cardinal): Boolean;
    /// <summary>Waits until pPid is gone.</summary>
    /// <param name="pPid">Process id.</param>
    /// <param name="pMs">Limit in milliseconds.</param>
    /// <returns>True when it is gone within the limit.</returns>
    class function WaitGone(pPid: Cardinal; pMs: Cardinal): Boolean;
    /// <summary>The id of a process named pImage whose PARENT is pParent, waiting up to pMs for it to appear.</summary>
    /// <param name="pParent">Parent process id.</param>
    /// <param name="pImage">Image file name, e.g. LspStubServer.exe.</param>
    /// <param name="pMs">Limit in milliseconds.</param>
    /// <returns>The pid, or 0 when none appeared.</returns>
    class function ChildOf(pParent: Cardinal; const pImage: string; pMs: Cardinal): Cardinal;
  end;
implementation

uses
  System.IOUtils,
  Winapi.PsAPI,
  Winapi.TlHelp32,
  DLT.Process,
  DLT.T4fs1.Common,
  DLT.T4fs2.Common;

const
  ID_INIT = 1;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  LSP_TIMEOUT_MS = 180000;

class function TS4.Hdr: string;
begin
  Result:= TT4fRpc.Frame(TT4fRpc.Msg(ID_INIT, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'));
end;

class function TS4.Open(const pUri, pText: string): string;
begin
  Result:= TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) +
    ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(pText) + '}}'));
end;

class function TS4.Tail(pId: Integer): string;
begin
  Result:= TT4fRpc.Frame(TT4fRpc.Msg(pId, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
end;

class function TS4.Lsp(pFx: TC4Fx; const pArgs: array of string; const pStdin: string): TT4fRpcResult;
begin
  var A: TArray<string>:= ['lsp'];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TT4fRpc.Script(TS2.Exe, A, pStdin, pFx.Work, True, LSP_TIMEOUT_MS);
end;

class function TS4.Pubs(pR: TT4fRpcResult): TArray<TJSONObject>;
begin
  Result:= nil;
  for var N: TJSONObject in pR.Notifications('textDocument/publishDiagnostics') do
    Result:= Result + [TJSONObject(N.GetValue('params').Clone)];
end;

class function TS4.LastDiags(pR: TT4fRpcResult; const pUri: string): TArray<TJSONObject>;
begin
  Result:= nil;
  var Last: TJSONObject:= nil;
  for var N: TJSONObject in pR.Notifications('textDocument/publishDiagnostics') do
  begin
    var P: TJSONObject:= N.GetValue('params') as TJSONObject;
    if (pUri = '') or (P.GetValue<string>('uri', '') = pUri) then
      Last:= P;
  end;
  if Last = nil then
    Exit;
  var Arr: TJSONArray:= Last.GetValue<TJSONArray>('diagnostics', nil);
  if Arr = nil then
    Exit;
  for var V: TJSONValue in Arr do
    Result:= Result + [TJSONObject(V.Clone)];
end;

class procedure TS4.FreeAll(const pItems: TArray<TJSONObject>);
begin
  for var O: TJSONObject in pItems do
    O.Free;
end;

class function TS4.Uri(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/');
end;

class function TS4.Engine(const pDir, pManifest: string): string;
begin
  Result:= TT4s1.EngineCopy(pDir);
  var Json: string:= TPath.Combine(pDir, 'drag-lint.json');
  if pManifest = '' then
    TFile.Delete(Json)
  else
    TFile.WriteAllText(Json, pManifest, TEncoding.ASCII);
end;

class procedure TS4.SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

class function TS4.JPath(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

class function TS4.RunCpu(const pExe: string; const pArgs: array of string; const pStdinFile, pWorkDir: string; pTimeoutMs: Cardinal;
  out pStdout: string; out pKilled: Boolean): Int64;  // dl:ok boolean-flag-parameter@75cf -- REVIEWED 2026-12-08 DTEST4F: test helper mirroring one runner function switch; splitting it would duplicate the session script
const
  FILETIME_PER_MS = 10000;
begin
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var OutPath: string:= TPath.Combine(pWorkDir, 'cpu-out.txt');
  var HIn: THandle:= CreateFile(PChar(pStdinFile), GENERIC_READ, FILE_SHARE_READ, @Sa, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  var HOut: THandle:= CreateFile(PChar(OutPath), GENERIC_WRITE, FILE_SHARE_READ, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  var HErr: THandle:= CreateFile(PChar(TPath.Combine(pWorkDir, 'cpu-err.txt')), GENERIC_WRITE, FILE_SHARE_READ, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  try
    if (HIn = INVALID_HANDLE_VALUE) or (HOut = INVALID_HANDLE_VALUE) or (HErr = INVALID_HANDLE_VALUE) then
      raise EOSError.Create('RunCpu: cannot open the redirect files');
    var Cmd: string:= '"' + pExe + '"';
    for var A: string in pArgs do
      Cmd:= Cmd + ' "' + A + '"';
    var Si: TStartupInfo;
    FillChar(Si, SizeOf(Si), 0);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HIn;
    Si.hStdOutput:= HOut;
    Si.hStdError:= HErr;
    var Pi: TProcessInformation;
    if not CreateProcess(nil, PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pWorkDir), Si, Pi) then  // dl:ok unsafe-shellexecute@195a -- REVIEWED 2026-12-08 DTEST4F: CreateProcess of the engine or fixture stub under test with a command line the twin builds from fixed scratch paths; no user input
      RaiseLastOSError;
    TDLProcess.NoteSpawn;  { book the child for the P4 evidence (results.tsv engine_spawns) }
    try
      pKilled:= WaitForSingleObject(Pi.hProcess, pTimeoutMs) <> WAIT_OBJECT_0;
      if pKilled then
      begin
        TerminateProcess(Pi.hProcess, 1);
        WaitForSingleObject(Pi.hProcess, 30000);  // dl:ok large-magic-number@5f5a, magic-literal@5f5a -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      end;
      var Ct, Et, Kt, Ut: TFileTime;
      Result:= 0;
      if GetProcessTimes(Pi.hProcess, Ct, Et, Kt, Ut) then
        Result:= (Int64(Kt.dwHighDateTime) shl 32 + Kt.dwLowDateTime + Int64(Ut.dwHighDateTime) shl 32 + Ut.dwLowDateTime) div FILETIME_PER_MS;  // dl:ok magic-literal@903e -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    finally
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  finally
    CloseHandle(HIn);
    CloseHandle(HOut);
    CloseHandle(HErr);
  end;
  pStdout:= TFile.ReadAllText(OutPath, TEncoding.UTF8);
end;

class function TS4.CountAt(const pExePath: string): Integer;
begin
  Result:= 0;
  var Want: string:= TPath.GetFullPath(pExePath);
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var Pe: TProcessEntry32;
    Pe.dwSize:= SizeOf(Pe);
    var More: Boolean:= Process32First(Snap, Pe);
    while More do
    begin
      if SameText(Pe.szExeFile, ExtractFileName(Want)) then
      begin
        var H: THandle:= OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ, False, Pe.th32ProcessID);
        if H <> 0 then
        try
          var Buf: array[0..MAX_PATH] of Char;
          if (GetModuleFileNameEx(H, 0, Buf, MAX_PATH) > 0) and SameText(string(Buf), Want) then
            Inc(Result);
        finally
          CloseHandle(H);
        end;
      end;
      More:= Process32Next(Snap, Pe);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

constructor TS4Proc.Create(const pExe: string; const pArgs: array of string; const pWorkDir: string; pStdin: Boolean);  // dl:ok boolean-flag-parameter@1236 -- REVIEWED 2026-12-08 DTEST4F: test helper mirroring one runner function switch; splitting it would duplicate the session script
begin
  inherited Create;
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var HIn: THandle;
  FStdIn:= 0;
  if pStdin then
  begin
    var HW: THandle;
    if not CreatePipe(HIn, HW, @Sa, 0) then
      RaiseLastOSError;
    SetHandleInformation(HW, HANDLE_FLAG_INHERIT, 0);
    FStdIn:= HW;
  end
  else
    HIn:= CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  var HOutW, HErrW: THandle;
  if not CreatePipe(FOutR, HOutW, @Sa, 0) or not CreatePipe(FErrR, HErrW, @Sa, 0) then
    RaiseLastOSError;
  SetHandleInformation(FOutR, HANDLE_FLAG_INHERIT, 0);
  SetHandleInformation(FErrR, HANDLE_FLAG_INHERIT, 0);
  try
    var Cmd: string:= '"' + pExe + '"';  // dl:ok duplicate-code@ec42 -- REVIEWED 2026-12-08 DTEST4F: parallel per-case sessions transcribed from the runner; sharing the block would hide which case a check belongs to
    for var A: string in pArgs do
      Cmd:= Cmd + ' "' + A + '"';
    var Si: TStartupInfo;
    FillChar(Si, SizeOf(Si), 0);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HIn;
    Si.hStdOutput:= HOutW;
    Si.hStdError:= HErrW;
    var Pi: TProcessInformation;
    if not CreateProcess(nil, PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pWorkDir), Si, Pi) then  // dl:ok unsafe-shellexecute@195a -- REVIEWED 2026-12-08 DTEST4F: CreateProcess of the engine or fixture stub under test with a command line the twin builds from fixed scratch paths; no user input
      RaiseLastOSError;
    TDLProcess.NoteSpawn;  { book the child for the P4 evidence (results.tsv engine_spawns) }
    FProc:= Pi.hProcess;
    FPid:= Pi.dwProcessId;
    CloseHandle(Pi.hThread);
  finally
    CloseHandle(HIn);
    CloseHandle(HOutW);
    CloseHandle(HErrW);
  end;
end;

destructor TS4Proc.Destroy;
begin
  CloseStdin;
  CloseHandle(FOutR);
  CloseHandle(FErrR);
  CloseHandle(FProc);
  inherited Destroy;
end;

procedure TS4Proc.CloseStdin;
begin
  if FStdIn <> 0 then
    CloseHandle(FStdIn);
  FStdIn:= 0;
end;

function TS4Proc.WaitExit(pMs: Cardinal): Boolean;
begin
  Result:= WaitForSingleObject(FProc, pMs) = WAIT_OBJECT_0;
end;

procedure TS4Proc.Kill;
begin
  TerminateProcess(FProc, 1);
end;

class function TS4Proc.Alive(pPid: Cardinal): Boolean;
begin
  var H: THandle:= OpenProcess(SYNCHRONIZE, False, pPid);
  Result:= H <> 0;
  if Result then
  try
    Result:= WaitForSingleObject(H, 0) = WAIT_TIMEOUT;
  finally
    CloseHandle(H);
  end;
end;

class function TS4Proc.WaitGone(pPid: Cardinal; pMs: Cardinal): Boolean;
const
  STEP_MS = 100;
begin
  var Waited: Cardinal:= 0;
  while Alive(pPid) and (Waited < pMs) do
  begin
    Sleep(STEP_MS);
    Inc(Waited, STEP_MS);
  end;
  Result:= not Alive(pPid);
end;

class function TS4Proc.ChildOf(pParent: Cardinal; const pImage: string; pMs: Cardinal): Cardinal;
const
  STEP_MS = 100;
begin
  Result:= 0;
  var Waited: Cardinal:= 0;
  while (Result = 0) and (Waited <= pMs) do
  begin
    var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if Snap <> INVALID_HANDLE_VALUE then
    try
      var Pe: TProcessEntry32;
      Pe.dwSize:= SizeOf(Pe);
      var More: Boolean:= Process32First(Snap, Pe);
      while More do
      begin
        if (Pe.th32ParentProcessID = pParent) and SameText(Pe.szExeFile, pImage) then
          Result:= Pe.th32ProcessID;
        More:= Process32Next(Snap, Pe);
      end;
    finally
      CloseHandle(Snap);
    end;
    if Result = 0 then
    begin
      Sleep(STEP_MS);
      Inc(Waited, STEP_MS);
    end;
  end;
end;

end.
