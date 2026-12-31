unit DRagLint.Core.JobObject;

{ v0.47: child-process lifecycle guard.
  v1.7 Task 2: MOVED here from DragLint.Plugin.JobObject so the CLI can use it
  too. It was never plugin-specific -- only its first caller was -- and the LSP
  merge proxy needs exactly the same guarantee for the DelphiLSP child it
  spawns. One copy, two callers; a forked second copy would drift.

  The plugin spawns two long-running helper processes -- the engine LSP server
  (drag-lint.exe lsp) and the standalone Graph viewer (drag_lint_graph.exe).
  Both self-terminate on a CLEAN IDE shutdown (the spawn sites TerminateProcess
  them in finalization), but a crash or a Task-Manager kill of the IDE skips
  that finalization and ORPHANS them -- and an orphaned child keeps the project
  index DB open, so a later reindex fails with "used by another process".

  This unit assigns every spawned child to a single Windows Job Object created
  with JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE. The spawning process holds the only
  handle to that job; when it dies for ANY reason -- clean exit, crash, or kill
  -- the OS closes the handle and force-terminates every process still in the
  job. No cooperation from the children is required, which is the entire point:
  cleanup code cannot run in a process that was killed with TerminateProcess,
  and that is precisely the case that orphans children. The children also carry
  a --parent-pid self-exit watcher as belt-and-suspenders.

  ASSIGN BEFORE THE CHILD RUNS. A child assigned after it has already started
  may have spawned grandchildren of its own (DelphiLSP starts Agent0/Agent1),
  and those are outside the job. Callers that care should create the child
  suspended, assign, and only then resume. }

interface

uses
  Winapi.Windows
  ;

/// <summary>Assigns AProcess to the drag-lint kill-on-close job object so the
/// OS force-terminates it when the IDE process exits, crashes, or is killed.
/// Lazily creates the job on first call. No-op for a 0/invalid handle, and
/// best-effort (a failed assignment is swallowed, e.g. a child already in an
/// incompatible job on pre-Win8 -- the --parent-pid watcher still covers it).</summary>
/// <param name="AProcess"><!-- drag-lint:auto type -->THandle</param>
/// <remarks>
/// Thread-safety: call from the main (IDE) thread, like the spawn sites.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Common.RefreshProjectIndex (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.RuleWatch.TWatcher.RunAgain (DRagLint.CLI.RuleWatch.pas), [drag-lint]DRagLint.Format.Method.RunFormatter (DRagLint.Format.Method.pas), [drag-lint]DRagLint.LSP.Proxy.RunLspProxy (DRagLint.LSP.Proxy.pas), [drag-lint]DRagLint.LSP.VerifyClient.TLspVerifyClient.Start (DRagLint.LSP.VerifyClient.pas), [dclDragLintWizard]DragLint.Plugin.GraphWindow.TDragLintGraphFrame.LaunchViewer (DragLint.Plugin.GraphWindow.pas), [dclDragLintWizard]DragLint.Plugin.LspClient.TDragLintLspClient.Start/2 (DragLint.Plugin.LspClient.pas)</para>
/// <para>Calls: AssignProcessToJobObject, DRagLint.Core.JobObject.EnsureJob</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.JobObject.EnsureJob"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AssignToDragLintJob(AProcess: THandle);

