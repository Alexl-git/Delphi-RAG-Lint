unit DLB.Spawn;

/// <summary>One child process of the battery driver, inside its own Job Object.</summary>
/// <remarks>DESIGN.txt sections 3 and 5. The child is created suspended, put into a job with
/// JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE and resumed, so KillTree (TerminateJobObject) ends the child
/// AND every descendant, and freeing the object ends whatever the child left running. stdout /
/// stderr go straight to files through inheritable handles (no pipes, no reader threads, no
/// deadlock on a chatty child); stdin is NUL. Not thread-safe: one owner thread per object.</remarks>

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Diagnostics,
  System.SyncObjs,
  System.Generics.Collections;

type
  /// <summary>The run was stopped (DLB.Stop), so nothing more is started.</summary>
  EDLBStopped = class(Exception);

  /// <summary>A started child process and its job.</summary>
  TDLBChild = class
  strict private
    class var GLock: TCriticalSection;
    class var GLive: TList<TDLBChild>;
    class var GClosed: Boolean;
    function JobPids: TArray<Cardinal>;
  private
    FJob: THandle;
    FOwnAtoms: Boolean;
    FProcessHandle: THandle;
    FPid: Cardinal;
    FExitCode: Integer;
    FExited: Boolean;
    FKilled: Boolean;
    FSw: TStopwatch;
    function GetElapsedMs: Int64;
  public
    /// <summary>From now on Start raises EDLBStopped. Thread-safe, like the next three.</summary>
    class procedure Close; static;
    /// <summary>True after Close.</summary>
    /// <returns>Whether the run was stopped.</returns>
    class function Closed: Boolean; static;
    /// <summary>The processes of all jobs of this driver: its children and what they started.</summary>
    /// <returns>Process ids, in no order.</returns>
    class function LivePids: TArray<Cardinal>; static;
    /// <summary>Ends all jobs. Their owners see children that were killed.</summary>
    class procedure KillAll; static;
    /// <summary>The list of the live children.</summary>
    class constructor Create;
    /// <summary>Frees it.</summary>
    class destructor Destroy;
    /// <summary>Kills what is left of the tree (job close) and releases the handles.</summary>
    destructor Destroy; override;
    /// <summary>Starts pExe with pArgs in its own job.</summary>
    /// <param name="pExe">Full path of the executable, or a name found on PATH.</param>
    /// <param name="pArgs">Arguments, quoted with the MSVC (CommandLineToArgvW) rules.</param>
    /// <param name="pWorkDir">Child's current directory; '' = this process's.</param>
    /// <param name="pOutPath">stdout file (created / truncated); '' = NUL.</param>
    /// <param name="pErrPath">stderr file (created / truncated); '' = NUL.</param>
    /// <exception cref="EOSError">The job, a file or CreateProcess failed.</exception>
    /// <exception cref="EDLBStopped">The run was stopped.</exception>
    /// <remarks>Call once per object.</remarks>
    procedure Start(const pExe: string; const pArgs: array of string; const pWorkDir, pOutPath, pErrPath: string);
    /// <summary>True before Start = the child, not what it starts, gets a global atom table of its own (DLT.JobAtoms).</summary>
    property OwnAtoms: Boolean read FOwnAtoms write FOwnAtoms;
    /// <summary>Waits up to pMs for the child to end.</summary>
    /// <param name="pMs">Milliseconds; 0 = poll.</param>
    /// <returns>True when the child has ended (ExitCode is then valid).</returns>
    function Wait(pMs: Cardinal): Boolean;
    /// <summary>Waits until the child and all it started have ended.</summary>
    /// <remarks>No time limit: for a tree that was killed.</remarks>
    procedure WaitTree;
    /// <summary>Terminates the whole tree (child + descendants) through the job.</summary>
    /// <remarks>Killed becomes True; ExitCode becomes -1 once the child is reaped.</remarks>
    procedure KillTree;
    /// <summary>Processes still alive in the job (the child and what it started).</summary>
    /// <returns>The job's active process count; 0 after the tree ended.</returns>
    function ActiveProcesses: Integer;
    /// <summary>The first hit of pName on PATH (or pName itself when it names a file).</summary>
    /// <param name="pName">File name such as 'pwsh.exe'.</param>
    /// <returns>Full path; '' when not found.</returns>
    class function FindOnPath(const pName: string): string;
    /// <summary>The text of a child's log, also while a process of a killed tree still has it open for writing.</summary>
    /// <param name="pPath">The log.</param>
    /// <returns>'' when there is no such file.</returns>
    /// <exception cref="EFOpenError">The file is there and cannot be opened.</exception>
    /// <remarks>Closing the job ends a tree, but Windows does not wait for it: a plain read then failed and ended the whole battery.
    /// So did one byte that is no UTF-8 (a program that writes ANSI, or half a character of a line being written): it reads as U+FFFD.</remarks>
    class function ReadLog(const pPath: string): string; static;
    /// <summary>Quotes one argument for a Windows command line (MSVC rules).</summary>
    /// <param name="pArg">The raw argument.</param>
    /// <returns>pArg unchanged when it has no whitespace or quote and is not empty; else quoted.</returns>
    class function QuoteArg(const pArg: string): string;
    /// <summary>The process handle (valid until Destroy); a waitable object.</summary>
    property ProcessHandle: THandle read FProcessHandle;
    /// <summary>The child's process id.</summary>
    property Pid: Cardinal read FPid;
    /// <summary>Exit code once Wait returned True; -1 after KillTree.</summary>
    property ExitCode: Integer read FExitCode;
    /// <summary>True after KillTree.</summary>
    property Killed: Boolean read FKilled;
    /// <summary>Milliseconds since Start (frozen when the child ended).</summary>
    property ElapsedMs: Int64 read GetElapsedMs;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  DLT.JobAtoms;

