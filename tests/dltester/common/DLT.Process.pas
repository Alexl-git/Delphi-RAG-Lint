unit DLT.Process;

/// <summary>Process route (PLAN-DTEST 3.3 DLTest.Process): the ONLY place the harness
/// spawns a child -- the black-box drag-lint.exe, dcc64, cmd. One Job Object per call, so
/// a timeout kills the whole tree (the 1.61 orphan lessons).</summary>
/// <remarks>stdout / stderr go to two temp files (no pipe-reader threads, no deadlock on a
/// chatty child) and are read back as UTF-8. The child inherits this process's
/// environment; set a variable with SetEnvironmentVariable before the call and clear it
/// after. Thread-safe: every call owns its handles and files.</remarks>

interface

uses
  System.SysUtils,
  System.Diagnostics;

const
  /// <summary>Default hard limit of one child: 10 minutes.</summary>
  DLT_DEFAULT_TIMEOUT_MS = 600000;

type
  /// <summary>A handle of a running child was closed by other code of the tester: the child was ended or its result is unknown.</summary>
  EDLLostChild = class(Exception);

  /// <summary>What one child process produced.</summary>
  TDLProcResult = record
    /// <summary>The child's exit code; -1 when it was killed on timeout.</summary>
    ExitCode: Integer;
    /// <summary>stdout, decoded as UTF-8.</summary>
    StdOut: string;
    /// <summary>stderr, decoded as UTF-8.</summary>
    StdErr: string;
    /// <summary>Wall time in milliseconds.</summary>
    ElapsedMs: Int64;
    /// <summary>True when the timeout fired and the job (child + descendants) was terminated.</summary>
    TimedOut: Boolean;
    /// <summary>CPU time (user + kernel) of the child process itself in milliseconds, from GetProcessTimes; 0 when unreadable (the CPU-ratio guards read this, as $p.TotalProcessorTime).</summary>
    CpuMs: Int64;
    /// <summary>StdOut followed by StdErr, the shape of a `2&gt;&amp;1` capture.</summary>
    /// <returns>The two texts concatenated.</returns>
    function Both: string;
  end;

  /// <summary>Test-battery integrity guard (FATALGUARD25): an engine run of a findings verb (lint, lint-all,
  /// query) that CRASHED must fail the test, never read as "no findings".</summary>
  /// <remarks>Lesson TAINTGUARD26: an engine build that died in lint-all (FATAL ERegularExpressionError, exit 3,
  /// 0 findings) made every "finding must be ABSENT" check pass vacuously. A crash is: a stderr line starting
  /// 'FATAL:' (except the usage error 'Unknown argument'), or --json output that is not JSON. A test whose
  /// subject IS a crash opts in with pAllowCrash on Run / RunInProc / RunStdIn.
  /// FLAKY316: an engine that ends with exit code 0 and writes nothing, neither result nor message, is one that was ended from
  /// outside. Asked of the verbs that always write (index, lint, lint-all, query, sql); others print rows only and can have none.</remarks>
  TDLCrashGuard = class
  public
    /// <summary>Why a run counts as a crash, or '' when it does not.</summary>
    /// <param name="pArgs">The verb and its arguments (the engine's, without the exe).</param>
    /// <param name="pExitCode">The exit code of the run.</param>
    /// <param name="pStdOut">Captured stdout.</param>
    /// <param name="pStdErr">Captured stderr.</param>
    /// <param name="pWorkDir">The run's working folder, for a relative --output path; '' = the current folder.</param>
    /// <returns>A one-line reason, '' for a healthy run or a verb the guard does not cover.</returns>
    /// <remarks>With --output FILE (or --out / --report) the engine writes the JSON to FILE and leaves stdout empty, so the
    /// FILE is judged: a missing, empty or non-JSON file is a crash like empty stdout is.</remarks>
    class function CrashReason(const pArgs: array of string; pExitCode: Integer; const pStdOut, pStdErr: string; const pWorkDir: string = ''): string;
    /// <summary>Why a run is no result although it ended with exit code 0: it wrote nothing at all.</summary>
    /// <param name="pArgs">As CrashReason, any verb.</param>
    /// <param name="pExitCode">As CrashReason.</param>
    /// <param name="pStdOut">As CrashReason.</param>
    /// <param name="pStdErr">As CrashReason.</param>
    /// <param name="pWorkDir">As CrashReason.</param>
    /// <returns>One line; '' for any other exit code, any text on either stream, an --output file with content, and any verb
    /// but index, lint, lint-all, query and sql: those always write.</returns>
    class function SilentReason(const pArgs: array of string; pExitCode: Integer; const pStdOut, pStdErr: string; const pWorkDir: string = ''): string;
    /// <summary>Fails the running test when CrashReason is not empty.</summary>
    /// <param name="pArgs">As CrashReason.</param>
    /// <param name="pExitCode">As CrashReason.</param>
    /// <param name="pStdOut">As CrashReason.</param>
    /// <param name="pStdErr">As CrashReason.</param>
    /// <param name="pWorkDir">As CrashReason.</param>
    /// <exception cref="ETestFailure">The run crashed (DUnitX Assert.Fail).</exception>
    class procedure Verify(const pArgs: array of string; pExitCode: Integer; const pStdOut, pStdErr: string; const pWorkDir: string = '');
  end;

  /// <summary>Spawns one child process with captured output and a hard timeout.</summary>
  TDLProcess = class
  strict private
    class function RunOnce(const pExe: string; const pArgs: array of string; const pStdInPath, pWorkDir: string; pTimeoutMs: Cardinal;
      pAllowCrash: Boolean): TDLProcResult; static;
  public
    /// <summary>Runs pWork with this process at normal priority and puts the old priority back.</summary>
    /// <param name="pWork">Starts the programs whose speed or priority the test judges.</param>
    /// <remarks>A program started by an idle process is idle itself. Below a battery at idle priority on a full machine it can get no processor
    /// time for seconds, and the test would judge the battery.</remarks>
    class procedure AtNormalPriority(const pWork: TProc);
    /// <summary>Runs pExe with pArgs and waits for it (and its job) to end.</summary>
    /// <param name="pExe">Full path of the executable (or a name on PATH, e.g. 'cmd.exe').</param>
    /// <param name="pArgs">Arguments; one with whitespace or a quote is quoted with the MSVC
    /// rules (CommandLineToArgvW), which drag-lint's own Delphi ParamStr reads the same way
    /// for every argument without an embedded quote.</param>
    /// <param name="pWorkDir">Child's current directory ('' = this process's).</param>
    /// <param name="pTimeoutMs">Hard limit; at expiry the whole job is terminated (TimedOut = True).</param>
    /// <returns>Exit code, captured output, elapsed time, timeout flag.</returns>
    /// <exception cref="EOSError">CreateProcess or the job set-up failed.</exception>
    /// <param name="pAllowCrash">False (default): a crashed drag-lint / DLTester child (TDLCrashGuard) fails the test; True for a test whose subject is the crash.</param>
    class function Run(const pExe: string; const pArgs: array of string; const pWorkDir: string = '';
      pTimeoutMs: Cardinal = DLT_DEFAULT_TIMEOUT_MS; pAllowCrash: Boolean = False): TDLProcResult;
    /// <summary>Runs pExe like Run, with its stdin read from a file (the shape of PowerShell's
    /// Start-Process -RedirectStandardInput, used by the lsp / serve / mcp stdio runners).</summary>
    /// <param name="pExe">Full path of the executable (or a name on PATH).</param>
    /// <param name="pArgs">Arguments, quoted as in Run.</param>
    /// <param name="pStdInPath">File the child reads as stdin; '' = NUL (what Run passes).</param>
    /// <param name="pWorkDir">Child's current directory ('' = this process's).</param>
    /// <param name="pTimeoutMs">Hard limit; at expiry the whole job is terminated (TimedOut = True).</param>
    /// <returns>Exit code, captured output, elapsed time, timeout flag.</returns>
    /// <exception cref="EOSError">CreateProcess, the job set-up or opening pStdInPath failed.</exception>
    /// <remarks>The caller owns pStdInPath (writes it before, deletes it after). Run and RunStdIn start a program again, three times at most, that
    /// failed because another Firebird program of the PC stood still (TDLFbTurn.StoodStill); a line on stderr says so. Only while this tester has
    /// the Firebird turn, and never a tester.</remarks>
    class function RunStdIn(const pExe: string; const pArgs: array of string; const pStdInPath: string;
      const pWorkDir: string = ''; pTimeoutMs: Cardinal = DLT_DEFAULT_TIMEOUT_MS; pAllowCrash: Boolean = False): TDLProcResult;  // dl:ok default-parameter@0252 -- REVIEWED 2026-12-06 DTEST4F: the defaults mirror TDLProcess.Run beside it (a test harness; every caller is rebuilt with it)
    /// <summary>Why a child never ran: a line naming the loader status 0xC000007B / 0xC0000135, so a red twin does not send the reader into the engine for a process that never started.</summary>
    /// <param name="pExe">The executable.</param>
    /// <param name="pExitCode">Its exit code.</param>
    /// <returns>The line, '' for every other exit code. Run appends it to StdErr.</returns>
    class function StartFailureHint(const pExe: string; pExitCode: Integer): string;
    /// <summary>Quotes one argument for a Windows command line.</summary>
    /// <param name="pArg">The raw argument.</param>
    /// <returns>pArg unchanged when it has no whitespace or quote and is not empty; else quoted.</returns>
    class function QuoteArg(const pArg: string): string;
    /// <summary>How many children this process has started through Run / RunStdIn or reported with NoteSpawn (DTEST-PARITY
    /// P4: the results logger writes the per-test delta as results.tsv column engine_spawns).</summary>
    /// <returns>The running count; monotonic, thread-safe. A CreateProcess that failed is not counted.</returns>
    class function SpawnCount: Int64;
    /// <summary>The rule ids the per-area rule-disable hook switches off (ABSCTRL26), read from DLTESTER_RULES_OFF on every call.</summary>
    /// <returns>The comma-separated ids, '' when the hook is off.</returns>
    /// <remarks>Test seam for "an absence check needs a positive control": run an area with the rule(s) it tests listed here; every
    /// lint / lint-all call (in-process, TDLEngine exe mode, or a drag-lint child of RunStdIn) then gets `--disable ids`, so an area whose
    /// absence assertions are paired with a control must go RED, and one that stays green is vacuous. Unset in every normal run.
    /// Map: tests\dltester\parity\absence-controls.tsv.</remarks>
    class function RulesOff: string;
    /// <summary>pArgs as the engine will get them: for lint / lint-all with RulesOff set, `--disable ids` appended (merged into an existing --disable value).</summary>
    /// <param name="pArgs">The verb and its arguments, without the exe.</param>
    /// <returns>pArgs unchanged when the hook is off, the verb is not lint / lint-all, or pArgs is empty.</returns>
    class function WithRulesOff(const pArgs: array of string): TArray<string>;
    /// <summary>True while a test asks what a user gets who switched nothing on: WithRulesBefore28 then changes nothing.</summary>
    class var PlainDefaults: Boolean; // dl:ok mutable-global-variable@t171 -- REVIEWED 2026-12-25 PREC28-B: test seam, set and restored by the one fixture that tests the defaults
    /// <summary>pArgs with `--enable` for the rules 2.8, 2.9 and 2.12 switched off (RULES_OFF_SINCE_28, _29, _212): the tests written while they were ON
    /// keep their positive controls, and their 'not reported' checks do not pass on a rule that never ran.</summary>
    /// <param name="pArgs">The verb and its arguments, without the exe.</param>
    /// <returns>pArgs unchanged for any verb but lint / lint-all, with `--enable all`, and while PlainDefaults is set. A rule
    /// that `--disable` names is left out; with `--rule` only a rule of RULES_SPLIT_IN_29 gets its second id.</returns>
    class function WithRulesBefore28(const pArgs: TArray<string>): TArray<string>;
    /// <summary>The answer of a lint / lint-all run as the tests from before 2.9 read it: RULES_SPLIT_IN_29 reported under one
    /// id what now has two, so `maybe-ID` is written as `ID`. An absence check then covers both, as it did.</summary>
    /// <param name="pArgs">The verb and its arguments, without the exe.</param>
    /// <param name="pText">What the run wrote.</param>
    /// <returns>pText unchanged for any other verb and while PlainDefaults is set.</returns>
    class function WithRulesJoined(const pArgs: array of string; const pText: string): string;
    /// <summary>Counts a child that a test started with its own CreateProcess (a reader that closes the pipe early, a kill job):
    /// without it the P4 evidence says the test ran no engine.</summary>
    class procedure NoteSpawn;
    /// <summary>The desktop a child must start on, for STARTUPINFO.lpDesktop.</summary>
    /// <returns>Window station and desktop this thread works on when it is not Default (a body inside TDLGuiApp.OnPrivateDesktop); else an empty string, and the child inherits as before.</returns>
    /// <remarks>A new process does not follow the thread desktop on its own. Run and TDLAsyncProcess set it; a test that calls CreateProcess for a window sets it too.</remarks>
    class function ChildDesktop: string; static;
    /// <summary>Makes every child this thread starts from now on start on a named desktop.</summary>
    /// <param name="pDesktop">Window station and desktop, e.g. WinSta0\x; '' = as before.</param>
    /// <returns>The name that was set before; the caller sets it again.</returns>
    class function UseDesktop(const pDesktop: string): string; static;
  end;

  /// <summary>One child process started WITHOUT waiting (the asynchronous twin of TDLProcess.Run): the caller polls or waits with a
  /// timeout, reads the output produced so far at any time, and kills the whole process tree. Needed by tests that talk to a running
  /// child (a parked build that a `shutdown` must stop) or that need the child alive while they act.</summary>
  /// <remarks>Same plumbing as Run: stdout / stderr go to two temp files (no pipe, so a chatty child can never stall on a full pipe
  /// and the reader needs no thread), the child sits in a Job Object whose close kills every descendant. Not thread-safe: one
  /// owner thread per instance. Free it (or call Kill) at the end of the test; Destroy kills a child that is still running and
  /// deletes the two files.</remarks>
  TDLAsyncProcess = class
  strict private
    FJob: THandle;
    FProc: THandle;
    FOutPath: string;
    FErrPath: string;
    FSw: TStopwatch;
    FExited: Boolean;
    FExitCode: Integer;
    FKilled: Boolean;
    FCpuMs: Int64;
    FEndMs: Int64;
    FPid: Cardinal;
    FExe: string;
    FCommandLine: string;
    FWorkDir: string;
    FArgs: TArray<string>;
    FLost: Boolean;
    procedure Reap;
    procedure TerminateTree;
  public
    /// <summary>Starts pExe with pArgs and returns at once.</summary>
    /// <param name="pExe">Full path of the executable (or a name on PATH).</param>
    /// <param name="pArgs">Arguments, quoted as in TDLProcess.Run.</param>
    /// <param name="pWorkDir">Child's current directory ('' = this process's).</param>
    /// <param name="pNewGroup">True = the child starts in its own process group and shares this process's console (no CREATE_NO_WINDOW), so CtrlBreak can reach it; False = hidden, no console (the default of every other twin).</param>
    /// <exception cref="EOSError">CreateProcess or the job set-up failed.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWorkDir: string = ''; pNewGroup: Boolean = False);  // dl:ok default-parameter@7a0e -- REVIEWED 2026-12-23 PS25-09: same default style as Run beside it; every caller is rebuilt with it
    /// <summary>Starts a child and returns the handle object (see Create).</summary>
    /// <param name="pExe">Full path of the executable (or a name on PATH).</param>
    /// <param name="pArgs">Arguments, quoted as in TDLProcess.Run.</param>
    /// <param name="pWorkDir">Child's current directory ('' = this process's).</param>
    /// <returns>The running child; the caller owns and frees it.</returns>
    /// <exception cref="EOSError">CreateProcess or the job set-up failed.</exception>
    class function Start(const pExe: string; const pArgs: array of string; const pWorkDir: string = ''; pNewGroup: Boolean = False): TDLAsyncProcess;  // dl:ok default-parameter@4c50 -- REVIEWED 2026-12-23 PS25-09: same default style as Create beside it
    /// <summary>Kills a child that still runs (with its descendants) and deletes the capture files.</summary>
    destructor Destroy; override;
    /// <summary>Non-blocking poll.</summary>
    /// <returns>True while the child has not ended.</returns>
    function Running: Boolean;
    /// <summary>Waits for the child to end, at most pTimeoutMs.</summary>
    /// <param name="pTimeoutMs">How long to wait; 0 = just poll.</param>
    /// <returns>True when the child has ended, False when the wait ran out (the child is left running).</returns>
    function WaitFor(pTimeoutMs: Cardinal): Boolean;
    /// <summary>Waits like WaitFor and, when the time runs out, kills the whole process tree.</summary>
    /// <param name="pTimeoutMs">The hard limit.</param>
    /// <returns>True when the child ended by itself; False when it was killed (TimedOut becomes True).</returns>
    function WaitOrKill(pTimeoutMs: Cardinal): Boolean;
    /// <summary>Terminates the child and every descendant now; a no-op once the child has ended.</summary>
    procedure Kill;
    /// <summary>Terminates ONLY the child process (TerminateProcess); its descendants are left to whatever the child arranged for them (a host's own job object), so a test can prove no orphan survives.</summary>
    procedure KillRoot;
    /// <summary>Process id of the child.</summary>
    /// <returns>The id.</returns>
    function ProcessId: Cardinal;
    /// <summary>Sends a console Ctrl+Break to the child's process group.</summary>
    /// <returns>True when Windows accepted the event (needs a child started with pNewGroup = True and a console on this process).</returns>
    function CtrlBreak: Boolean;
    /// <summary>Exit code of the child.</summary>
    /// <returns>The code; -1 while it runs or when it was killed.</returns>
    function ExitCode: Integer;
    /// <summary>True when WaitOrKill or Kill terminated a child that was still running.</summary>
    /// <returns>The flag.</returns>
    function TimedOut: Boolean;
    /// <summary>Everything the child has written to stdout so far, as UTF-8; safe while it runs.</summary>
    /// <returns>The text.</returns>
    function StdOutSoFar: string;
    /// <summary>Everything the child has written to stderr so far, as UTF-8; safe while it runs.</summary>
    /// <returns>The text.</returns>
    function StdErrSoFar: string;
    /// <summary>Wall time from Start to the end of the child (or to now while it runs), in milliseconds.</summary>
    /// <returns>The milliseconds.</returns>
    function ElapsedMs: Int64;
    /// <summary>The result record of a finished child, the shape TDLProcess.Run returns.</summary>
    /// <returns>Exit code, output, elapsed time, timeout flag, CPU time.</returns>
    /// <exception cref="EDLLostChild">Other code closed its job during the run, or it is an engine that ended with exit code 0 and wrote nothing
    /// (TDLCrashGuard.SilentReason): no result, and no clean end.</exception>
    function Outcome: TDLProcResult;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SyncObjs,
  System.RegularExpressions,
  System.StrUtils,
  DUnitX.TestFramework,
  DLT.Companions,
  DLT.CrashKeep,
  DLT.FbTurn,
  DLT.GuiStop,
  DLT.ProcessLog,
  DLT.RuleCounts,
  DLT.Temp,
  DLT.WorkDir;

