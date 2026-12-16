unit DLT.T4cs2.Common;

/// <summary>Shared helpers of the t4cs2 twins (DTEST4C slice 2, 1.69): an engine child that RUNS IN THE BACKGROUND and can be killed from outside (the runners' Start-Process -PassThru + Stop-Process / Process.Kill), and the two lock-file holds the one-writer-lock runners play (an exclusive hold, a delete-pending hold).</summary>
/// <remarks>TDLProcess.Run is run-to-completion; the kill and the observe-while-running runners need the child handle. TT4Proc puts the child into a Job Object with KILL_ON_JOB_CLOSE, so even a test that raises leaves no child behind: the destructor terminates the whole tree. Output goes to files opened with every share mode, so a test can read the log while the child still writes it. An environment hook (DRAGLINT_TEST_*) is passed in the CHILD's environment block only; this process's environment is never touched.</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common;

type
  /// <summary>One background child (an engine) with its stdout / stderr in files.</summary>
  TT4Proc = class
  strict private
    FJob: THandle;
    FProc: THandle;
  public
    /// <summary>Starts the child at once.</summary>
    /// <param name="pExe">Full path of the executable.</param>
    /// <param name="pArgs">The arguments (quoted by TDLProcess.QuoteArg).</param>
    /// <param name="pWork">Working folder of the child.</param>
    /// <param name="pOutPath">File that receives stdout.</param>
    /// <param name="pErrPath">File that receives stderr.</param>
    /// <param name="pEnv">Extra environment entries of the child, each NAME=value.</param>
    /// <exception cref="EOSError">CreateProcess or the job set-up failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWork, pOutPath, pErrPath: string; const pEnv: array of string);
    /// <summary>Terminates the whole job (the child and its descendants) when it still runs.</summary>
    destructor Destroy; override;
    /// <summary>Whether the child has ended.</summary>
    /// <returns>True when it has exited.</returns>
    function HasExited: Boolean;
    /// <summary>Waits for the child to end.</summary>
    /// <param name="pMs">Longest wait in milliseconds.</param>
    /// <returns>True when it ended inside the wait.</returns>
    function WaitMs(pMs: Cardinal): Boolean;
    /// <summary>The exit code of an ended child.</summary>
    /// <returns>The code; -1 while it still runs.</returns>
    function ExitCode: Integer;
    /// <summary>Kills the child and its descendants (no clean exit, no _Halt0) and waits for the end.</summary>
    procedure Kill;
  end;

/// <summary>Reads a file another process still writes (every share mode).</summary>
/// <param name="pPath">The file.</param>
/// <returns>Its bytes; empty when the file does not exist yet.</returns>
function T4ReadShared(const pPath: string): TBytes;

/// <summary>The runners' [IO.File]::Open(path, OpenOrCreate, ReadWrite, None): an exclusive hold of a lock file.</summary>
/// <param name="pPath">The lock file.</param>
/// <returns>The handle; close it with T4Release.</returns>
/// <exception cref="EOSError">The file could not be opened.</exception>
function T4HoldExclusive(const pPath: string): THandle;

/// <summary>The runners' New-PendingDelete: a scanner handle stays open with delete sharing while the holder handle opened DELETE_ON_CLOSE is closed, so the file is delete-PENDING (CreateFile answers ACCESS_DENIED).</summary>
/// <param name="pPath">The lock file.</param>
/// <returns>The scanner handle; close it with T4Release to finish the delete.</returns>
/// <exception cref="EOSError">A handle could not be opened.</exception>
function T4PendingDelete(const pPath: string): THandle;

/// <summary>Closes a handle made by T4HoldExclusive or T4PendingDelete and clears it.</summary>
/// <param name="pHandle">The handle; 0 is accepted.</param>
procedure T4Release(var pHandle: THandle);

/// <summary>Maps a folder to a free drive letter (the `subst` shape, DefineDosDevice) so a child prints SHORT paths whatever the length of the scratch root is.</summary>
/// <param name="pFolder">The folder to map.</param>
/// <returns>The drive, like 'Q:'.</returns>
/// <exception cref="EOSError">No free letter, or the mapping failed.</exception>
/// <remarks>The mapping is per logon session: always pair it with T4UnmapDrive in a finally.</remarks>
function T4MapDrive(const pFolder: string): string;

/// <summary>Removes the mapping made by T4MapDrive.</summary>
/// <param name="pDrive">The drive, like 'Q:'.</param>
/// <param name="pFolder">The folder it was mapped to.</param>
procedure T4UnmapDrive(const pDrive, pFolder: string);

/// <summary>Writes the fixture of the project_tag runners: appA.pas, appB.pas, libL.pas (one tiny unit each) and the two projects appAlphaApp.dpr (uses uA) and appBetaApp.dpr (uses uB).</summary>
/// <param name="pFx">The scratch folder.</param>
procedure T4WriteTagFixture(pFx: TC4Fx);