/// <summary>Starts a program that inherits its three standard handles and nothing else.</summary>
/// <param name="pApp">lpApplicationName; nil = the first word of the command line.</param>
/// <param name="pCmdLine">The command line, in a buffer that Windows may write to.</param>
/// <param name="pFlags">Creation flags, such as CREATE_NO_WINDOW or CREATE_SUSPENDED.</param>
/// <param name="pStartup">With STARTF_USESTDHANDLES. A handle may stand in it twice, be 0, or be not inheritable.</param>
/// <param name="pProcess">The started process; the caller closes its two handles.</param>
/// <param name="pJob">A job the process belongs to from its first moment (2.17); 0 = none. Tied afterwards, also a suspended one, it outlives a
/// parent that is killed between the two calls. Where Windows does not know this, it starts outside the job: ask IsInJob.</param>
/// <returns>False when it did not start; GetLastError tells why.</returns>
/// <remarks>Plain CreateProcess with bInheritHandles hands over EVERY inheritable handle of this process, also the write end of the pipe
/// of a command that another thread runs at that moment. A child that lives on then keeps that pipe open, and the reader of that command
/// waits for an end that does not come. So a program with several threads starts its long-lived children with this. Any thread.
/// The child inherits an error mode in which Windows shows no box about a damaged or missing DLL; this process gets its own mode back.</remarks>
function CreateProcessOwnHandles(pApp, pCmdLine: PWideChar; pFlags: DWORD; const pStartup: TStartupInfoW; out pProcess: TProcessInformation;
  pJob: THandle = 0): Boolean;

/// <summary>Is a process in a job?</summary>
/// <param name="pProcess">The process.</param>
/// <param name="pJob">The job.</param>
/// <returns>False also when Windows cannot tell.</returns>
function IsInJob(pProcess, pJob: THandle): Boolean;

implementation

var
  GJob      : THandle = 0;
  GStartLock: TRTLCriticalSection; { one start at a time, see CreateProcessOwnHandles }

function EnsureJob: THandle;
var
  Info: JOBOBJECT_EXTENDED_LIMIT_INFORMATION;
begin
  if GJob = 0 then
  begin
    GJob:= CreateJobObject(nil, nil);
    if GJob <> 0 then
    begin
      FillChar(Info, SizeOf(Info), 0);
      Info.BasicLimitInformation.LimitFlags:= JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
      SetInformationJobObject(GJob, JobObjectExtendedLimitInformation, @Info, SizeOf(Info));
    end;
  end;
  Result:= GJob;
end;

procedure AssignToDragLintJob(AProcess: THandle);
var
  Job: THandle;
begin
  if (AProcess = 0) or (AProcess = INVALID_HANDLE_VALUE) then Exit;
  Job:= EnsureJob;
  if Job = 0 then Exit;
  AssignProcessToJobObject(Job, AProcess); { best-effort }
end;

function IsInJob(pProcess, pJob: THandle): Boolean;
var
  Answer: array[0..SizeOf(BOOL) - 1] of ByteBool; { Windows writes a BOOL of four bytes, the RTL declares one byte }
begin
  ZeroMemory(@Answer, SizeOf(Answer));
  Result:= IsProcessInJob(pProcess, pJob, Answer[0]) and Answer[0];
end;

function CreateProcessWithList(pApp, pCmdLine: PWideChar; pFlags: DWORD; const pStartup: TStartupInfoW; pJob: THandle;
  out pProcess: TProcessInformation): Boolean;
const
  ATTRIBUTE_JOB_LIST = $0002000D; { PROC_THREAD_ATTRIBUTE_JOB_LIST, Windows 10 and later }
  MOST_ATTRIBUTES = 2;
  ATTRIBUTE_HANDLE_LIST = $00020002; { PROC_THREAD_ATTRIBUTE_HANDLE_LIST, not declared by the RTL }
type
  TStartupInfoWithList = record
    Info: TStartupInfoW;
    List: PProcThreadAttributeList;
  end;
var
  WithList: TStartupInfoWithList;
  Handles : array[0..2] of THandle;
  Count   : Integer;
  Size    : NativeUInt;
  Error   : DWORD;

  { Windows refuses a list that holds a handle twice or one that cannot be inherited. }
  procedure Add(pHandle: THandle);
  var
    Flags: DWORD;
  begin
    if (pHandle = 0) or (pHandle = INVALID_HANDLE_VALUE) or not GetHandleInformation(pHandle, Flags) or (Flags and HANDLE_FLAG_INHERIT = 0) then Exit;
    for var I: Integer:= 0 to Count - 1 do
      if Handles[I] = pHandle then Exit;
    Handles[Count]:= pHandle;
    Inc(Count);
  end;