var
  GSpawnCount: Int64;

const
  JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE_FLAG = $00002000;
  { Only a child that asks for it leaves the job: the exit cleaner of a nested tester (DLT.Temp), which must outlive that tester. }
  JOB_OBJECT_LIMIT_BREAKAWAY_OK_FLAG      = $00000800;
  JOB_OBJECT_EXTENDED_LIMIT_INFO_CLASS = 9;
  STATUS_INVALID_IMAGE = Cardinal($C000007B);  // the loader refused the exe: a companion DLL is missing or has the wrong bitness
  STATUS_DLL_MISSING = Cardinal($C0000135);
  FILETIME_TICKS_PER_MS = 10000; { FILETIME counts 100 ns ticks }
  KILL_WAIT_MS = 10000; { how long a terminated job gets to die before the streams are read }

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

function CreateJobObjectW(lpJobAttributes: PSecurityAttributes; lpName: PWideChar): THandle; stdcall; external kernel32;
function SetInformationJobObject(hJob: THandle; JobObjectInfoClass: Integer; lpJobObjectInfo: Pointer;
  cbJobObjectInfoLength: DWORD): BOOL; stdcall; external kernel32;
function AssignProcessToJobObject(hJob, hProcess: THandle): BOOL; stdcall; external kernel32;
function TerminateJobObject(hJob: THandle; uExitCode: UINT): BOOL; stdcall; external kernel32;

