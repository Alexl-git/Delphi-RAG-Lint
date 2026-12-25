unit DLT.T4e.Dcc;

/// <summary>DTEST4E (1.68/1.69): the ONE serialized way a DLTester twin runs the Delphi compiler. Every dcc32 / dcc64 / msbuild a
/// t4e twin starts -- a repo build bat, a wrapper around a fixture, or an engine verb that compiles (--rsvars) -- holds one slot of
/// the machine-wide named semaphore Global\DLTester.T4e.DccSlots.2 (MaxSlots: DLTESTER_DCC_SLOTS, else derived from cores and
/// RAM, at least 3), and before it starts it waits (bounded) while builds that hold no slot (other sessions, other lanes) alone run
/// MaxSlots or more dcc32 / dcc64 processes. Repo build bats additionally hold one named mutex per checkout, because they share
/// dcu folders (tests\fieldrepo\dcu).</summary>
/// <remarks>A slot is an interface: it is released when the last reference goes (try-finally not needed, a raise cannot leak it).
/// Lock order: checkout mutex first, then the slot, so a waiter for the mutex never sits on a slot. A wait that runs past its
/// timeout raises ET4eDcc (the test FAILS with that message; it never runs ungated). The budget is DLTESTER_DCC_MAX_WAIT_S
/// (default 10 min) for the whole call, or for a whole twin between BeginTwinBudget and EndTwinBudget; a wait that does not end at once is written to stderr ("waiting for a dcc slot (n/m
/// slots held, k dcc on the machine) since hh:nn:ss") and repeated every minute. Thread-safe: every call owns its handles.
/// Children run through DLT.Process (Job Object, hard timeout), so a hung compiler cannot outlive its test.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common;

const
  /// <summary>The RAD Studio 37.0 environment script every runner calls.</summary>
  T4E_RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat'; // dl:ok hardcoded-absolute-path@e398 -- REVIEWED 2026-12-06 DTEST4E: the RAD Studio 37.0 install path every runner and build bat probes
  /// <summary>Floor of the derived slot count: the lane-controller rule "max 3 builds at once" (2026-11-23 / 11-26 handoffs:
  /// 8-13 concurrent dcc64 at 100 % CPU starved the critical path). A CPU throttle, not a licence, RAM or file-lock limit.</summary>
  T4E_MAX_DCC = 3;
  /// <summary>Default gate budget: 10 minutes (TWINTIMEOUT 1.71: 30 min let a gated twin look hung for half an hour; the failure names the busy compilers). DLTESTER_DCC_MAX_WAIT_S overrides it.</summary>
  T4E_GATE_WAIT_MS = 600_000;
  /// <summary>Environment variable that sets the number of gate slots (an integer 1..64); unset or invalid = the derived default.</summary>
  T4E_DCC_SLOTS_ENV = 'DLTESTER_DCC_SLOTS';
  /// <summary>Environment variable that sets the gate budget in seconds (an integer 1..86400); unset or invalid = T4E_GATE_WAIT_MS.</summary>
  T4E_DCC_MAX_WAIT_ENV = 'DLTESTER_DCC_MAX_WAIT_S';
  /// <summary>Hard limit of one compile child: 15 minutes.</summary>
  T4E_BUILD_TIMEOUT_MS = 900_000;

