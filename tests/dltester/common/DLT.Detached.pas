unit DLT.Detached;

/// <summary>Detached-process route for the tests whose subject OUTLIVES the call that started it (a background
/// rule-cache warm, a watcher stand-in): the children are NOT put into a kill-on-close job, so they survive the
/// call. Every child this unit starts (or that a test reports with Track) is recorded and KillAll ends it by PID
/// and verifies it is gone, so no orphan outlives the fixture.</summary>
/// <remarks>Separate from DLT.Process on purpose: TDLProcess kills the whole tree when its call returns (the 1.61
/// orphan lesson), which is right for every test except those that need a survivor. The registry is process-wide
/// and thread-safe. Call KillAll in the fixture TearDown (or a finally) of every test that uses this unit.</remarks>

interface

uses
  DLT.Process;

type
  /// <summary>Starts children outside any kill-on-close job and guarantees their cleanup.</summary>
  TDLDetached = class
  public
    /// <summary>Runs pExe like TDLProcess.Run (captured output, hard timeout) but WITHOUT a job object: a grandchild
    /// the child detaches (a background warm) keeps running after this call returns.</summary>
    /// <param name="pExe">Full path of the executable.</param>
    /// <param name="pArgs">Arguments, quoted as TDLProcess.QuoteArg does.</param>
    /// <param name="pWorkDir">Child's current directory ('' = this process's).</param>
    /// <param name="pTimeoutMs">Hard limit; at expiry only the child itself is terminated (TimedOut = True).</param>
    /// <returns>Exit code, captured output, elapsed time, timeout flag.</returns>
    /// <exception cref="EOSError">CreateProcess failed.</exception>
    /// <remarks>A grandchild that inherited the output handles keeps the two capture files open: they are deleted by
    /// KillAll. The caller reports a detached pid it parsed from the output with Track.</remarks>
    class function RunOutliving(const pExe: string; const pArgs: array of string; const pWorkDir: string = '';
      pTimeoutMs: Cardinal = DLT_DEFAULT_TIMEOUT_MS): TDLProcResult;
    /// <summary>Starts pExe and returns at once, stdio on NUL, no window.</summary>
    /// <param name="pExe">Full path of the executable, or a name on PATH.</param>
    /// <param name="pArgs">Arguments, quoted as TDLProcess.QuoteArg does.</param>
    /// <returns>The process id; already tracked, so KillAll ends it.</returns>
    /// <exception cref="EOSError">The executable is not found or CreateProcess failed.</exception>
    class function Spawn(const pExe: string; const pArgs: array of string): Cardinal;
    /// <summary>Records a process this test did not start itself (a pid read from the engine output).</summary>
    /// <param name="pPid">The process id; 0 is ignored.</param>
    class procedure Track(pPid: Cardinal);
    /// <summary>Whether a process id is still running.</summary>
    /// <param name="pPid">The process id.</param>
    /// <returns>True while the process has not exited.</returns>
    class function IsAlive(pPid: Cardinal): Boolean;
    /// <summary>Waits for a process to end.</summary>
    /// <param name="pPid">The process id.</param>
    /// <param name="pTimeoutMs">How long to wait.</param>
    /// <returns>True when it ended (or never existed) within the time.</returns>
    class function WaitGone(pPid: Cardinal; pTimeoutMs: Cardinal): Boolean;
    /// <summary>Terminates every recorded process (the process itself, by PID), verifies each is gone and deletes the
    /// capture files a grandchild held open.</summary>
    /// <returns>How many recorded processes were STILL running afterwards (0 = no orphan); the list is cleared.</returns>
    class function KillAll: Integer;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.SyncObjs,
  System.Generics.Collections,
  DLT.WorkDir;

const
  KILL_WAIT_MS = 10000;  { how long a terminated process gets to die }
  POLL_MS = 100;
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;  { not in Winapi.Windows }

type
  { A recorded process: its creation time guards against a recycled pid being killed by mistake. }
  TTracked = record
    Pid    : Cardinal;
    Created: Int64;
  end;

var
  GLock : TCriticalSection;
  GPids : TList<TTracked>;
  GFiles: TList<string>;