begin
  ZeroMemory(@pProcess, SizeOf(pProcess));
  Count:= 0;
  Add(pStartup.hStdInput);
  Add(pStartup.hStdOutput);
  Add(pStartup.hStdError);
  if (Count = 0) and (pJob = 0) then Exit(CreateProcessW(pApp, pCmdLine, nil, nil, False, pFlags, nil, nil, pStartup, pProcess));  // dl:ok taint-command-injection@7b45 -- REVIEWED 2026-12-25 CALLVIEW28: the caller builds and checks the command line; this only limits the inherited handles and starts no shell
  WithList.Info:= pStartup;
  WithList.Info.cb:= SizeOf(WithList);
  Size:= 0;
  InitializeProcThreadAttributeList(PProcThreadAttributeList(nil), MOST_ATTRIBUTES, 0, Size); { tells the size }
  GetMem(WithList.List, Size);
  try
    Result:= InitializeProcThreadAttributeList(WithList.List, MOST_ATTRIBUTES, 0, Size);
    if Result then
    begin
      { an older Windows refuses this one; the caller then ties the process itself }
      if pJob <> 0 then UpdateProcThreadAttribute(WithList.List, 0, ATTRIBUTE_JOB_LIST, @pJob, SizeOf(pJob), nil, PSIZE_T(nil)^);
      Result:= ((Count = 0) or UpdateProcThreadAttribute(WithList.List, 0, ATTRIBUTE_HANDLE_LIST, @Handles, Count * SizeOf(THandle), nil, PSIZE_T(nil)^ { reserved: must be nil }))
        and CreateProcessW(pApp, pCmdLine, nil, nil, Count > 0, pFlags or EXTENDED_STARTUPINFO_PRESENT, nil, nil, WithList.Info, pProcess);  // dl:ok taint-command-injection@ea2e -- REVIEWED 2026-12-25 CALLVIEW28: the caller builds and checks the command line; this only limits the inherited handles and starts no shell
      Error:= GetLastError; { before the clean-up, which can replace it }
      DeleteProcThreadAttributeList(WithList.List);
      SetLastError(Error);
    end;
  finally
    Error:= GetLastError;
    FreeMem(WithList.List);
    SetLastError(Error);
  end;
end;

{ The child inherits the error mode of the PROCESS, so it is set for the length of the start. One start at a time: two that overlap would
  give the later one the quiet mode as "its own" and leave this process in it. }
function CreateProcessOwnHandles(pApp, pCmdLine: PWideChar; pFlags: DWORD; const pStartup: TStartupInfoW; out pProcess: TProcessInformation;
  pJob: THandle): Boolean;
const
  NO_BOXES = SEM_FAILCRITICALERRORS or SEM_NOOPENFILEERRORBOX;
begin
  EnterCriticalSection(GStartLock);
  try
    var OldMode: UINT:= SetErrorMode(NO_BOXES);
    SetErrorMode(OldMode or NO_BOXES);
    Result:= CreateProcessWithList(pApp, pCmdLine, pFlags, pStartup, pJob, pProcess);
    var Error: DWORD:= GetLastError; { the caller asks for it }
    SetErrorMode(OldMode);
    SetLastError(Error);
  finally
    LeaveCriticalSection(GStartLock);
  end;
end;

{ Intentionally NO finalization that closes GJob: closing it would kill the
  children, but on a clean unload the spawn sites already TerminateProcess them.
  When the IDE process truly exits, the OS closes GJob for us and kill-on-close
  fires -- which is exactly the crash/kill case we are guarding. }

initialization
  InitializeCriticalSection(GStartLock);

finalization
  DeleteCriticalSection(GStartLock);

end.