/// <summary>Writes p\<pProg>.dpr (uses <pUnit>) and p\<pUnit>.pas (one empty procedure Touch): the fixture of the lock runners.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pProg">Program name.</param>
/// <param name="pUnit">Unit name.</param>
procedure T4WriteTinyProject(pFx: TC4Fx; const pProg, pUnit: string);

/// <summary>The project_tag stamp of an index DB (`SELECT value FROM schema_meta WHERE key = 'project_tag'`).</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The index DB.</param>
/// <returns>The stamp; empty when there is none.</returns>
function T4TagOf(pFx: TC4Fx; const pDb: string): string;

implementation

uses
  Winapi.Windows,
  System.Classes,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  JOB_KILL_ON_CLOSE = $00002000;
  JOB_EXTENDED_CLASS = 9;
  KILL_WAIT_MS = 15000;
  LAST_LETTER = 25;  { Z }
  FIRST_LETTER = 3;  { D: A..C stay untouched }

type
  TT4IoCounters = record
    Counts: array[0..5] of UInt64;
  end;

  TT4JobBasic = record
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

  TT4JobExtended = record
    Basic: TT4JobBasic;
    Io: TT4IoCounters;
    ProcessMemoryLimit: NativeUInt;
    JobMemoryLimit: NativeUInt;
    PeakProcessMemoryUsed: NativeUInt;
    PeakJobMemoryUsed: NativeUInt;
  end;

function CreateJobObjectW(lpJobAttributes: PSecurityAttributes; lpName: PWideChar): THandle; stdcall; external kernel32;
function SetInformationJobObject(hJob: THandle; pClass: Integer; lpInfo: Pointer; cbInfo: DWORD): BOOL; stdcall; external kernel32;
function AssignProcessToJobObject(hJob, hProcess: THandle): BOOL; stdcall; external kernel32;
function TerminateJobObject(hJob: THandle; uExitCode: UINT): BOOL; stdcall; external kernel32;

function OpenShared(const pPath: string; pAccess, pDisposition: DWORD; pInherit: Boolean): THandle;
begin
  var Sa: TSecurityAttributes:= Default(TSecurityAttributes);
  Sa.nLength:= SizeOf(Sa);
  Sa.bInheritHandle:= pInherit;
  Result:= CreateFile(PChar(pPath), pAccess, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, @Sa, pDisposition, FILE_ATTRIBUTE_NORMAL, 0);
  if Result = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
end;

function EnvBlock(const pExtra: array of string): string;
begin
  Result:= '';
  var Cur: PChar:= GetEnvironmentStrings;
  try
    var P: PChar:= Cur;
    while P^ <> #0 do
    begin
      var S: string:= P;
      Result:= Result + S + #0;
      Inc(P, S.Length + 1);
    end;
  finally
    FreeEnvironmentStrings(Cur);
  end;
  for var E: string in pExtra do
    Result:= Result + E + #0;
  Result:= Result + #0;
end;

constructor TT4Proc.Create(const pExe: string; const pArgs: array of string; const pWork, pOutPath, pErrPath: string; const pEnv: array of string);
begin
  inherited Create;
  FJob:= CreateJobObjectW(nil, nil);
  if FJob = 0 then
    RaiseLastOSError;
  var Limit: TT4JobExtended:= Default(TT4JobExtended);
  Limit.Basic.LimitFlags:= JOB_KILL_ON_CLOSE;
  if not SetInformationJobObject(FJob, JOB_EXTENDED_CLASS, @Limit, SizeOf(Limit)) then
    RaiseLastOSError;
  var CmdLine: string:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do
    CmdLine:= CmdLine + ' ' + TDLProcess.QuoteArg(A);
  UniqueString(CmdLine);
  var Env: string:= EnvBlock(pEnv);
  var HOut: THandle:= OpenShared(pOutPath, GENERIC_WRITE, CREATE_ALWAYS, True);
  var HErr: THandle:= INVALID_HANDLE_VALUE;
  var HIn: THandle:= INVALID_HANDLE_VALUE;
  try
    HErr:= OpenShared(pErrPath, GENERIC_WRITE, CREATE_ALWAYS, True);
    HIn:= OpenShared('NUL', GENERIC_READ, OPEN_EXISTING, True);
    var Si: TStartupInfo:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HIn;
    Si.hStdOutput:= HOut;
    Si.hStdError:= HErr;
    var Pi: TProcessInformation:= Default(TProcessInformation);
    if not CreateProcess(PChar(pExe), PChar(CmdLine), nil, nil, True, CREATE_SUSPENDED or CREATE_NO_WINDOW or CREATE_UNICODE_ENVIRONMENT,
      PChar(Env), PChar(pWork), Si, Pi) then
      RaiseLastOSError;
    FProc:= Pi.hProcess;
    TDLProcess.NoteSpawn;
    AssignProcessToJobObject(FJob, FProc);
    ResumeThread(Pi.hThread);
    CloseHandle(Pi.hThread);
  finally
    CloseHandle(HOut);
    if HErr <> INVALID_HANDLE_VALUE then
      CloseHandle(HErr);
    if HIn <> INVALID_HANDLE_VALUE then
      CloseHandle(HIn);
  end;