{ a program outside its job would outlive its test: end it, still suspended, and say why }
procedure RaiseUnassigned(pProcess: THandle);
begin
  var Error: DWORD:= GetLastError;
  TerminateProcess(pProcess, Cardinal(-1));
  RaiseLastOSError(Error);
end;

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
    raise EOSError.CreateFmt('DLT.Process: executable not found: %s', [pExe]);
  Result:= Buf;
end;

function ReadAndDrop(const pPath: string): string;
begin
  Result:= TDLWorkDir.ReadShared(pPath);
  Winapi.Windows.DeleteFile(PChar(pPath));
end;

{ The ended child for TDLCrashKeep. }
function CrashCase(const pExe, pCommandLine, pWorkDir: string; const pRun: TDLProcResult): TDLCrashCase;
begin
  Result.Exe:= pExe;
  Result.CommandLine:= pCommandLine;
  Result.WorkDir:= pWorkDir;
  Result.ExitCode:= pRun.ExitCode;
  Result.StdOut:= pRun.StdOut;
  Result.StdErr:= pRun.StdErr;
end;

{ TDLProcResult }

function TDLProcResult.Both: string;
begin
  Result:= StdOut + StdErr;
end;

{ TDLProcess }

class procedure TDLProcess.AtNormalPriority(const pWork: TProc);
begin
  var Before: DWORD:= GetPriorityClass(GetCurrentProcess);
  Win32Check(SetPriorityClass(GetCurrentProcess, NORMAL_PRIORITY_CLASS));
  try
    pWork();
  finally
    SetPriorityClass(GetCurrentProcess, Before);
  end;