type
  /// <summary>Raised when the gate cannot be entered in time or a named object cannot be created.</summary>
  ET4eDcc = class(Exception);

  /// <summary>One held gate slot (and, for a repo build, the checkout mutex); released on the last reference.</summary>
  IT4eSlot = interface
    ['{6E0B7C2A-4D1F-4C55-9F7E-2B8E1D0A9C31}']
    /// <summary>Milliseconds the caller waited before it got the slot.</summary>
    /// <returns>The wait time.</returns>
    function WaitedMs: Int64;
  end;

  /// <summary>Static compiler gate and build helpers of the t4e twins.</summary>
  TT4eDcc = class // dl:ok high-response@8dfc -- REVIEWED 2026-12-18 DCCGATE:  the one gate + build helper class every t4e twin calls; splitting it would move the gate away from the builds it guards
  public
    /// <summary>The ONE budget of a Slot call in ms (mutex + semaphore + machine count together); T4E_GATE_WAIT_MS after unit initialization. A test lowers it to prove the bounded, named failure and restores it.</summary>
    class var GateWaitMs: Cardinal; // dl:ok mutable-global-variable@bdca -- REVIEWED 2026-12-10 TESTS1682: test seam: a test lowers the gate budget and restores it in TearDown
    /// <summary>Name of the slot semaphore; '' = the machine-wide SEM_NAME. A test names a private one so it never takes a real slot.</summary>
    class var SemaphoreName: string; // dl:ok mutable-global-variable@8bed -- REVIEWED 2026-12-10 TESTS1682: test seam: a test names a private semaphore and clears it in TearDown
    /// <summary>The slot count of this process: the semaphore size it creates and the machine dcc count it waits below. Set by ResetConfig; a test lowers it and calls ResetConfig in TearDown.</summary>
    class var MaxSlots: Integer; // dl:ok mutable-global-variable@f9f1 -- REVIEWED 2026-12-18 DCCGATE:  test seam + process config: ResetConfig sets it, a test lowers it and calls ResetConfig in TearDown
    /// <summary>Receives the gate's wait notes; nil = they go to stderr. A test captures them and clears it in TearDown.</summary>
    class var OnWaitNote: TProc<string>; // dl:ok mutable-global-variable@5a8b -- REVIEWED 2026-12-18 DCCGATE:  test seam: a test captures the wait notes and clears it in TearDown
    /// <summary>Counts the machine's dcc processes for the count stage; ResetConfig sets MachineDccCount, nil means the same. A test feeds a sequence and calls ResetConfig in TearDown.</summary>
    class var DccCounter: TFunc<Integer>; // dl:ok mutable-global-variable@bc52 -- REVIEWED 2026-12-18 DCCGATE:  test seam: a test feeds a dcc count sequence and calls ResetConfig in TearDown
    /// <summary>The slot count for an environment value and a machine.</summary>
    /// <param name="pEnv">Value of DLTESTER_DCC_SLOTS ('' when unset).</param>
    /// <param name="pCores">Logical processors.</param>
    /// <param name="pRamGb">Installed RAM in GB.</param>
    /// <returns>pEnv when it is an integer 1..64; otherwise Max(T4E_MAX_DCC, Min(pCores div 4, pRamGb div 4)).</returns>
    class function SlotsFrom(const pEnv: string; pCores: Integer; pRamGb: Int64): Integer;
    /// <summary>The gate budget for an environment value.</summary>
    /// <param name="pEnv">Value of DLTESTER_DCC_MAX_WAIT_S ('' when unset).</param>
    /// <returns>pEnv seconds in ms when it is an integer 1..86400; otherwise T4E_GATE_WAIT_MS.</returns>
    class function WaitMsFrom(const pEnv: string): Cardinal;
    /// <summary>Sets MaxSlots and GateWaitMs from the environment and this machine (unit initialization does it once).</summary>
    class procedure ResetConfig;
    /// <summary>Whether RAD Studio is installed (rsvars.bat exists): the runners' "Needs dcc" probe.</summary>
    /// <returns>True when T4E_RSVARS exists.</returns>
    class function Available: Boolean;
    /// <summary>Number of dcc32.exe / dcc64.exe processes running on this machine now.</summary>
    /// <returns>The count.</returns>
    class function MachineDccCount: Integer;
    /// <summary>The dcc32 / dcc64 processes running on the machine, for the gate failure message.</summary>
    /// <returns>Text like 'dcc64.exe pid 1234; dcc32.exe pid 99', '' when none.</returns>
    class function BusyCompilers: string;
    /// <summary>Starts a per-twin gate budget: from now every Slot call draws on ONE GateWaitMs for the whole twin (a twin with three gated builds waited 3 x the budget, TWINTIMEOUT 1.71). Pair with EndTwinBudget in a finally.</summary>
    class procedure BeginTwinBudget;
    /// <summary>Ends the per-twin gate budget; Slot calls are budgeted one by one again.</summary>
    class procedure EndTwinBudget;
    /// <summary>Takes one gate slot: the named semaphore, then a bounded wait while builds that hold no slot run MaxSlots or more dcc processes (the machine count minus one per slot other holders have).</summary>
    /// <param name="pRepoBuild">True for a build into the checkout (also takes the checkout mutex, first).</param>
    /// <returns>The held slot; drop the reference to release it.</returns>
    /// <exception cref="ET4eDcc">The mutex, the semaphore or the machine's dcc count did not clear within GateWaitMs (one budget for all three; the message names the stage).</exception>
    class function Slot(pRepoBuild: Boolean = False): IT4eSlot;  // dl:ok default-parameter@94b4 -- REVIEWED 2026-12-07 TWINLINT: test helper only: all callers are in this test area and are rebuilt with it, no binary-compat concern
    /// <summary>Whether a build log says the build succeeded: every wanted marker present, no error line.</summary>
    /// <param name="pLog">Build output.</param>
    /// <param name="pMarkers">Markers that must all be present (e.g. BUILD_EXITCODE=0).</param>
    /// <param name="pErrorRx">Regex that must NOT match (the runner's error pattern).</param>
    /// <returns>True when the build is good.</returns>
    class function BuildOk(const pLog: string; const pMarkers: array of string; const pErrorRx: string): Boolean;
    /// <summary>Runs a repository build bat under the gate (checkout mutex + slot) and returns its combined output.</summary>
    /// <param name="pBat">Absolute path of the bat.</param>
    /// <param name="pArgs">Arguments of the bat (e.g. the out folder); may be empty.</param>
    /// <returns>Exit code, output (the runners' "cmd /c bat > log 2>&amp;1" text), timing.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function RunRepoBat(const pBat: string; const pArgs: array of string): TDLProcResult;
    /// <summary>Whether a repo-built exe is newer than its bat and every source under the given folders.</summary>
    /// <param name="pExe">Absolute exe path.</param>
    /// <param name="pBat">Absolute bat path.</param>
    /// <param name="pSourceDirs">Absolute folders scanned recursively for .pas/.dpr/.inc/.dfm/.res/.rc.</param>
    /// <returns>True when the exe exists and no input is newer; False otherwise or when DLTESTER_T4E_REBUILD=1.</returns>
    class function Fresh(const pExe, pBat: string; const pSourceDirs: array of string): Boolean;
    /// <summary>Compiles one program with dcc64 in a scratch folder under the gate (the runners' wrapper bat shape).</summary>
    /// <param name="pDir">Folder holding the program; the bat, bin\ and dcu\ go here.</param>
    /// <param name="pDpr">Program file name (relative to pDir).</param>
    /// <param name="pSwitches">Extra dcc64 switches, written as is (e.g. -NSSystem;Winapi -U"..").</param>
    /// <returns>Exit code and output; the output ends with BUILD_EXITCODE=n.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function Dcc64(const pDir, pDpr, pSwitches: string): TDLProcResult;
    /// <summary>Builds a .dproj with msbuild under the gate (rsvars + msbuild, the delphi-build recipe).</summary>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <param name="pConfig">Config (Debug / Release).</param>
    /// <param name="pPlatform">Platform (Win32 / Win64).</param>
    /// <returns>Exit code and output; the output ends with BUILD_EXITCODE=n.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function MsBuild(const pDproj, pConfig, pPlatform: string): TDLProcResult;
    /// <summary>Runs a child (typically the spawned engine with --rsvars, which itself starts dcc) while holding one slot.</summary>
    /// <param name="pExe">Executable.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pWorkDir">Working folder.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>The child's result.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function GatedRun(const pExe: string; const pArgs: array of string; const pWorkDir: string;
      pTimeoutMs: Cardinal = T4E_BUILD_TIMEOUT_MS): TDLProcResult;  // dl:ok default-parameter@b78d -- REVIEWED 2026-12-07 TWINLINT: test helper only: all callers are in this test area and are rebuilt with it, no binary-compat concern
    /// <summary>True when a compiler that failed did not say why, so it did not fail: something outside ended it.</summary>
    /// <param name="pExitCode">Exit code of dcc32 / dcc64.</param>
    /// <param name="pOutput">All it wrote.</param>
    /// <returns>True for an exit code other than 0 and no line with Error or Fatal. A compile ended by `taskkill /F` looks like that: exit 1 and
    /// only the hints written so far.</returns>
    class function EndedFromOutside(pExitCode: Integer; const pOutput: string): Boolean;
    /// <summary>Runs a compiler, and once more when it was ended from outside; does not enter the gate.</summary>
    /// <param name="pExe">dcc32.exe or dcc64.exe.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pWorkDir">Working folder.</param>
    /// <param name="pTimeoutMs">Hard limit of one run.</param>
    /// <returns>The last result; when the second run was ended from outside too, its StdErr says so.</returns>
    /// <remarks>2.6: a test that expects a compile error was red twice with exit code 1 and no message. A compiler that failed is never run again.</remarks>
    class function RunCompiler(const pExe: string; const pArgs: array of string; const pWorkDir: string; pTimeoutMs: Cardinal): TDLProcResult;
    /// <summary>A private embedded Firebird 4 : client + engine copied into pTarget,
    /// firebird.conf with Providers = Engine13, so only local files can be opened.</summary>
    /// <param name="pTarget">Folder to create.</param>
    /// <returns>pTarget, or '' when no Firebird 4 is installed.</returns>
    class function FirebirdEmbed(const pTarget: string): string;
  end;

  /// <summary>How a build-and-run twin treats SKIP lines of the test exe (the runners' four shapes).</summary>
  TT4eSkip = (
    /// <summary>Any SKIP line fails.</summary>
    skNone,
    /// <summary>SKIP fails when the embedded Firebird exists; more than one SKIP fails always.</summary>
    skFbLive,
    /// <summary>Only SKIP lines matching AllowSkipRx are allowed.</summary>
    skAllowRx,
    /// <summary>SKIP lines are not checked (the runner prints them only).</summary>
    skIgnore);

  /// <summary>How the verdict of the test exe is read.</summary>
  TT4eVerdict = (
    /// <summary>A summary line (SummaryRx) must exist and match fail=0, and the exit code must be 0.</summary>
    vdSummary,
    /// <summary>No line may start with FAIL and the exit code must be 0 (no summary line).</summary>
    vdFailLines);

  /// <summary>One "build a repo test exe, run it" runner, as data.</summary>
  TT4eExeSpec = record
    /// <summary>Repo-relative build bat.</summary>
    Bat: string;
    /// <summary>True when the bat takes the out folder as %1 and the exe lands there (never reused).</summary>
    OutDirArg: Boolean;
    /// <summary>Repo-relative exe, or the exe FILE name when OutDirArg.</summary>
    Exe: string;
    /// <summary>Exe arguments; {repo} and {out} are replaced.</summary>
    ExeArgs: TArray<string>;
    /// <summary>Build markers that must be present (default BUILD_EXITCODE=0).</summary>
    Markers: TArray<string>;
    /// <summary>The runner's build-error regex.</summary>
    ErrorRx: string;
    /// <summary>SKIP policy.</summary>
    Skip: TT4eSkip;
    /// <summary>Allowed SKIP regex (skAllowRx).</summary>
    AllowSkipRx: string;
    /// <summary>True: create the embedded Firebird and set FIREBIRD + DL_TEST_FB_EMBED for the exe.</summary>
    Fb: Boolean;
    /// <summary>Verdict shape.</summary>
    Verdict: TT4eVerdict;
    /// <summary>Summary line regex (default ^SUMMARY ).</summary>
    SummaryRx: string;
    /// <summary>Extra regex the summary line must match ('' = none), e.g. a minimum pass count.</summary>
    SummaryAlsoRx: string;
    /// <summary>Repo-relative source folders of the freshness check (src always included).</summary>
    SourceDirs: TArray<string>;
    /// <summary>Default spec: repo exe, BUILD_EXITCODE=0, error rx "[dcc] Error|: error ", any SKIP fails, ^SUMMARY .</summary>
    /// <param name="pBat">Repo-relative bat.</param>
    /// <param name="pExe">Repo-relative exe.</param>
    /// <returns>The spec.</returns>
    class function Std(const pBat, pExe: string): TT4eExeSpec; static;
  end;

  /// <summary>Check ids every build-and-run twin records (one test each).</summary>
  TT4eExeIds = record
  public const
    /// <summary>The bat exists and the build log is good (or the exe is fresh).</summary>
    BUILD = 'the test runner builds (gated dcc)';
    /// <summary>The exe exists after the build.</summary>
    EXE = 'the test exe exists';
    /// <summary>The SKIP policy holds.</summary>
    SKIPS = 'no unexpected SKIP line';
    /// <summary>A summary line exists.</summary>
    SUMMARY = 'a summary line (the runner did not crash)';
    /// <summary>Exit code 0 and fail=0.</summary>
    PASS = 'exit 0 and fail=0';
  end;

  /// <summary>Runs one TT4eExeSpec and records the runner's checks into a TC4Rec.</summary>
  TT4eExe = class
  public
    /// <summary>Builds (gated) or reuses the exe, runs it with the spec's environment, records BUILD..PASS (vdFailLines: BUILD, EXE, PASS).</summary>
    /// <param name="pRec">Recorder; checks are added in the runner's order, a later check after an earlier FAIL records FAIL "not reached".</param>
    /// <param name="pSpec">The runner as data.</param>
    /// <param name="pTag">Scratch tag.</param>
    /// <returns>The exe's combined output ('' when it did not run).</returns>
    class function Check(pRec: TC4Rec; const pSpec: TT4eExeSpec; const pTag: string): string;
    /// <summary>The check ids a spec records, in order (for TC4Registry).</summary>
    /// <param name="pVerdict">Verdict shape.</param>
    /// <returns>The ids.</returns>
    class function Ids(pVerdict: TT4eVerdict): TArray<string>;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.TlHelp32,
  System.IOUtils,
  System.Types,
  System.Hash,
  System.RegularExpressions,
  System.Diagnostics,
  System.SyncObjs,
  System.Math,
  DLT.FbScratch,
  DLT.Paths,
  DLT.WorkDir;