const
  JOB_LIMIT_KILL_ON_CLOSE = $2000;
  JOB_INFO_BASIC_ACCOUNTING = 1;
  JOB_INFO_PROCESS_IDS = 3;
  MAX_JOB_PIDS = 1024;
  JOB_INFO_EXTENDED_LIMIT = 9;
  KILL_REAP_MS = 10000;
  TREE_SLICE_MS = 50;

type
  TIoCounters = record
    ReadOperationCount, WriteOperationCount, OtherOperationCount: UInt64;
    ReadTransferCount, WriteTransferCount, OtherTransferCount: UInt64;
  end;

  TJobBasicLimit = record
    PerProcessUserTimeLimit: Int64;
    PerJobUserTimeLimit: Int64;
    LimitFlags: DWORD;
    MinimumWorkingSetSize: NativeUInt;
    MaximumWorkingSetSize: NativeUInt;
    ActiveProcessLimit: DWORD;
    Affinity: NativeUInt;
    PriorityClass: DWORD;
    SchedulingClass: DWORD;
  end;

  TJobExtendedLimit = record
    BasicLimitInformation: TJobBasicLimit;
    IoInfo: TIoCounters;
    ProcessMemoryLimit: NativeUInt;
    JobMemoryLimit: NativeUInt;
    PeakProcessMemoryUsed: NativeUInt;
    PeakJobMemoryUsed: NativeUInt;
  end;

  TJobPids = record
    Assigned, Listed: DWORD;
    Ids: array[0..MAX_JOB_PIDS - 1] of NativeUInt;
  end;

  TJobBasicAccounting = record
    TotalUserTime: Int64;
    TotalKernelTime: Int64;
    ThisPeriodTotalUserTime: Int64;
    ThisPeriodTotalKernelTime: Int64;
    TotalPageFaultCount: DWORD;
    TotalProcesses: DWORD;
    ActiveProcesses: DWORD;
    TotalTerminatedProcesses: DWORD;
  end;

function CreateJobObjectW(lpJobAttributes: Pointer; lpName: PWideChar): THandle; stdcall; external kernel32;
function SetInformationJobObject(hJob: THandle; JobObjectInfoClass: Integer; lpJobObjectInfo: Pointer;
  cbJobObjectInfoLength: DWORD): BOOL; stdcall; external kernel32;
function QueryInformationJobObject(hJob: THandle; JobObjectInfoClass: Integer; lpJobObjectInfo: Pointer;
  cbJobObjectInfoLength: DWORD; lpReturnLength: PDWORD): BOOL; stdcall; external kernel32;
function AssignProcessToJobObject(hJob, hProcess: THandle): BOOL; stdcall; external kernel32;
function TerminateJobObject(hJob: THandle; uExitCode: UINT): BOOL; stdcall; external kernel32;

function OpenInheritable(const pPath: string; pAccess, pDisposition: DWORD): THandle;
var
  Sa: TSecurityAttributes;