end;

class function TDLProcess.RulesOff: string;
begin
  Result:= Trim(GetEnvironmentVariable('DLTESTER_RULES_OFF'));
end;

class function TDLProcess.WithRulesOff(const pArgs: array of string): TArray<string>;
begin
  SetLength(Result, Length(pArgs));
  for var I: Integer:= 0 to High(pArgs) do Result[I]:= pArgs[I];
  var Off: string:= RulesOff;
  if (Off = '') or (Length(pArgs) = 0) or ((pArgs[0] <> 'lint') and (pArgs[0] <> 'lint-all')) then Exit;
  for var I: Integer:= 1 to High(Result) - 1 do
    if Result[I] = '--disable' then
    begin
      Result[I + 1]:= Result[I + 1] + ',' + Off;
      Exit;
    end;
  Result:= Result + ['--disable', Off];
end;

class function TDLProcess.WithRulesBefore28(const pArgs: TArray<string>): TArray<string>;
begin
  Result:= Copy(pArgs);
  if PlainDefaults or (Length(pArgs) = 0) or not MatchStr(pArgs[0], ['lint', 'lint-all']) then Exit;
  for var I: Integer:= 2 to High(Result) do
    if MatchStr(Result[I - 1], ['--rule', '--disable', '--enable']) then
      for var Id: string in RULES_SPLIT_IN_29 do
        if MatchText(Id, Result[I].Split([','])) then Result[I]:= Result[I] + ',' + UNSURE_PREFIX + Id;
  if MatchStr('--rule', pArgs) then Exit;
  var Off: string:= '';
  var EnableAt: Integer:= -1;
  for var I: Integer:= 1 to High(Result) - 1 do
    if Result[I] = '--disable' then Off:= Off + ',' + Result[I + 1]
    else if Result[I] = '--enable' then EnableAt:= I + 1;
  if (EnableAt > 0) and MatchText('all', Result[EnableAt].Split([','])) then Exit;
  var Ids: string:= '';
  { a run that names param-name-prefix asks for its fix too: a --fix run must name it itself }
  if MatchStr('--fix', pArgs) then Off:= Off + ',param-name-prefix';
  for var Id: string in RULES_OFF_SINCE_28 do
    if not MatchText(Id, Off.Split([','])) then Ids:= Ids + ',' + Id;
  for var Id: string in RULES_OFF_SINCE_29 do
    if not MatchText(Id, Off.Split([','])) then Ids:= Ids + ',' + Id;
  for var Id: string in RULES_OFF_SINCE_212 do
    if not MatchText(Id, Off.Split([','])) then Ids:= Ids + ',' + Id;
  for var Id: string in RULES_OFF_SINCE_213 do
    if not MatchText(Id, Off.Split([','])) then Ids:= Ids + ',' + Id;
  if Ids = '' then Exit;
  if EnableAt > 0 then Result[EnableAt]:= Result[EnableAt] + Ids
  else Result:= Result + ['--enable', Ids.Substring(1)];
end;