const
  { .2 (1.71 DCCGATE): the slot count became configurable, and a named semaphore keeps the size of its FIRST creator, so the
    old 3-slot object (held open by older testers) must not size the new gate }
  SEM_NAME = 'Global\DLTester.T4e.DccSlots.2';
  SEM_NAME_LOCAL = 'Local\DLTester.T4e.DccSlots.2';
  MUTEX_PREFIX = 'DLTester.T4e.Repo.';
  COUNT_POLL_MS = 3000;
  NOTE_EVERY_MS = 60_000; { a wait is re-announced every minute }
  ENV_SLOTS_MAX = 64;
  ENV_WAIT_MAX_S = 86_400;
  CORES_PER_SLOT = 4; { one dcc per 4 logical processors... }
  GB_PER_SLOT = 4; { ...and per 4 GB of RAM, whichever is fewer }
  GB_SHIFT = 30;
  SRC_EXTS: array[0..5] of string = ('.pas', '.dpr', '.inc', '.dfm', '.res', '.rc');
  NOT_REACHED = 'not reached: an earlier check failed';
  MS_PER_SEC = 1000;
  LOG_TAIL = 1500; { characters of a failed build log kept in the check detail }
  IX_SUMMARY = 3; { index of TT4eExeIds.SUMMARY in Ids(vdSummary) }
  IX_PASS = 4; { index of TT4eExeIds.PASS in Ids(vdSummary) }