end;

destructor TT4Proc.Destroy;
begin
  if FProc <> 0 then
  begin
    if not HasExited then
      Kill;
    CloseHandle(FProc);
  end;
  if FJob <> 0 then
    CloseHandle(FJob);
  inherited;
end;

function TT4Proc.HasExited: Boolean;
begin
  Result:= WaitForSingleObject(FProc, 0) <> WAIT_TIMEOUT;
end;

function TT4Proc.WaitMs(pMs: Cardinal): Boolean;
begin
  Result:= WaitForSingleObject(FProc, pMs) <> WAIT_TIMEOUT;
end;

function TT4Proc.ExitCode: Integer;
begin
  var Code: DWORD:= 0;
  Result:= -1;
  if HasExited and GetExitCodeProcess(FProc, Code) then
    Result:= Integer(Code);
end;

procedure TT4Proc.Kill;
begin
  TerminateJobObject(FJob, Cardinal(-1));
  WaitForSingleObject(FProc, KILL_WAIT_MS);
end;

function T4ReadShared(const pPath: string): TBytes;
begin
  Result:= nil;
  if not FileExists(pPath) then
    Exit;
  var Fs: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, Fs.Size);
    if Length(Result) > 0 then
      Fs.ReadBuffer(Result[0], Length(Result));
  finally
    Fs.Free;
  end;
end;

function T4HoldExclusive(const pPath: string): THandle;
begin
  Result:= CreateFile(PChar(pPath), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if Result = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
end;

function T4PendingDelete(const pPath: string): THandle;
begin
  Result:= OpenShared(pPath, GENERIC_READ or GENERIC_WRITE, OPEN_ALWAYS, False);
  var Sa: TSecurityAttributes:= Default(TSecurityAttributes);
  Sa.nLength:= SizeOf(Sa);
  var Holder: THandle:= CreateFile(PChar(pPath), GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, @Sa,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL or FILE_FLAG_DELETE_ON_CLOSE, 0);
  if Holder = INVALID_HANDLE_VALUE then
  begin
    CloseHandle(Result);
    RaiseLastOSError;
  end;
  CloseHandle(Holder);
end;

procedure T4Release(var pHandle: THandle);
begin
  if (pHandle <> 0) and (pHandle <> INVALID_HANDLE_VALUE) then
    CloseHandle(pHandle);
  pHandle:= 0;
end;


function TinyUnit(const pName, pProc: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'procedure ' + pProc + ';'#10'implementation'#10'procedure ' + pProc + ';'#10'begin'#10'end;'#10'end.'#10;
end;

procedure T4WriteTagFixture(pFx: TC4Fx);
begin
  pFx.Put('app\uA.pas', TinyUnit('uA', 'Go'));
  pFx.Put('app\uB.pas', TinyUnit('uB', 'Stop'));
  pFx.Put('lib\uL.pas', TinyUnit('uL', 'Lib'));
  pFx.Put('app\AlphaApp.dpr', 'program AlphaApp;'#10'uses'#10'  uA in ''uA.pas'';'#10'begin'#10'end.'#10);
  pFx.Put('app\BetaApp.dpr', 'program BetaApp;'#10'uses'#10'  uB in ''uB.pas'';'#10'begin'#10'end.'#10);
end;

procedure T4WriteTinyProject(pFx: TC4Fx; const pProg, pUnit: string);
begin
  pFx.Put('p\' + pProg + '.dpr', 'program ' + pProg + ';'#10'uses'#10'  ' + pUnit + ' in ''' + pUnit + '.pas'';'#10'begin'#10'end.'#10);
  pFx.Put('p\' + pUnit + '.pas', TinyUnit(pUnit, 'Touch'));
end;

function T4TagOf(pFx: TC4Fx; const pDb: string): string;
begin
  var R: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT value FROM schema_meta WHERE key = ''project_tag''');
  Result:= (if R.Count = 0 then '' else R.Cell(0, 'value'));
end;


function T4MapDrive(const pFolder: string): string;
begin
  var Used: DWORD:= GetLogicalDrives;
  for var L: Integer:= LAST_LETTER downto FIRST_LETTER do
    if (Used and (DWORD(1) shl L)) = 0 then
    begin
      var Drive: string:= Char(Ord('A') + L) + ':';
      if DefineDosDevice(0, PChar(Drive), PChar(pFolder)) then
        Exit(Drive);
    end;
  raise EOSError.Create('no free drive letter for the short-path mapping');
end;

procedure T4UnmapDrive(const pDrive, pFolder: string);
begin
  DefineDosDevice(DDD_REMOVE_DEFINITION or DDD_EXACT_MATCH_ON_REMOVE, PChar(pDrive), PChar(pFolder));
end;

end.