class function TDLProcess.WithRulesJoined(const pArgs: array of string; const pText: string): string;
begin
  Result:= pText;
  if PlainDefaults or (Length(pArgs) = 0) or not MatchStr(pArgs[0], ['lint', 'lint-all']) then Exit;
  for var Id: string in RULES_SPLIT_IN_29 do Result:= Result.Replace(UNSURE_PREFIX + Id, Id);
end;

class function TDLProcess.Run(const pExe: string; const pArgs: array of string; const pWorkDir: string;
  pTimeoutMs: Cardinal; pAllowCrash: Boolean): TDLProcResult;
begin
  Result:= RunStdIn(pExe, pArgs, '', pWorkDir, pTimeoutMs, pAllowCrash);
end;

{ The database files that a program with these arguments can make: named in an argument, also inside a connection string, standing in a folder that
  is an argument, or anywhere in the work folders of this tester (a script or the program itself names it). Only files that exist. }
function DatabasesOf(const pArgs: array of string): TArray<string>;
begin
  Result:= [];
  if TDirectory.Exists(TDLWorkDir.Root) then Result:= TDirectory.GetFiles(TDLWorkDir.Root, '*.fdb', TSearchOption.soAllDirectories);
  var Named: TRegEx:= TRegEx.Create('[a-z]:\\[^;"|<>*?]+?\.fdb', [roIgnoreCase]);
  for var A: string in pArgs do
    if TDirectory.Exists(A) then Result:= Result + TDirectory.GetFiles(A, '*.fdb')
    else
      for var M: TMatch in Named.Matches(A) do
        if TFile.Exists(M.Value) then Result:= Result + [M.Value];
end;

class function TDLProcess.RunStdIn(const pExe: string; const pArgs: array of string; const pStdInPath: string;
  const pWorkDir: string; pTimeoutMs: Cardinal; pAllowCrash: Boolean): TDLProcResult;
const
  MOST_REPEATS = 3;
begin
  var Before: TArray<string>:= [];
  if TDLFbTurn.IsMine then Before:= DatabasesOf(pArgs);
  Result:= RunOnce(pExe, pArgs, pStdInPath, pWorkDir, pTimeoutMs, pAllowCrash);
  { a tester prints the messages of its own children }
  if not TDLFbTurn.IsMine or StartsText('dltester', ExtractFileName(pExe)) or StartsText('dlbattery', ExtractFileName(pExe)) then Exit;
  for var Again: Integer:= 1 to MOST_REPEATS do
  begin
    if not TDLFbTurn.StoodStill(Result.StdOut + Result.StdErr) then Exit;
    var Others: string:= TDLFbTurn.ProgramsWith(['engine13.dll']);
    TDLTemp.Say(Format('FIREBIRD-STOOD-STILL %s failed after %d ms with a time-out of another process; repeat %d of %d; programs with Firebird now: %s',
      [ExtractFileName(pExe), Result.ElapsedMs, Again, MOST_REPEATS, if Others = '' then 'none' else Others]));
    for var Part: string in DatabasesOf(pArgs) do  { a create that failed leaves a file, and Firebird makes none that is there }
      if not MatchText(Part, Before) and TFile.Exists(Part) then TFile.Delete(Part);  { found by its name and in its folder: twice in the list }
    Result:= RunOnce(pExe, pArgs, pStdInPath, pWorkDir, pTimeoutMs, pAllowCrash);
  end;
end;

class function TDLProcess.RunOnce(const pExe: string; const pArgs: array of string; const pStdInPath, pWorkDir: string; pTimeoutMs: Cardinal;
  pAllowCrash: Boolean): TDLProcResult;
var
  Si     : TStartupInfo;
  Pi     : TProcessInformation;
  Job    : THandle;
  Limit  : TJobExtendedLimit;
  HOut, HErr, HIn: THandle;
  Code   : DWORD;
  JobLost: Boolean;
  Sw     : TStopwatch;