function OpenInheritable(const pPath: string; pAccess, pDisposition: DWORD): THandle;
var
  Sa: TSecurityAttributes;
begin
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  Result:= CreateFile(PChar(pPath), pAccess, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, pDisposition, 0, 0);
  if Result = INVALID_HANDLE_VALUE then RaiseLastOSError;
end;

{ The full path of pExe: as given when it names a file, else the first hit on PATH. }
function ResolveExe(const pExe: string): string;
var
  Buf : array[0..MAX_PATH] of Char;
  Part: PChar;
begin
  if TFile.Exists(pExe) then Exit(TPath.GetFullPath(pExe));
  if SearchPath(nil, PChar(pExe), nil, Length(Buf), Buf, Part) = 0 then
    raise EOSError.CreateFmt('DLT.Detached: executable not found: %s', [pExe]);
  Result:= Buf;
end;

function CommandLine(const pExe: string; const pArgs: array of string): string;
begin
  Result:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do
    Result:= Result + ' ' + TDLProcess.QuoteArg(A);
end;

{ Creation time of a process as one 64-bit FILETIME; 0 when it cannot be opened (already gone). }
function CreatedOf(pPid: Cardinal): Int64;
var
  Created, Exited, Kernel, User: TFileTime;
begin
  Result:= 0;
  var H: THandle:= OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, pPid);
  if H = 0 then Exit;
  try
    if GetProcessTimes(H, Created, Exited, Kernel, User) then
      Result:= (Int64(Created.dwHighDateTime) shl 32) or Created.dwLowDateTime;  // dl:ok magic-literal@7d73 -- FILETIME layout: 32 = bit width of dwHighDateTime
  finally
    CloseHandle(H);
  end;
end;
{ Reads a capture file and deletes it; a file a grandchild still holds open is left for KillAll. }
function ReadAndDrop(const pPath: string): string;
begin
  Result:= TDLWorkDir.ReadShared(pPath);
  if not Winapi.Windows.DeleteFile(PChar(pPath)) then
  begin
    GLock.Enter;
    try
      GFiles.Add(pPath);
    finally
      GLock.Leave;
    end;
  end;
end;

class function TDLDetached.RunOutliving(const pExe: string; const pArgs: array of string; const pWorkDir: string;
  pTimeoutMs: Cardinal): TDLProcResult;
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
  HOut, HErr, HIn: THandle;
  Code: DWORD;
begin
  Result:= Default(TDLProcResult);
  var CmdLine: string:= CommandLine(pExe, pArgs);
  var Tag: string:= Format('dltester-d%d-%s', [GetCurrentProcessId, TDLWorkDir.UniqueTag]);
  var OutPath: string:= TPath.Combine(TDLWorkDir.Root, Tag + '.out');
  var ErrPath: string:= TPath.Combine(TDLWorkDir.Root, Tag + '.err');
  HOut:= OpenInheritable(OutPath, GENERIC_WRITE, CREATE_ALWAYS);
  HErr:= INVALID_HANDLE_VALUE;
  HIn:= INVALID_HANDLE_VALUE;
  try
    HErr:= OpenInheritable(ErrPath, GENERIC_WRITE, CREATE_ALWAYS);
    HIn:= OpenInheritable('NUL', GENERIC_READ, OPEN_EXISTING);
    Si:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HIn;
    Si.hStdOutput:= HOut;
    Si.hStdError:= HErr;
    UniqueString(CmdLine); { CreateProcessW may write into the buffer }
    var Sw: TStopwatch:= TStopwatch.StartNew;
    if not CreateProcess(PChar(ResolveExe(pExe)), PChar(CmdLine), nil, nil, True, CREATE_NO_WINDOW, nil,
      if pWorkDir = '' then nil else PChar(pWorkDir), Si, Pi) then RaiseLastOSError;
    TDLProcess.NoteSpawn;
    try
      if WaitForSingleObject(Pi.hProcess, pTimeoutMs) = WAIT_TIMEOUT then
      begin
        TerminateProcess(Pi.hProcess, Cardinal(-1));
        WaitForSingleObject(Pi.hProcess, KILL_WAIT_MS);
        Result.TimedOut:= True;
        Result.ExitCode:= -1;
      end
      else if GetExitCodeProcess(Pi.hProcess, Code) then Result.ExitCode:= Integer(Code);
      Result.ElapsedMs:= Sw.ElapsedMilliseconds;
    finally
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  finally
    CloseHandle(HOut);
    if HErr <> INVALID_HANDLE_VALUE then CloseHandle(HErr);
    if HIn <> INVALID_HANDLE_VALUE then CloseHandle(HIn);
  end;
  Result.StdOut:= ReadAndDrop(OutPath);
  Result.StdErr:= ReadAndDrop(ErrPath) + TDLProcess.StartFailureHint(pExe, Result.ExitCode);