begin
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  Result:= CreateFile(PChar(pPath), pAccess, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, @Sa,
    pDisposition, 0, 0);
  if Result = INVALID_HANDLE_VALUE then RaiseLastOSError;
end;

function OpenOut(const pPath: string): THandle;
begin
  if pPath = '' then Exit(OpenInheritable('NUL', GENERIC_WRITE, OPEN_EXISTING));
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  Result:= OpenInheritable(pPath, GENERIC_WRITE, CREATE_ALWAYS);
end;

{ TDLBChild }

class constructor TDLBChild.Create;
begin
  GLock:= TCriticalSection.Create;
  GLive:= TList<TDLBChild>.Create;
end;

class destructor TDLBChild.Destroy;
begin
  GLive.Free;
  GLock.Free;
end;

class procedure TDLBChild.Close;
begin
  GLock.Enter;
  try
    GClosed:= True;
  finally
    GLock.Leave;
  end;
end;

class function TDLBChild.Closed: Boolean;
begin
  GLock.Enter;
  try
    Result:= GClosed;
  finally
    GLock.Leave;
  end;
end;

function TDLBChild.JobPids: TArray<Cardinal>;
var
  P: TJobPids;
begin
  Result:= nil;
  P.Listed:= 0;
  { more than fit = ERROR_MORE_DATA, and those that fit are there }
  if (FJob = 0) or not QueryInformationJobObject(FJob, JOB_INFO_PROCESS_IDS, @P, SizeOf(P), nil) and (GetLastError <> ERROR_MORE_DATA) then Exit;
  for var I: Integer:= 0 to Integer(P.Listed) - 1 do Result:= Result + [Cardinal(P.Ids[I])];
end;

class function TDLBChild.LivePids: TArray<Cardinal>;
begin
  Result:= nil;
  GLock.Enter;
  try
    for var C: TDLBChild in GLive do Result:= Result + C.JobPids;
  finally
    GLock.Leave;
  end;
end;

class procedure TDLBChild.KillAll;
begin
  GLock.Enter;
  try
    for var C: TDLBChild in GLive do
      if C.FJob <> 0 then
      begin
        C.FKilled:= True;
        TerminateJobObject(C.FJob, Cardinal(-1));
      end;
  finally
    GLock.Leave;
  end;
end;

destructor TDLBChild.Destroy;
begin
  GLock.Enter;
  try
    GLive.Remove(Self); { KillAll must not meet a closed handle }
  finally
    GLock.Leave;
  end;
  if FJob <> 0 then CloseHandle(FJob); { KILL_ON_JOB_CLOSE: whatever the child left running dies here }
  if FProcessHandle <> 0 then CloseHandle(FProcessHandle);
  inherited;
end;