begin
  Result:= Default(TDLProcResult);
  var CmdLine: string:= QuoteArg(pExe);
  var EngineArgs: TArray<string>:= WithRulesBefore28(WithRulesOff(pArgs));
  if not LowerCase(ExtractFileName(pExe)).StartsWith('drag-lint') then { the hook is for the engine only }
  begin
    SetLength(EngineArgs, Length(pArgs));
    for var I: Integer:= 0 to High(pArgs) do EngineArgs[I]:= pArgs[I];
  end;
  for var A: string in EngineArgs do CmdLine:= CmdLine + ' ' + QuoteArg(A);
  var Tag: string:= Format('dltester-p%d-%s', [GetCurrentProcessId, TDLWorkDir.UniqueTag]);
  var OutPath: string:= TPath.Combine(TDLWorkDir.Root, Tag + '.out');
  var ErrPath: string:= TPath.Combine(TDLWorkDir.Root, Tag + '.err');
  Job:= CreateJobObjectW(nil, nil);
  if Job = 0 then RaiseLastOSError;
  try
    Limit:= Default(TJobExtendedLimit);
    Limit.BasicLimitInformation.LimitFlags:= JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE_FLAG or JOB_OBJECT_LIMIT_BREAKAWAY_OK_FLAG;
    if not SetInformationJobObject(Job, JOB_OBJECT_EXTENDED_LIMIT_INFO_CLASS, @Limit, SizeOf(Limit)) then RaiseLastOSError;
    HOut:= OpenInheritable(OutPath, GENERIC_WRITE, CREATE_ALWAYS);
    HErr:= INVALID_HANDLE_VALUE;
    HIn:= INVALID_HANDLE_VALUE;
    try
      HErr:= OpenInheritable(ErrPath, GENERIC_WRITE, CREATE_ALWAYS);
      HIn:= OpenInheritable(if pStdInPath = '' then 'NUL' else pStdInPath, GENERIC_READ, OPEN_EXISTING);
      Si:= Default(TStartupInfo);
      Si.cb:= SizeOf(Si);
      var Desk: string:= TDLProcess.ChildDesktop;
      if Desk <> '' then
        Si.lpDesktop:= PChar(Desk);
      Si.dwFlags:= STARTF_USESTDHANDLES;
      Si.hStdInput:= HIn;
      Si.hStdOutput:= HOut;
      Si.hStdError:= HErr;
      UniqueString(CmdLine); { CreateProcessW may write into the buffer }
      Sw:= TStopwatch.StartNew;
      var Exe: string:= ResolveExe(pExe);
      var Env: TDLChildEnv:= TDLCompanions.EnterChild(Exe);
      try
        if not CreateProcess(PChar(Exe), PChar(CmdLine), nil, nil, True, CREATE_SUSPENDED or CREATE_NO_WINDOW, nil,
          if pWorkDir = '' then nil else PChar(pWorkDir), Si, Pi) then RaiseLastOSError;
      finally
        TDLCompanions.LeaveChild(Env);
      end;
      TInterlocked.Increment(GSpawnCount);
      try
        if not AssignProcessToJobObject(Job, Pi.hProcess) then RaiseUnassigned(Pi.hProcess);
        ResumeThread(Pi.hThread);
        if WaitForSingleObject(Pi.hProcess, pTimeoutMs) = WAIT_TIMEOUT then
        begin
          TDLGuiStop.CloseWindows(Pi.hProcess, Pi.dwProcessId); { a killed VCL program leaks its global atoms }
          TerminateJobObject(Job, Cardinal(-1));
          WaitForSingleObject(Pi.hProcess, KILL_WAIT_MS);
          Result.TimedOut:= True;
          Result.ExitCode:= -1;
        end
        else if GetExitCodeProcess(Pi.hProcess, Code) and (Code <> STILL_ACTIVE) then Result.ExitCode:= Integer(Code)
        else raise EDLLostChild.CreateFmt('the tester lost the handle of %s (%s): no result, and no clean end', [pExe, SysErrorMessage(GetLastError)]);
        Result.ElapsedMs:= Sw.ElapsedMilliseconds;
        var Created, Exited, Kernel, User: TFileTime;
        if GetProcessTimes(Pi.hProcess, Created, Exited, Kernel, User) then
          Result.CpuMs:= ((Int64(Kernel.dwHighDateTime) shl 32 or Kernel.dwLowDateTime) + (Int64(User.dwHighDateTime) shl 32 or User.dwLowDateTime)) div FILETIME_TICKS_PER_MS;
      finally
        CloseHandle(Pi.hThread);
        CloseHandle(Pi.hProcess);
      end;
    finally
      CloseHandle(HOut);
      if HErr <> INVALID_HANDLE_VALUE then CloseHandle(HErr);
      if HIn <> INVALID_HANDLE_VALUE then CloseHandle(HIn);
    end;
  finally
    TDLProcessLog.Add('RUN', Job, Result.ElapsedMs, CmdLine);
    JobLost:= not CloseHandle(Job); { KILL_ON_JOB_CLOSE: a grandchild still running dies here }
  end;
  { closed by somebody else during the run: Windows ended the program with exit code 0 and without output }
  if JobLost then raise EDLLostChild.CreateFmt('the job of %s was closed during the run: exit code %d says nothing', [pExe, Result.ExitCode]);
  Result.StdOut:= WithRulesJoined(pArgs, ReadAndDrop(OutPath));
  Result.StdErr:= ReadAndDrop(ErrPath) + StartFailureHint(pExe, Result.ExitCode);
  Result.StdErr:= Result.StdErr + TDLCrashKeep.Keep(CrashCase(pExe, CmdLine, pWorkDir, Result));
  var Base: string:= LowerCase(ExtractFileName(pExe));
  if not pAllowCrash and not Result.TimedOut and (Base.StartsWith('drag-lint') or Base.StartsWith('dltester')) then
    TDLCrashGuard.Verify(pArgs, Result.ExitCode, Result.StdOut, Result.StdErr, pWorkDir);
end;

{ TDLCrashGuard }

{ The file named with --output (--out, --report); '' = none. }
function OutputFileOf(const pArgs: array of string; const pWorkDir: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pArgs) - 1 do
    if MatchStr(pArgs[I], ['--output', '--out', '--report']) then Result:= pArgs[I + 1];
  if (Result <> '') and (pWorkDir <> '') then Result:= TPath.Combine(pWorkDir, Result);
end;

class function TDLCrashGuard.SilentReason(const pArgs: array of string; pExitCode: Integer; const pStdOut, pStdErr: string; const pWorkDir: string): string;
const
  { these write a line or a document after every run. Others print rows only: nothing to migrate, no difference, no menu = no line }
  ALWAYS_WRITES: array[0..4] of string = ('index', 'lint', 'lint-all', 'query', 'sql');
begin
  Result:= '';
  if (pExitCode <> 0) or (pStdOut.Trim <> '') or (pStdErr.Trim <> '') or (Length(pArgs) = 0) or not MatchText(pArgs[0], ALWAYS_WRITES) then Exit;
  var OutFile: string:= OutputFileOf(pArgs, pWorkDir);
  if (OutFile <> '') and TFile.Exists(OutFile) and (TFile.GetSize(OutFile) > 0) then Exit;
  Result:= 'exit code 0 but not one character of output or message: it was ended from outside, or its output was lost. Command: ' + string.Join(' ', pArgs);
end;

class function TDLCrashGuard.CrashReason(const pArgs: array of string; pExitCode: Integer; const pStdOut, pStdErr: string; const pWorkDir: string): string;
const
  USAGE_ERROR = '^\s*FATAL: (\w+: )?Unknown argument'; { the engine prints the exception class first: FATAL: EArgumentException: Unknown argument: --x }