type
  TT4eSlot = class(TInterfacedObject, IT4eSlot)
  strict private
    FSem: THandle;
    FMutex: THandle;
    FWaited: Int64;
  public
    constructor Create(pSem, pMutex: THandle; pWaited: Int64);
    destructor Destroy; override;
    function WaitedMs: Int64;
  end;

constructor TT4eSlot.Create(pSem, pMutex: THandle; pWaited: Int64);
begin
  inherited Create;
  FSem:= pSem;
  FMutex:= pMutex;
  FWaited:= pWaited;
end;

destructor TT4eSlot.Destroy;
begin
  if FSem <> 0 then
  begin
    ReleaseSemaphore(FSem, 1, nil);
    CloseHandle(FSem);
  end;
  if FMutex <> 0 then
  begin
    ReleaseMutex(FMutex); // dl:ok ignored-must-use-result@5da2 -- REVIEWED 2026-12-08 DTEST4E-LINT: release on a cleanup path: a failed release leaves nothing to undo and must not mask the original error
    CloseHandle(FMutex);
  end;
  inherited;
end;

function TT4eSlot.WaitedMs: Int64;
begin
  Result:= FWaited;
end;

{ TT4eDcc }

class function TT4eDcc.Available: Boolean;
begin
  Result:= TFile.Exists(T4E_RSVARS);
end;

class function TT4eDcc.MachineDccCount: Integer;
begin
  Result:= 0;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    if Process32First(Snap, E) then
      repeat
        var N: string:= LowerCase(string(E.szExeFile));
        if (N = 'dcc32.exe') or (N = 'dcc64.exe') then
          Inc(Result);
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

var
  GSpentMs: Int64;
  GTwinBudget: Boolean; { dl:ok mutable-global-variable@t171 -- REVIEWED 2026-12-18 TWINTIMEOUT: set and cleared by the one twin on the test thread; twins run one at a time per process }

class procedure TT4eDcc.BeginTwinBudget;
begin
  TInterlocked.Exchange(GSpentMs, 0);
  GTwinBudget:= True;
end;

class procedure TT4eDcc.EndTwinBudget;
begin
  GTwinBudget:= False;
end;

class function TT4eDcc.BusyCompilers: string;
begin
  Result:= '';
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    if Process32First(Snap, E) then
      repeat
        var N: string:= LowerCase(string(E.szExeFile));
        if (N = 'dcc32.exe') or (N = 'dcc64.exe') then
          Result:= Result + (if Result = '' then '' else '; ') + Format('%s pid %d', [N, E.th32ProcessID]);
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

class function TT4eDcc.SlotsFrom(const pEnv: string; pCores: Integer; pRamGb: Int64): Integer;
begin
  var N: Integer;
  if TryStrToInt(pEnv.Trim, N) and (N >= 1) and (N <= ENV_SLOTS_MAX) then
    Exit(N);
  Result:= Max(T4E_MAX_DCC, Min(pCores div CORES_PER_SLOT, Integer(pRamGb div GB_PER_SLOT)));
end;

class function TT4eDcc.WaitMsFrom(const pEnv: string): Cardinal;
begin
  var N: Integer;
  if TryStrToInt(pEnv.Trim, N) and (N >= 1) and (N <= ENV_WAIT_MAX_S) then
    Exit(Cardinal(N) * MS_PER_SEC);
  Result:= T4E_GATE_WAIT_MS;
end;

class procedure TT4eDcc.ResetConfig;
begin
  var Mem: TMemoryStatusEx;
  Mem.dwLength:= SizeOf(Mem);
  var RamGb: Int64:= (if GlobalMemoryStatusEx(Mem) then Int64(Mem.ullTotalPhys shr GB_SHIFT) else 0);
  MaxSlots:= SlotsFrom(GetEnvironmentVariable(T4E_DCC_SLOTS_ENV), CPUCount, RamGb);
  GateWaitMs:= WaitMsFrom(GetEnvironmentVariable(T4E_DCC_MAX_WAIT_ENV));
  DccCounter:= MachineDccCount;
end;

type
  { SEMAPHORE_BASIC_INFORMATION of ntdll }
  TSemBasicInfo = record
    CurrentCount: LongInt;
    MaximumCount: LongInt;
  end;

function NtQuerySemaphore(pHandle: THandle; pInfoClass: Integer; pInfo: Pointer; pInfoLen: ULONG; pRetLen: PULONG): LongInt; stdcall;
  external 'ntdll.dll';