class function TDLBChild.ReadLog(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then Exit('');
  var S: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    var B: TBytes;
    SetLength(B, S.Size);
    if Length(B) > 0 then S.ReadBuffer(B[0], Length(B));
    { TEncoding.UTF8 raises on a wrong byte; without that flag Windows puts U+FFFD in its place }
    var Lenient: TEncoding:= TMBCSEncoding.Create(CP_UTF8, 0, 0);
    try
      Result:= Lenient.GetString(B);
    finally
      Lenient.Free;
    end;
  finally
    S.Free;
  end;
end;

class function TDLBChild.FindOnPath(const pName: string): string;
var
  Buf : array[0..MAX_PATH] of Char;
  Part: PChar;
begin
  if TFile.Exists(pName) then Exit(TPath.GetFullPath(pName));
  if SearchPath(nil, PChar(pName), nil, Length(Buf), Buf, Part) = 0 then Exit('');
  Result:= Buf;
end;

class function TDLBChild.QuoteArg(const pArg: string): string;
var
  NeedsQuotes: Boolean;
  Slashes    : Integer;
begin
  NeedsQuotes:= pArg = '';
  for var C: Char in pArg do
    if (C <= ' ') or (C = '"') then NeedsQuotes:= True;
  if not NeedsQuotes then Exit(pArg);
  Result:= '"';
  Slashes:= 0;
  for var C: Char in pArg do
  begin
    if C = '\' then
    begin
      Inc(Slashes);
      Continue;
    end;
    if C = '"' then Result:= Result + StringOfChar('\', Slashes * 2 + 1) + '"'
    else Result:= Result + StringOfChar('\', Slashes) + C;
    Slashes:= 0;
  end;
  Result:= Result + StringOfChar('\', Slashes * 2) + '"';
end;

procedure TDLBChild.Start(const pExe: string; const pArgs: array of string; const pWorkDir, pOutPath, pErrPath: string);
var
  Si   : TStartupInfo;
  Pi   : TProcessInformation;
  Limit: TJobExtendedLimit;
begin
  var Exe: string:= FindOnPath(pExe);
  if Exe = '' then raise EOSError.CreateFmt('DLB.Spawn: executable not found: %s', [pExe]);
  var CmdLine: string:= QuoteArg(Exe);
  for var A: string in pArgs do CmdLine:= CmdLine + ' ' + QuoteArg(A);
  GLock.Enter;
  try
    if GClosed then raise EDLBStopped.Create('the run was stopped; not started: ' + CmdLine);
    FJob:= CreateJobObjectW(nil, nil);
    if FJob = 0 then RaiseLastOSError;
    GLive.Add(Self);
  finally
    GLock.Leave;
  end;
  Limit:= Default(TJobExtendedLimit);
  Limit.BasicLimitInformation.LimitFlags:= JOB_LIMIT_KILL_ON_CLOSE;
  if not SetInformationJobObject(FJob, JOB_INFO_EXTENDED_LIMIT, @Limit, SizeOf(Limit)) then RaiseLastOSError;
  var HIn: THandle:= INVALID_HANDLE_VALUE;
  var HErr: THandle:= INVALID_HANDLE_VALUE;
  var HOut: THandle:= OpenOut(pOutPath);
  try
    HErr:= OpenOut(pErrPath);
    HIn:= OpenInheritable('NUL', GENERIC_READ, OPEN_EXISTING);
    Si:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HIn;
    Si.hStdOutput:= HOut;
    Si.hStdError:= HErr;
    UniqueString(CmdLine); { CreateProcessW may write into the buffer }
    FSw:= TStopwatch.StartNew;
    if not CreateProcess(PChar(Exe), PChar(CmdLine), nil, nil, True, CREATE_SUSPENDED or CREATE_NO_WINDOW, nil,
      if pWorkDir = '' then nil else PChar(pWorkDir), Si, Pi) then RaiseLastOSError;
    FProcessHandle:= Pi.hProcess;
    FPid:= Pi.dwProcessId;
    if not AssignProcessToJobObject(FJob, Pi.hProcess) then
    begin
      TerminateProcess(Pi.hProcess, Cardinal(-1));
      CloseHandle(Pi.hThread);
      RaiseLastOSError;
    end;
    if FOwnAtoms then TDLJobAtoms.OwnTable(Pi.hProcess); { refused = this driver runs below such a job already }
    ResumeThread(Pi.hThread);
    CloseHandle(Pi.hThread);
  finally
    CloseHandle(HOut);
    if HErr <> INVALID_HANDLE_VALUE then CloseHandle(HErr);
    if HIn <> INVALID_HANDLE_VALUE then CloseHandle(HIn);
  end;
end;

function TDLBChild.Wait(pMs: Cardinal): Boolean;
var
  Code: DWORD;
begin
  if FExited then Exit(True);
  if FProcessHandle = 0 then Exit(True);
  if WaitForSingleObject(FProcessHandle, pMs) <> WAIT_OBJECT_0 then Exit(False);
  FSw.Stop;
  FExited:= True;
  if FKilled then FExitCode:= -1
  else if GetExitCodeProcess(FProcessHandle, Code) then FExitCode:= Integer(Code);
  Result:= True;
end;

procedure TDLBChild.WaitTree;
begin
  Wait(INFINITE);
  while ActiveProcesses > 0 do Sleep(TREE_SLICE_MS);
end;

procedure TDLBChild.KillTree;
begin
  if FJob = 0 then Exit;
  FKilled:= True;
  FSw.Stop; { the elapsed time is the time to the kill, not to the reap }
  TerminateJobObject(FJob, Cardinal(-1));
  Wait(KILL_REAP_MS);
end;

function TDLBChild.ActiveProcesses: Integer;
var
  Acc: TJobBasicAccounting;
begin
  if FJob = 0 then Exit(0);
  Acc:= Default(TJobBasicAccounting);
  if not QueryInformationJobObject(FJob, JOB_INFO_BASIC_ACCOUNTING, @Acc, SizeOf(Acc), nil) then Exit(0);
  Result:= Integer(Acc.ActiveProcesses);
end;

function TDLBChild.GetElapsedMs: Int64;
begin
  Result:= FSw.ElapsedMilliseconds;
end;

end.