begin
  Result:= SilentReason(pArgs, pExitCode, pStdOut, pStdErr, pWorkDir);
  if Result <> '' then Exit;
  { the verb is the first argument that is not a /switch (a cmd.exe stub engine of the self-test is run as /c lint ...) }
  var VerbAt: Integer:= 0;
  while (VerbAt < Length(pArgs)) and pArgs[VerbAt].StartsWith('/') do Inc(VerbAt);
  if (VerbAt >= Length(pArgs)) or not MatchText(pArgs[VerbAt], ['lint', 'lint-all', 'query']) then Exit;
  for var L: string in pStdErr.Split([#10]) do
    if L.TrimLeft.StartsWith('FATAL:') and not TRegEx.IsMatch(L, USAGE_ERROR) then
      Exit('engine printed ' + Copy(L.Trim, 1, 160) + ' (exit ' + IntToStr(pExitCode) + ')');
  var Json: Boolean:= False;
  var OutFile: string:= '';
  for var I: Integer:= 0 to High(pArgs) do
  begin
    if pArgs[I] = '--json' then Json:= True;
    if pArgs[I] = '--help' then Exit; { help wins over --json: its text is the right answer. A FATAL was already judged above }
    if (I < High(pArgs)) and MatchStr(pArgs[I], ['--output', '--out', '--report']) then OutFile:= pArgs[I + 1];
  end;
  var Out: string:= pStdOut.Trim;
  if Json and (OutFile <> '') then
  begin
    if pWorkDir <> '' then OutFile:= TPath.Combine(pWorkDir, OutFile);
    Out:= if TFile.Exists(OutFile) then TFile.ReadAllText(OutFile).Trim else '';
  end;
  if Json and (pExitCode in [0, 1]) and ((Out = '') or not CharInSet(Out[1], ['[', '{'])) then
    Result:= '--json output is not JSON (exit ' + IntToStr(pExitCode) + '): ' + Copy(Out, 1, 80);
end;

class procedure TDLCrashGuard.Verify(const pArgs: array of string; pExitCode: Integer; const pStdOut, pStdErr: string; const pWorkDir: string);
begin
  var Why: string:= CrashReason(pArgs, pExitCode, pStdOut, pStdErr, pWorkDir);
  if Why <> '' then
    Assert.Fail((if SilentReason(pArgs, pExitCode, pStdOut, pStdErr, pWorkDir) = '' then 'ENGINE CRASH' else 'ENGINE WITHOUT OUTPUT') + ' (FATALGUARD25; an absence check over this run would pass vacuously): ' + Why
      + '. A test that expects the crash passes pAllowCrash=True.');
end;

{ TDLAsyncProcess }

constructor TDLAsyncProcess.Create(const pExe: string; const pArgs: array of string; const pWorkDir: string; pNewGroup: Boolean);  // dl:ok boolean-flag-parameter@ff0b -- REVIEWED 2026-12-23 PS25-09: the flag only selects the CreateProcess creation flags (own process group + shared console for a Ctrl+Break test); two routines would duplicate the whole spawn
var
  Si  : TStartupInfo;
  Pi  : TProcessInformation;
  Limit: TJobExtendedLimit;
  HOut, HErr, HIn: THandle;
begin
  inherited Create;
  FExitCode:= -1;
  var CmdLine: string:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do CmdLine:= CmdLine + ' ' + TDLProcess.QuoteArg(A);
  FExe:= pExe;
  FCommandLine:= CmdLine;
  FWorkDir:= pWorkDir;
  for var A: string in pArgs do FArgs:= FArgs + [A];
  var Tag: string:= Format('dltester-a%d-%s', [GetCurrentProcessId, TDLWorkDir.UniqueTag]);
  FOutPath:= TPath.Combine(TDLWorkDir.Root, Tag + '.out');
  FErrPath:= TPath.Combine(TDLWorkDir.Root, Tag + '.err');
  FJob:= CreateJobObjectW(nil, nil);
  if FJob = 0 then RaiseLastOSError;
  Limit:= Default(TJobExtendedLimit);
  Limit.BasicLimitInformation.LimitFlags:= JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE_FLAG or JOB_OBJECT_LIMIT_BREAKAWAY_OK_FLAG;
  if not SetInformationJobObject(FJob, JOB_OBJECT_EXTENDED_LIMIT_INFO_CLASS, @Limit, SizeOf(Limit)) then RaiseLastOSError;
  HOut:= OpenInheritable(FOutPath, GENERIC_WRITE, CREATE_ALWAYS);
  HErr:= INVALID_HANDLE_VALUE;
  HIn:= INVALID_HANDLE_VALUE;
  try
    HErr:= OpenInheritable(FErrPath, GENERIC_WRITE, CREATE_ALWAYS);
    HIn:= OpenInheritable('NUL', GENERIC_READ, OPEN_EXISTING);
    Si:= Default(TStartupInfo);
    Si.cb:= SizeOf(Si);
    var Desk: string:= TDLProcess.ChildDesktop;
    if Desk <> '' then
      Si.lpDesktop:= PChar(Desk);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HIn;
    Si.hStdOutput:= HOut;
    Si.hStdError:= HErr;
    UniqueString(CmdLine); { CreateProcessW may write into the buffer }
    FSw:= TStopwatch.StartNew;
    var Exe: string:= ResolveExe(pExe);
    var Env: TDLChildEnv:= TDLCompanions.EnterChild(Exe);
    try
      if not CreateProcess(PChar(Exe), PChar(CmdLine), nil, nil, True,
        CREATE_SUSPENDED or (if pNewGroup then CREATE_NEW_PROCESS_GROUP else CREATE_NO_WINDOW), nil,
        if pWorkDir = '' then nil else PChar(pWorkDir), Si, Pi) then RaiseLastOSError;
    finally
      TDLCompanions.LeaveChild(Env);
    end;
    TInterlocked.Increment(GSpawnCount);
    FProc:= Pi.hProcess;
    FPid:= Pi.dwProcessId;
    if not AssignProcessToJobObject(FJob, FProc) then RaiseUnassigned(FProc);
    ResumeThread(Pi.hThread);
    CloseHandle(Pi.hThread);
  finally
    CloseHandle(HOut); { the child holds its own inherited copies }
    if HErr <> INVALID_HANDLE_VALUE then CloseHandle(HErr);
    if HIn <> INVALID_HANDLE_VALUE then CloseHandle(HIn);
  end;
end;

class function TDLAsyncProcess.Start(const pExe: string; const pArgs: array of string; const pWorkDir: string; pNewGroup: Boolean): TDLAsyncProcess;
begin
  Result:= TDLAsyncProcess.Create(pExe, pArgs, pWorkDir, pNewGroup);
end;

destructor TDLAsyncProcess.Destroy;
begin
  if FProc <> 0 then
  begin
    Kill;
    CloseHandle(FProc);
  end;
  if FJob <> 0 then
  begin
    TDLProcessLog.Add('ASYNC', FJob, FEndMs, FCommandLine);
    CloseHandle(FJob); { KILL_ON_JOB_CLOSE: a straggler dies here }
  end;
  if FOutPath <> '' then Winapi.Windows.DeleteFile(PChar(FOutPath));
  if FErrPath <> '' then Winapi.Windows.DeleteFile(PChar(FErrPath));
  inherited;
end;

procedure TDLAsyncProcess.Reap;
var
  Code, Flags: DWORD;
  Created, Exited, Kernel, User: TFileTime;
begin
  if FExited or (FProc = 0) then Exit;
  if WaitForSingleObject(FProc, 0) <> WAIT_OBJECT_0 then Exit;
  FExited:= True;
  FEndMs:= FSw.ElapsedMilliseconds;
  FLost:= not GetHandleInformation(FJob, Flags); { closed by other code: that ended the child, with exit code 0 }
  if GetExitCodeProcess(FProc, Code) then FExitCode:= Integer(Code);
  if GetProcessTimes(FProc, Created, Exited, Kernel, User) then
    FCpuMs:= ((Int64(Kernel.dwHighDateTime) shl 32 or Kernel.dwLowDateTime) + (Int64(User.dwHighDateTime) shl 32 or User.dwLowDateTime)) div FILETIME_TICKS_PER_MS;
  if TDLCrashKeep.IsCase(FExe, FExitCode) then TDLCrashKeep.Keep(CrashCase(FExe, FCommandLine, FWorkDir, Outcome));
end;

procedure TDLAsyncProcess.TerminateTree;
begin
  TerminateJobObject(FJob, Cardinal(-1));
  WaitForSingleObject(FProc, KILL_WAIT_MS);
end;

function TDLAsyncProcess.Running: Boolean;
begin
  Reap;
  Result:= not FExited;
end;

function TDLAsyncProcess.WaitFor(pTimeoutMs: Cardinal): Boolean;
begin
  if (not FExited) and (FProc <> 0) then WaitForSingleObject(FProc, pTimeoutMs);
  Result:= not Running;
end;

function TDLAsyncProcess.WaitOrKill(pTimeoutMs: Cardinal): Boolean;
begin
  Result:= WaitFor(pTimeoutMs);
  if not Result then Kill;
end;

procedure TDLAsyncProcess.Kill;
begin
  Reap;
  if FExited then Exit;
  TDLGuiStop.CloseWindows(FProc, FPid); { a killed VCL program leaks its global atoms; a console child has no window and is killed at once }
  TerminateTree;
  FKilled:= True;
  FExited:= True;
  FExitCode:= -1;
  FEndMs:= FSw.ElapsedMilliseconds;
end;

procedure TDLAsyncProcess.KillRoot;
begin
  Reap;
  if FExited or (FProc = 0) then Exit;
  TerminateProcess(FProc, Cardinal(-1));
  WaitForSingleObject(FProc, KILL_WAIT_MS);
  Reap;
end;

function TDLAsyncProcess.ProcessId: Cardinal;
begin
  Result:= FPid;
end;

function TDLAsyncProcess.CtrlBreak: Boolean;
begin
  Result:= GenerateConsoleCtrlEvent(CTRL_BREAK_EVENT, FPid);
end;

function TDLAsyncProcess.ExitCode: Integer;
begin
  Reap;
  Result:= if FExited then FExitCode else -1;
end;

function TDLAsyncProcess.TimedOut: Boolean;
begin
  Result:= FKilled;
end;

function TDLAsyncProcess.StdOutSoFar: string;
begin
  Result:= TDLWorkDir.ReadShared(FOutPath);
end;

function TDLAsyncProcess.StdErrSoFar: string;
begin
  Result:= TDLWorkDir.ReadShared(FErrPath);
end;

function TDLAsyncProcess.ElapsedMs: Int64;
begin
  Reap;
  Result:= if FExited then FEndMs else FSw.ElapsedMilliseconds;
end;

function TDLAsyncProcess.Outcome: TDLProcResult;
begin
  Reap;
  if FLost then raise EDLLostChild.CreateFmt('the job of %s was closed during the run: exit code %d says nothing', [FExe, FExitCode]);
  Result:= Default(TDLProcResult);
  Result.ExitCode:= ExitCode;
  Result.StdOut:= StdOutSoFar;
  Result.StdErr:= StdErrSoFar;
  Result.ElapsedMs:= ElapsedMs;
  Result.TimedOut:= FKilled;
  Result.CpuMs:= FCpuMs;
  if not FExited or FKilled or not LowerCase(ExtractFileName(FExe)).StartsWith('drag-lint') then Exit;
  var Why: string:= TDLCrashGuard.SilentReason(FArgs, Result.ExitCode, Result.StdOut, Result.StdErr, FWorkDir);
  if Why <> '' then raise EDLLostChild.Create('the engine: ' + Why);
end;
class function TDLProcess.StartFailureHint(const pExe: string; pExitCode: Integer): string;
begin
  if (Cardinal(pExitCode) = STATUS_INVALID_IMAGE) or (Cardinal(pExitCode) = STATUS_DLL_MISSING) then
    Result:= Format('DLT.Process: %s failed to start (0x%.8x): missing or wrong-bitness companion DLLs (tree-sitter*.dll, sqlite3.dll) beside it?', [pExe, Cardinal(pExitCode)])
  else
    Result:= '';
end;

class function TDLProcess.QuoteArg(const pArg: string): string;
var
  NeedsQuotes: Boolean;
  Slashes    : Integer;
begin
  NeedsQuotes:= pArg = '';
  for var C: Char in pArg do
    if (C <= ' ') or (C = '"') then NeedsQuotes:= True;
  if not NeedsQuotes then Exit(pArg);
  { CommandLineToArgvW: backslashes are literal unless they precede a quote. }
  Result:= '"';
  Slashes:= 0;
  for var C: Char in pArg do
  begin
    if C = '\' then Inc(Slashes)
    else if C = '"' then
    begin
      Result:= Result + StringOfChar('\', Slashes * 2 + 1) + '"';
      Slashes:= 0;
      Continue;
    end
    else
    begin
      Result:= Result + StringOfChar('\', Slashes) + C;
      Slashes:= 0;
      Continue;
    end;
  end;
  Result:= Result + StringOfChar('\', Slashes * 2) + '"';
end;

threadvar
  GDesktop: string; { set by UseDesktop }

class function TDLProcess.UseDesktop(const pDesktop: string): string;
begin
  Result:= GDesktop;
  GDesktop:= pDesktop;
end;

class function TDLProcess.ChildDesktop: string;
begin
  if GDesktop <> '' then Exit(GDesktop);
  Result:= TDLGuiStop.ThreadDesktop;
  if Result.EndsWith('\Default', True) then
    Result:= '';
end;

class procedure TDLProcess.NoteSpawn;
begin
  TInterlocked.Increment(GSpawnCount);
end;

class function TDLProcess.SpawnCount: Int64;
begin
  Result:= TInterlocked.Read(GSpawnCount);
end;

end.