{ Slots of pSem held by anyone and its real size (the size of the FIRST creator: another configuration may have made it);
  held 0 / size MaxSlots when the state cannot be read. }
procedure SemState(pSem: THandle; out pHeld, pSize: Integer);
begin
  var Info: TSemBasicInfo;
  if NtQuerySemaphore(pSem, 0, @Info, SizeOf(Info), nil) = 0 then
  begin
    pHeld:= Info.MaximumCount - Info.CurrentCount;
    pSize:= Info.MaximumCount;
  end
  else
  begin
    pHeld:= 0;
    pSize:= TT4eDcc.MaxSlots;
  end;
end;

function CountDcc: Integer;
begin
  Result:= (if Assigned(TT4eDcc.DccCounter) then TT4eDcc.DccCounter() else TT4eDcc.MachineDccCount);
end;

{ dcc processes of builds that hold no slot (other sessions, other lanes): the machine count minus one per slot that OTHER
  holders have (pSem is held by this caller too). Counting the holders' own compiles as load made the gate block itself. }
function ForeignDcc(pSem: THandle): Integer;
begin
  var Held, Size: Integer;
  SemState(pSem, Held, Size);
  Result:= Max(0, CountDcc - Max(0, Held - 1));
end;

procedure Note(const pLine: string);
begin
  if Assigned(TT4eDcc.OnWaitNote) then
    TT4eDcc.OnWaitNote(pLine)
  else
    WriteLn(ErrOutput, pLine); // dl:ok writeln-in-source@b916 -- REVIEWED 2026-12-18 DCCGATE:  stderr IS the channel: the shard log a battery watcher reads; DLTester has no logger for a fixture's own progress
end;

function BudgetS(pBudgetMs: Int64): Int64;
begin
  Result:= (pBudgetMs + MS_PER_SEC - 1) div MS_PER_SEC;
end;

function Knobs: string;
begin
  Result:= Format('%s=%d, %s=%d s', [T4E_DCC_SLOTS_ENV, TT4eDcc.MaxSlots, T4E_DCC_MAX_WAIT_ENV, TT4eDcc.GateWaitMs div MS_PER_SEC]);
end;

{ Waits for pHandle within what is left of the ONE gate budget (the whole Slot call shares it: 1.68.2 t4e10 hang). A wait that
  does not end at once is announced (pLoad, asked only then, says how full the gate is) and re-announced every NOTE_EVERY_MS. }
procedure WaitOrRaise(pHandle: THandle; const pWhat: string; const pLoad: TFunc<string>; const pWatch: TStopwatch; pBudgetMs: Int64);
begin
  var W: DWORD:= WaitForSingleObject(pHandle, 0);
  if (W = WAIT_OBJECT_0) or (W = WAIT_ABANDONED) then
    Exit;
  var Since: string:= FormatDateTime('hh:nn:ss', Now);
  Note(Format('DLT.T4e.Dcc: waiting for %s (%s) since %s, budget %d s', [pWhat, pLoad(), Since, BudgetS(pBudgetMs)]));
  repeat
    var Left: Int64:= pBudgetMs - pWatch.ElapsedMilliseconds;
    if Left <= 0 then
      Break;
    W:= WaitForSingleObject(pHandle, Cardinal(Min(Left, NOTE_EVERY_MS)));
    if (W = WAIT_OBJECT_0) or (W = WAIT_ABANDONED) then
      Exit;
    if pWatch.ElapsedMilliseconds < pBudgetMs then
      Note(Format('DLT.T4e.Dcc: still waiting for %s since %s (%d s)', [pWhat, Since, pWatch.ElapsedMilliseconds div MS_PER_SEC]));
  until False;
  CloseHandle(pHandle);
  raise ET4eDcc.CreateFmt('DLT.T4e.Dcc: %s not got within the %d ms gate budget (waited since %s; %s)',
    [pWhat, pBudgetMs, Since, Knobs]);
end;

procedure ReleaseHeld(pSem, pMutex: THandle);
begin
  if pSem <> 0 then
  begin
    ReleaseSemaphore(pSem, 1, nil);
    CloseHandle(pSem);
  end;
  if pMutex <> 0 then
  begin
    ReleaseMutex(pMutex); // dl:ok ignored-must-use-result@0189 -- REVIEWED 2026-12-08 DTEST4E-LINT: release on a cleanup path: a failed release leaves nothing to undo and must not mask the original error
    CloseHandle(pMutex);
  end;
end;

class function TT4eDcc.Slot(pRepoBuild: Boolean): IT4eSlot;  // dl:ok boolean-flag-parameter@ac94 -- REVIEWED 2026-12-07 TWINLINT: test helper switch: the flag picks between two near-identical fixture setups, a split would duplicate the helper body
begin
  var Watch: TStopwatch:= TStopwatch.StartNew;
  var Cap: Integer:= Max(1, MaxSlots);
  { TWINTIMEOUT 1.71: between BeginTwinBudget and EndTwinBudget the Slot calls of one twin share ONE budget }
  var Budget: Int64:= Max(0, Int64(GateWaitMs) - (if GTwinBudget then TInterlocked.Read(GSpentMs) else 0));
  var Mutex: THandle:= 0;
  if pRepoBuild then
  begin
    var Key: string:= THashMD5.GetHashString(LowerCase(TDLPaths.RepoRoot));
    Mutex:= CreateMutex(nil, False, PChar('Global\' + MUTEX_PREFIX + Key));
    if Mutex = 0 then
      Mutex:= CreateMutex(nil, False, PChar('Local\' + MUTEX_PREFIX + Key));
    if Mutex = 0 then
      raise ET4eDcc.Create('DLT.T4e.Dcc: checkout mutex: ' + SysErrorMessage(GetLastError));
    WaitOrRaise(Mutex, 'the checkout build mutex',
      function: string
      begin
        Result:= 'another build of this checkout runs';
      end, Watch, Budget);
  end;
  var Sem: THandle:= CreateSemaphore(nil, Cap, Cap, PChar(if SemaphoreName = '' then SEM_NAME else SemaphoreName));
  if Sem = 0 then
    Sem:= CreateSemaphore(nil, Cap, Cap, SEM_NAME_LOCAL);
  if Sem = 0 then
  begin
    ReleaseHeld(0, Mutex);
    raise ET4eDcc.Create('DLT.T4e.Dcc: slot semaphore: ' + SysErrorMessage(GetLastError));
  end;
  try
    var S: THandle:= Sem;
    WaitOrRaise(Sem, 'a dcc slot',
      function: string
      begin
        var Held, Size: Integer;
        SemState(S, Held, Size);
        Result:= Format('%d/%d slots held, %d dcc on the machine', [Held, Size, TT4eDcc.MachineDccCount]);
      end, Watch, Budget);
  except
    ReleaseHeld(0, Mutex);
    raise;
  end;
  { builds that hold no slot (other sessions) can saturate the machine: wait (bounded) while they alone run Cap dcc. The
    verdict is the LAST count the loop saw, never a fresh one (1.70 INT2: the loop saw 2, a re-count saw 3 and 122 tests
    raised "after the 1800000 ms budget" 26-71 s in). }
  var Foreign: Integer:= ForeignDcc(Sem);
  if Foreign >= Cap then
  begin
    var Since: string:= FormatDateTime('hh:nn:ss', Now);
    Note(Format('DLT.T4e.Dcc: waiting for the machine''s foreign dcc count %d to drop below %d since %s, budget %d s',
      [Foreign, Cap, Since, BudgetS(Budget)]));
    var NextNote: Int64:= Watch.ElapsedMilliseconds + NOTE_EVERY_MS;
    while Foreign >= Cap do
    begin
      var Left: Int64:= Budget - Watch.ElapsedMilliseconds;
      if Left <= 0 then
      begin
        ReleaseHeld(Sem, Mutex);
        raise ET4eDcc.CreateFmt('DLT.T4e.Dcc: the machine still runs %d foreign dcc processes (cap %d) after the %d ms gate budget (waited since %s; %s; busy: %s)',
          [Foreign, Cap, Budget, Since, Knobs, BusyCompilers]);
      end;
      Sleep(Cardinal(Min(Left, COUNT_POLL_MS)));
      Foreign:= ForeignDcc(Sem);
      if (Foreign >= Cap) and (Watch.ElapsedMilliseconds >= NextNote) then
      begin
        Note(Format('DLT.T4e.Dcc: still waiting for the foreign dcc count %d to drop below %d since %s (%d s)',
          [Foreign, Cap, Since, Watch.ElapsedMilliseconds div MS_PER_SEC]));
        Inc(NextNote, NOTE_EVERY_MS);
      end;
    end;
  end;
  TInterlocked.Add(GSpentMs, Watch.ElapsedMilliseconds);
  Result:= TT4eSlot.Create(Sem, Mutex, Watch.ElapsedMilliseconds);
end;

class function TT4eDcc.BuildOk(const pLog: string; const pMarkers: array of string; const pErrorRx: string): Boolean;
begin
  Result:= True;
  for var M: string in pMarkers do
    if not pLog.Contains(M) then
      Exit(False);
  if (pErrorRx <> '') and TRegEx.IsMatch(pLog, pErrorRx) then
    Result:= False;
end;

class function TT4eDcc.RunRepoBat(const pBat: string; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['/c', pBat];
  for var S: string in pArgs do
    A:= A + [S];
  var Held: IT4eSlot:= Slot(True); // dl:ok write-only-local@3d55 -- REVIEWED 2026-12-06 DTEST4E: the reference IS the held gate slot; dropping it releases the slot
  Result:= TDLProcess.Run('cmd.exe', A, TPath.GetDirectoryName(pBat), T4E_BUILD_TIMEOUT_MS);
  Held:= nil;
end;

function NewestSource(const pDir: string): TDateTime;
begin
  Result:= 0;
  if not TDirectory.Exists(pDir) then
    Exit;
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    var IsSrc: Boolean:= False;
    for var S: string in SRC_EXTS do
      if Ext = S then
        IsSrc:= True;
    if IsSrc then
    begin
      var T: TDateTime:= TFile.GetLastWriteTimeUtc(F);
      if T > Result then
        Result:= T;
    end;
  end;
end;

class function TT4eDcc.Fresh(const pExe, pBat: string; const pSourceDirs: array of string): Boolean;
begin
  Result:= False;
  if GetEnvironmentVariable('DLTESTER_T4E_REBUILD') = '1' then
    Exit;
  if not TFile.Exists(pExe) then
    Exit;
  var ExeT: TDateTime:= TFile.GetLastWriteTimeUtc(pExe);
  if TFile.GetLastWriteTimeUtc(pBat) > ExeT then
    Exit;
  for var D: string in pSourceDirs do
    if NewestSource(D) > ExeT then
      Exit;
  Result:= True;
end;

{ Removes the exe of an earlier compile in the same folder. Windows (and a virus scanner) can hold an exe for a moment after it ran, and dcc64 then stops
  with F2039 "Could not create output file" (t4e3 K3, 1 of 4 runs). Bounded: an exe that stays locked is left for dcc64 to report. }
procedure RemoveOldExe(const pExe: string);
const
  TRIES    = 50;
  PAUSE_MS = 200;
begin
  for var I: Integer:= 1 to TRIES do
  begin
    if not TFile.Exists(pExe) or System.SysUtils.DeleteFile(pExe) then
      Exit;
    Sleep(PAUSE_MS);
  end;
end;

class function TT4eDcc.Dcc64(const pDir, pDpr, pSwitches: string): TDLProcResult;
begin
  TDirectory.CreateDirectory(TPath.Combine(pDir, 'bin'));
  TDirectory.CreateDirectory(TPath.Combine(pDir, 'dcu'));
  RemoveOldExe(TPath.Combine(pDir, 'bin\' + TPath.ChangeExtension(pDpr, '.exe')));
  var Bat: string:= TPath.Combine(pDir, 't4e_dcc.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + T4E_RSVARS + '"'#13#10'cd /d "' + pDir + '"'#13#10 +
    'dcc64 -Q -B -E"' + pDir + '\bin" -NU"' + pDir + '\dcu" ' + pSwitches + ' ' + pDpr + #13#10 +
    'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  var Held: IT4eSlot:= Slot(False); // dl:ok write-only-local@138e -- REVIEWED 2026-12-06 DTEST4E: the reference IS the held gate slot; dropping it releases the slot
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pDir, T4E_BUILD_TIMEOUT_MS);
  Held:= nil;
end;

class function TT4eDcc.MsBuild(const pDproj, pConfig, pPlatform: string): TDLProcResult;  // dl:ok data-clump@6e92 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario
begin
  var Dir: string:= TPath.GetDirectoryName(pDproj);
  var BatDir: string:= TDLWorkDir.New('t4e_msbuild');
  var Bat: string:= TPath.Combine(BatDir, 't4e_msbuild.bat'); // the run's work folder, never the project folder: a leftover bat dirtied the working tree (TEST-CONV4)
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + T4E_RSVARS + '"'#13#10'cd /d "' + Dir + '"'#13#10 +
    'msbuild /t:Build /p:Config=' + pConfig + ' /p:Platform=' + pPlatform + ' /v:normal "' + TPath.GetFileName(pDproj) + '"'#13#10 +
    'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  try
    var Held: IT4eSlot:= Slot(False); // dl:ok write-only-local@138e -- REVIEWED 2026-12-06 DTEST4E: the reference IS the held gate slot; dropping it releases the slot
    Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], Dir, T4E_BUILD_TIMEOUT_MS);
    Held:= nil;
  finally
    TDLWorkDir.Drop(BatDir);
  end;
end;

class function TT4eDcc.GatedRun(const pExe: string; const pArgs: array of string; const pWorkDir: string;
  pTimeoutMs: Cardinal): TDLProcResult;
begin
  var Held: IT4eSlot:= Slot(False); // dl:ok write-only-local@138e -- REVIEWED 2026-12-06 DTEST4E: the reference IS the held gate slot; dropping it releases the slot
  Result:= TDLProcess.Run(pExe, pArgs, pWorkDir, pTimeoutMs);
  Held:= nil;
end;

class function TT4eDcc.EndedFromOutside(pExitCode: Integer; const pOutput: string): Boolean;
begin
  Result:= (pExitCode <> 0) and not TRegEx.IsMatch(pOutput, '\b(Error|Fatal)\b');
end;

class function TT4eDcc.RunCompiler(const pExe: string; const pArgs: array of string; const pWorkDir: string; pTimeoutMs: Cardinal): TDLProcResult;
const
  ENDED = 'the compiler was ended from outside, twice: exit code %d and no error message (another process on this machine kills compilers?)';
begin
  Result:= TDLProcess.Run(pExe, pArgs, pWorkDir, pTimeoutMs);
  if Result.TimedOut or not EndedFromOutside(Result.ExitCode, Result.Both) then Exit;
  Result:= TDLProcess.Run(pExe, pArgs, pWorkDir, pTimeoutMs);
  if not Result.TimedOut and EndedFromOutside(Result.ExitCode, Result.Both) then
    Result.StdErr:= Result.StdErr + sLineBreak + Format(ENDED, [Result.ExitCode]);
end;

class function TT4eDcc.FirebirdEmbed(const pTarget: string): string;
begin
  Result:= TDLFbScratch.Embed(pTarget);
end;

{ TT4eExeSpec }

class function TT4eExeSpec.Std(const pBat, pExe: string): TT4eExeSpec;
begin
  Result:= Default(TT4eExeSpec);
  Result.Bat:= pBat;
  Result.Exe:= pExe;
  Result.Markers:= ['BUILD_EXITCODE=0'];
  Result.ErrorRx:= '\[dcc\w*\] Error|: error ';
  Result.Skip:= skNone;
  Result.Verdict:= vdSummary;
  Result.SummaryRx:= '^SUMMARY ';
  Result.SourceDirs:= [];
end;

{ TT4eExe }

class function TT4eExe.Ids(pVerdict: TT4eVerdict): TArray<string>;
begin
  Result:= [TT4eExeIds.BUILD, TT4eExeIds.EXE, TT4eExeIds.SKIPS, TT4eExeIds.SUMMARY, TT4eExeIds.PASS];
  if pVerdict = vdFailLines then
    Result:= [TT4eExeIds.BUILD, TT4eExeIds.EXE, TT4eExeIds.PASS];
end;

function LinesOf(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

procedure NotReached(pRec: TC4Rec; const pIds: TArray<string>; pFrom: Integer);
begin
  for var I: Integer:= pFrom to High(pIds) do
    pRec.Add(pIds[I], False, NOT_REACHED);
end;

/// <summary>Runs a test exe the way the runners do (& $bin *> $log): both streams into one log FILE through a bat, then
/// decodes it as UTF-8, falling back to ANSI (a test exe may print bytes that are not UTF-8, e.g. FbImportTests).</summary>
function RunToLog(const pExe: string; const pArgs: array of string; const pWorkDir: string): TDLProcResult;
begin
  var Log: string:= TPath.Combine(pWorkDir, 't4e_run.log');
  var Bat: string:= TPath.Combine(pWorkDir, 't4e_run.bat');
  var Cmd: string:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do
    Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
  TFile.WriteAllText(Bat, '@echo off'#13#10 + Cmd + ' > "' + Log + '" 2>&1'#13#10'exit /b %ERRORLEVEL%'#13#10, TEncoding.ASCII);
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pWorkDir);
  var Bytes: TBytes:= [];
  if TFile.Exists(Log) then
    Bytes:= TFile.ReadAllBytes(Log);
  try
    Result.StdOut:= TEncoding.UTF8.GetString(Bytes);
  except // dl:ok try-except-swallowed@033d -- REVIEWED 2026-12-06 DTEST4E: not swallowed, the handler decodes the same bytes as ANSI (non-UTF-8 test output)
    on EEncodingError do
      Result.StdOut:= TEncoding.ANSI.GetString(Bytes);
  end;
  Result.StdErr:= '';
end;

class function TT4eExe.Check(pRec: TC4Rec; const pSpec: TT4eExeSpec; const pTag: string): string; // dl:ok too-many-exit-points@f4dd, method-order@dc8f -- REVIEWED 2026-12-06 DTEST4E: one Exit per early "exit 1" of the runners this mirrors, so a later check is recorded as not reached; REVIEWED 2026-12-07 TWINLINT: test helper class: body order follows the test-area layout, no behavioural effect
begin
  Result:= '';
  var Ids: TArray<string>:= TT4eExe.Ids(pSpec.Verdict);
  var Fx: TC4Fx:= TC4Fx.Create(pTag);
  try
    var Out: string:= TPath.Combine(Fx.Work, 'out');
    TDirectory.CreateDirectory(Out);
    var Bat: string:= TDLPaths.Repo(pSpec.Bat);
    var Exe: string:= if pSpec.OutDirArg then TPath.Combine(Out, pSpec.Exe) else TDLPaths.Repo(pSpec.Exe);
    { 1. build (or reuse a fresh repo exe) }
    if not TFile.Exists(Bat) then
    begin
      pRec.Add(Ids[0], False, 'build script missing: ' + Bat);
      NotReached(pRec, Ids, 1);
      Exit;
    end;
    var Dirs: TArray<string>:= [TDLPaths.Repo('src'), TPath.GetDirectoryName(Exe)];
    for var D: string in pSpec.SourceDirs do
      Dirs:= Dirs + [TDLPaths.Repo(D)];
    if (not pSpec.OutDirArg) and TT4eDcc.Fresh(Exe, Bat, Dirs) then
      pRec.Add(Ids[0], True, 'reused: the exe is newer than its bat and every source')
    else
    begin
      var BArgs: TArray<string>:= [];
      if pSpec.OutDirArg then
        BArgs:= [Out];
      var B: TDLProcResult:= TT4eDcc.RunRepoBat(Bat, BArgs);
      var Ok: Boolean:= TT4eDcc.BuildOk(B.Both, pSpec.Markers, pSpec.ErrorRx);
      pRec.Add(Ids[0], Ok, 'the test runner did not build: ' + Copy(B.Both, Length(B.Both) - LOG_TAIL, LOG_TAIL));
      if not Ok then
      begin
        NotReached(pRec, Ids, 1);
        Exit;
      end;
    end;
    { 2. exe }
    if not TFile.Exists(Exe) then
    begin
      pRec.Add(Ids[1], False, 'test exe not found: ' + Exe);
      NotReached(pRec, Ids, 2);
      Exit;
    end;
    pRec.Add(Ids[1], True);
    { 3. run, with the embedded Firebird when the runner makes one }
    var Embed: string:= '';
    var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
    var SavedEmbed: string:= GetEnvironmentVariable('DL_TEST_FB_EMBED');
    if pSpec.Fb then
    begin
      Embed:= TT4eDcc.FirebirdEmbed(TPath.Combine(Fx.Work, 'fb'));
      SetEnvironmentVariable('DL_TEST_FB_EMBED', PChar(Embed));
      if Embed <> '' then
        SetEnvironmentVariable('FIREBIRD', PChar(Embed));
    end;
    var R: TDLProcResult;
    try
      var EArgs: TArray<string>:= [];
      for var A: string in pSpec.ExeArgs do
        EArgs:= EArgs + [A.Replace('{repo}', TDLPaths.RepoRoot).Replace('{out}', Out)];
      R:= RunToLog(Exe, EArgs, Fx.Work);
    finally
      if pSpec.Fb then
      begin
        SetEnvironmentVariable('FIREBIRD', PChar(SavedFb));
        SetEnvironmentVariable('DL_TEST_FB_EMBED', PChar(SavedEmbed));
      end;
    end;
    Result:= R.Both;
    var Lines: TArray<string>:= LinesOf(Result);
    if pSpec.Verdict = vdFailLines then
    begin
      var Fails: Integer:= 0;
      for var L: string in Lines do
        if L.StartsWith('FAIL') then
          Inc(Fails);
      pRec.Add(Ids[2], (Fails = 0) and (R.ExitCode = 0), Format('FAIL lines=%d exit=%d', [Fails, R.ExitCode]));
      Exit;
    end;
    { 4. SKIP policy }
    var Skips: TArray<string>:= [];
    for var L: string in Lines do
      if L.StartsWith('SKIP') then
        Skips:= Skips + [L];
    var SkipOk: Boolean:= True;
    case pSpec.Skip of
      skNone:
        SkipOk:= Length(Skips) = 0;
      skFbLive:
        SkipOk:= not (((Length(Skips) > 0) and (Embed <> '')) or (Length(Skips) > 1));
      skAllowRx:
        for var S: string in Skips do
          if not TRegEx.IsMatch(S, pSpec.AllowSkipRx) then
            SkipOk:= False;
      skIgnore:
        SkipOk:= True;
    end;
    pRec.Add(Ids[2], SkipOk, Format('%d SKIP line(s): %s', [Length(Skips), string.Join(' | ', Skips)]));
    if not SkipOk then
    begin
      NotReached(pRec, Ids, IX_SUMMARY);
      Exit;
    end;
    { 5. summary + pass }
    var Sum: string:= '';
    for var L: string in Lines do
      if TRegEx.IsMatch(L, pSpec.SummaryRx) then
        Sum:= L;
    pRec.Add(Ids[IX_SUMMARY], Sum <> '', 'no summary line (the runner crashed); exit=' + IntToStr(R.ExitCode));
    if Sum = '' then
    begin
      NotReached(pRec, Ids, IX_PASS);
      Exit;
    end;
    var Pass: Boolean:= (R.ExitCode = 0) and TRegEx.IsMatch(Sum, 'fail=0\b') and
      ((pSpec.SummaryAlsoRx = '') or TRegEx.IsMatch(Sum, pSpec.SummaryAlsoRx));
    pRec.Add(Ids[IX_PASS], Pass, Format('exit=%d summary=[%s]', [R.ExitCode, Sum]));
  finally
    Fx.Free;
  end;
end;

initialization
  TT4eDcc.ResetConfig;

end.