end;

class function TDLDetached.Spawn(const pExe: string; const pArgs: array of string): Cardinal;
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
  HNul: THandle;
begin
  var CmdLine: string:= CommandLine(pExe, pArgs);
  HNul:= OpenInheritable('NUL', GENERIC_READ or GENERIC_WRITE, OPEN_EXISTING);
  try
    Si:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HNul;
    Si.hStdOutput:= HNul;
    Si.hStdError:= HNul;
    UniqueString(CmdLine);
    if not CreateProcess(PChar(ResolveExe(pExe)), PChar(CmdLine), nil, nil, True, CREATE_NO_WINDOW, nil, nil, Si, Pi) then
      RaiseLastOSError;
    TDLProcess.NoteSpawn;
    CloseHandle(Pi.hThread);
    CloseHandle(Pi.hProcess);
    Result:= Pi.dwProcessId;
  finally
    CloseHandle(HNul);
  end;
  Track(Result);
end;

class procedure TDLDetached.Track(pPid: Cardinal);
begin
  if pPid = 0 then Exit;
  var Rec: TTracked;
  Rec.Pid:= pPid;
  Rec.Created:= CreatedOf(pPid);
  if Rec.Created = 0 then Exit; { already gone: nothing to kill, and no pid to mistake later }
  GLock.Enter;
  try
    GPids.Add(Rec);
  finally
    GLock.Leave;
  end;
end;

class function TDLDetached.IsAlive(pPid: Cardinal): Boolean;
begin
  var H: THandle:= OpenProcess(SYNCHRONIZE, False, pPid);
  if H = 0 then Exit(False);
  try
    Result:= WaitForSingleObject(H, 0) = WAIT_TIMEOUT;
  finally
    CloseHandle(H);
  end;
end;

class function TDLDetached.WaitGone(pPid: Cardinal; pTimeoutMs: Cardinal): Boolean;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  repeat
    if not IsAlive(pPid) then Exit(True);
    Sleep(POLL_MS);
  until Sw.ElapsedMilliseconds >= pTimeoutMs;
  Result:= not IsAlive(pPid);
end;

class function TDLDetached.KillAll: Integer;
begin
  Result:= 0;
  var Pids: TArray<TTracked>;
  var Files: TArray<string>;
  GLock.Enter;
  try
    Pids:= GPids.ToArray;
    Files:= GFiles.ToArray;
    GPids.Clear;
    GFiles.Clear;
  finally
    GLock.Leave;
  end;
  for var P: TTracked in Pids do
  begin
    var H: THandle:= OpenProcess(PROCESS_TERMINATE or SYNCHRONIZE, False, P.Pid);
    if (H <> 0) and (CreatedOf(P.Pid) <> P.Created) then
    begin
      CloseHandle(H); { the pid was recycled by another program: leave it }
      H:= 0;
    end;
    if H <> 0 then
    try
      if WaitForSingleObject(H, 0) = WAIT_TIMEOUT then
      begin
        TerminateProcess(H, Cardinal(-1));
        if WaitForSingleObject(H, KILL_WAIT_MS) = WAIT_TIMEOUT then Inc(Result);
      end;
    finally
      CloseHandle(H);
    end;
  end;
  for var F: string in Files do
    Winapi.Windows.DeleteFile(PChar(F));
end;

initialization
  GLock:= TCriticalSection.Create;
  GPids:= TList<TTracked>.Create;
  GFiles:= TList<string>.Create;

finalization
  GFiles.Free;
  GPids.Free;
  GLock.Free;

end.
