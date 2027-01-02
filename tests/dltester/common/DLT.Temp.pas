unit DLT.Temp;

/// <summary>Temp hygiene for the DLTester exes (PLAN-dltester-temp-hygiene-and-progress
/// section 1): ONE temp root per run, per-test folders under it that are deleted when
/// their test ends, the whole root deleted at run end, and crashed runs swept at start.</summary>
/// <remarks>Layout: &lt;base&gt;\&lt;runId&gt;\ with work\ (NewTestDir folders),
/// tmp\ (TEMP / TMP / DRAGLINT_TEMP of the tester and every child it spawns) and
/// progress.json. Base = DLTESTER_TEMP, else %TEMP%\dltester as the tester saw it at
/// start-up, never a place in the user temp folder (TDLTemp.SafeTemp), always in LONG form (an 8.3 base is expanded). runId = yyyymmdd-hhnnss-&lt;pid&gt;; the trailing pid names the owner for the
/// stale sweep. The folders of FAILED tests (and of fixtures with a failure) stay, nothing else;
/// DLTESTER_KEEP_TEMP=0 deletes those too. Thread-safe: every public member takes the run lock.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

const
  /// <summary>Age in seconds after which a dead run's root is swept (plan: 1 h).</summary>
  DLT_STALE_RUN_SEC = 3600;
  /// <summary>The variable that sends the plugin's logs to another folder (DragLint.Plugin.LogPaths reads it).</summary>
  DLT_PLUGIN_LOG_ENV = 'DRAGLINT_PLUGIN_LOG_DIR';
  /// <summary>The store of undo-change: each repair a test writes lands in it, so it is never the one of the user (2.12).</summary>
  DLT_LAST_CHANGE_ENV = 'DRAGLINT_LAST_CHANGE_DIR';
  /// <summary>1 = DLBattery runs only some areas, so what the whole battery stages before is not there; 0 = a whole run; not set = the tester was started by itself.</summary>
  DLT_PARTIAL_ENV = 'DLTESTER_PARTIAL';
  /// <summary>Default delete attempts of DeleteTree (200 ms apart).</summary>
  DLT_DELETE_TRIES = 10;
  /// <summary>The file every run root carries (TDLTempRun.Create writes it); SweepStale deletes only a folder
  /// that holds it AND whose name is a run id, never another folder of a shared DLTESTER_TEMP (REVFIX-166).</summary>
  DLT_RUN_MARKER = 'dltester-run.marker';
  /// <summary>The file a run root carries instead once it holds only the folders of red tests: SweepStale leaves it alone.</summary>
  DLT_KEPT_MARKER = 'dltester-kept.marker';
  /// <summary>The folders of a red run go this many hours after the run (SweepKept); the owner's space rule.</summary>
  DLT_KEPT_HOURS = 48;
  /// <summary>How a tester's line on stderr begins that says which folders of red tests it kept; DLBattery repeats it.</summary>
  DLT_KEPT_NOTE = 'DLT.Temp: kept ';
  /// <summary>How the line begins that names the run root which the tester itself still holds. Its exit cleaner deletes it; DLBattery does it too,
  /// because the cleaner ends with the job of the tester.</summary>
  DLT_HELD_NOTE = 'DLT.Temp: held until the tester has ended, then deleted: ';
  /// <summary>Where the work folders go when TEMP is the user temp folder: this folder of the drive the program runs from.</summary>
  DLT_OWN_TEMP = '\TEMP\dlt';  // dl-hyg:ok the one place that names it

  /// <summary>How the name of a battery's log folder begins when the caller names none.</summary>
  DLT_LOG_PREFIX = 'draglint_battery_';
  /// <summary>How the names of DLBattery's work folders begin: of a run, of the evidence of a full run, and of the logs of a battery.</summary>
  DLT_RUN_PREFIXES: array[0..2] of string = ('dltester-run-', 'dltester-exe-', DLT_LOG_PREFIX);

type
  /// <summary>One run's temp root and the scope registry of the folders made under it.</summary>
  /// <remarks>Scopes: a folder made between EnterTest and LeaveTest belongs to that test;
  /// one made outside a test but inside EnterFixture..LeaveFixture belongs to the
  /// fixture ([SetupFixture] work); anything else belongs to the run. Leaving a scope
  /// deletes its folders on PASS, and on FAIL when KeepFailed is off.
  /// DUnitX keeps ONE [TearDown] per fixture class (a derived class's replaces a base
  /// class's), so the scope ends are driven by the run logger (DLT.RunLogger), never by a
  /// fixture method a subclass could shadow.</remarks>
  TDLTempRun = class
  private
    FBase: string;
    FRunId: string;
    FRoot: string;
    FKeepFailed: Boolean;
    FLock: TObject;
    FInTest: Boolean;
    FInFixture: Boolean;
    FTestDirs: TList<string>;
    FFixtureDirs: TList<string>;
    FKept: TList<string>;
    FTestMade: TList<string>;
    FFixtureMade: TList<string>;
    FUndeleted: TList<string>;
    FUndeletedTotal: Integer;
    procedure Keep(const pDir: string);
    function IsKept(const pDir: string): Boolean;
    procedure LeaveScope(const pDirs, pMade: TList<string>; pFailed: Boolean);
  public
    /// <summary>Creates the run root &lt;pBase&gt;\&lt;pRunId&gt; with its work\ and tmp\ folders.</summary>
    /// <param name="pBase">The folder all runs live under; created when missing.</param>
    /// <param name="pRunId">The run id; must end in -&lt;pid&gt; of the owning process for the stale sweep.</param>
    /// <param name="pKeepFailed">True keeps the folders of failed tests / fixtures (the default of the process run; DLTESTER_KEEP_TEMP=0 turns it off).</param>
    constructor Create(const pBase, pRunId: string; pKeepFailed: Boolean);
    /// <summary>Frees the registry; does NOT delete the root (EndRun does).</summary>
    destructor Destroy; override;
    /// <summary>A fresh, empty folder under work\, owned by the current scope.</summary>
    /// <param name="pFixture">Fixture name (class name); sanitised and shortened for the path.</param>
    /// <param name="pTest">Test name or a short tag; sanitised and shortened.</param>
    /// <returns>The absolute path; the folder exists.</returns>
    function NewTestDir(const pFixture, pTest: string): string;
    /// <summary>Remembers a folder that the running test or fixture made and that lives longer than it: it goes at the run end,
    /// but stays when that test or fixture failed.</summary>
    /// <param name="pDir">A folder under work\.</param>
    procedure NoteMade(const pDir: string);
    /// <summary>Takes over a folder a test is done with: it goes when the running test or fixture ends green and stays when it is red.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>False when the caller has to delete it himself: no test and no fixture runs, the folder is not under work\, or nothing is kept.</returns>
    function DropLater(const pDir: string): Boolean;
    /// <summary>For a test of a runner that has to clean up after itself.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>True when it is gone, or was given back by DropLater and goes with the verdict of the running test.</returns>
    function GivenBack(const pDir: string): Boolean;
    /// <summary>Starts a fixture scope (the logger's OnStartTestFixture).</summary>
    procedure EnterFixture;
    /// <summary>Ends the fixture scope: deletes its folders (kept when pFailed and KeepFailed).</summary>
    /// <param name="pFailed">True when a test of the fixture failed or errored.</param>
    procedure LeaveFixture(pFailed: Boolean);
    /// <summary>Starts a test scope (the logger's OnBeginTest).</summary>
    procedure EnterTest;
    /// <summary>Ends the test scope: deletes its folders (kept when pFailed and KeepFailed).</summary>
    /// <param name="pFailed">True when the test failed or errored.</param>
    procedure LeaveTest(pFailed: Boolean);
    /// <summary>Deletes the run root, sparing only kept folders.</summary>
    /// <returns>The number of items the sweep found left behind under work\ and tmp\
    /// besides kept folders (0 = every test cleaned up after itself).</returns>
    /// <remarks>With no kept folder the root itself is gone afterwards; with one it carries DLT_KEPT_MARKER from then on. Best effort on a
    /// file a straggler still holds (retried, then reported on ErrOutput).</remarks>
    function EndRun: Integer;
    /// <summary>The folders kept for failed tests so far.</summary>
    /// <returns>A copy of the list.</returns>
    function Kept: TArray<string>;
    /// <summary>Records a folder a delete had to leave behind (a file in it is still held open),
    /// so the current test's results line can name it; also written to ErrOutput at once.</summary>
    /// <param name="pNote">One line: the folder and what still holds it (see TDLTemp.Remnant).</param>
    /// <remarks>1.66 TAILS166-D: TDirectory.Delete skips a file it cannot delete and never raises,
    /// so a held folder used to vanish from view until the run-end sweep counted it anonymously.</remarks>
    procedure NoteUndeleted(const pNote: string);
    /// <summary>The notes recorded since the last call; the list is emptied.</summary>
    /// <returns>The notes, oldest first; empty when every delete succeeded.</returns>
    function TakeUndeleted: TArray<string>;
    /// <summary>Notes recorded in this run so far (never reset by TakeUndeleted).</summary>
    property UndeletedTotal: Integer read FUndeletedTotal;
    /// <summary>The base folder all runs live under.</summary>
    property Base: string read FBase;
    /// <summary>The run id (yyyymmdd-hhnnss-pid).</summary>
    property RunId: string read FRunId;
    /// <summary>The run root &lt;Base&gt;\&lt;RunId&gt;.</summary>
    property Root: string read FRoot;
    /// <summary>True when failed tests keep their folders.</summary>
    property KeepFailed: Boolean read FKeepFailed;
  end;

  /// <summary>The process-wide run: begun once by the tester, used by every test.</summary>
  TDLTemp = class  // dl:ok high-response@e6d7 -- REVIEWED 2026-12-03 DTEST-HYG: the process-wide facade of ONE run's lifecycle (begin, scopes, sweep, end); splitting it would scatter the plan's section 1 over units
  public
    /// <summary>Begins the process run (idempotent): sweeps crashed runs, creates the
    /// root and points TEMP, TMP and DRAGLINT_TEMP of this process (and so of every child
    /// it spawns) at &lt;root&gt;\tmp, and the plugin's log folder at &lt;root&gt;\pluginlogs.</summary>
    /// <returns>The run.</returns>
    class function BeginRun: TDLTempRun;
    /// <summary>The process run; begins it on first use.</summary>
    /// <returns>The run (owned by this unit; never free it).</returns>
    class function Run: TDLTempRun;
    /// <summary>Ends the process run: deletes the root (see TDLTempRun.EndRun) and puts
    /// TEMP / TMP / DRAGLINT_TEMP back. Idempotent; a no-op when no run began.</summary>
    /// <returns>Leftover items swept (see TDLTempRun.EndRun); -1 when no run was active.</returns>
    class function EndRun: Integer;
    /// <summary>Called right after the root is deleted: the program stops whatever would write there while it ends.</summary>
    class var AfterEnd: TProc;
    /// <summary>Deletes the run root a tester named as still held (DLT_HELD_NOTE), once that tester is gone.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>False when it is there afterwards: not a run root, its tester still runs, or a file in it is held.</returns>
    class function DeleteLeftRoot(const pDir: string): Boolean;
    /// <summary>A fresh per-test folder in the process run.</summary>
    /// <param name="pFixture">Fixture name.</param>
    /// <param name="pTest">Test name or tag.</param>
    /// <returns>The absolute path; the folder exists.</returns>
    class function NewTestDir(const pFixture, pTest: string): string;
    /// <summary>The base folder: DLTESTER_TEMP, else %TEMP%\dltester as seen at start-up; never in the user temp folder (BaseFor).</summary>
    /// <returns>Absolute path without a trailing delimiter.</returns>
    class function DefaultBase: string;
    /// <summary>The base folder for two given values.</summary>
    /// <param name="pGiven">DLTESTER_TEMP; '' = not set. One in the user temp folder counts as not set.</param>
    /// <param name="pTemp">TEMP; '' = not set.</param>
    /// <returns>Absolute path without a trailing delimiter, outside the user temp folder.</returns>
    class function BaseFor(const pGiven, pTemp: string): string;
    /// <summary>The folder Windows gives this user for temporary files (AppData\Local\Temp), whatever TEMP says.</summary>
    /// <returns>Long form, without a trailing delimiter; '' when Windows names none.</returns>
    class function UserTemp: string;
    /// <summary>True for the user temp folder and everything below it, also in 8.3 form.</summary>
    /// <param name="pDir">A folder; it need not exist. '' is not in it.</param>
    /// <returns>True when a work folder must not go there.</returns>
    class function InUserTemp(const pDir: string): Boolean;
    /// <summary>A TEMP for tests.</summary>
    /// <param name="pTemp">What TEMP says.</param>
    /// <returns>pTemp, or DLT_OWN_TEMP on the drive of this program when pTemp is '' or lies in the user temp folder.</returns>
    class function SafeTemp(const pTemp: string): string;
    /// <summary>Points TEMP and TMP of this process, and so of its children, to SafeTemp when one of them is '' or lies in the user
    /// temp folder; otherwise nothing changes. Runs when this unit starts.</summary>
    /// <exception cref="EInOutError">The new folder cannot be created.</exception>
    class procedure LeaveUserTemp;
    /// <summary>Creates a folder and every missing parent; another process or thread creating the same folder at the
    /// same moment is not an error (INTFIX-167: the shards of a sharded run start together and all create a
    /// not-yet-existing DLTESTER_TEMP base -- one lost the race and died with EInOutError "Cannot create a file when
    /// that file already exists").</summary>
    /// <param name="pDir">The folder; relative to the current directory when not absolute.</param>
    /// <exception cref="EInOutError">The folder still does not exist after the retries (a real error: access denied,
    /// a FILE of that name, an invalid path).</exception>
    /// <remarks>Thread-safe and process-safe; takes no lock.</remarks>
    class procedure EnsureDir(const pDir: string);
    /// <summary>TEMP as the tester saw it before BeginRun redirected it.</summary>
    /// <returns>The path; '' when TEMP was unset.</returns>
    class function OriginalTemp: string;
    /// <summary>A run id for this process at this moment.</summary>
    /// <returns>yyyymmdd-hhnnss-&lt;pid&gt;.</returns>
    class function NewRunId: string;
    /// <summary>The owning pid encoded at the end of a run-root name.</summary>
    /// <param name="pName">A folder name such as 20261203-120000-4242.</param>
    /// <returns>The pid; 0 when the name carries none.</returns>
    class function PidOfRunName(const pName: string): Cardinal;
    /// <summary>True when a process with that id is running.</summary>
    /// <param name="pPid">Process id.</param>
    /// <returns>False for 0 and for an exited process.</returns>
    class function PidAlive(pPid: Cardinal): Boolean;
    /// <summary>Deletes run roots under pBase whose owning pid is gone and that are older
    /// than pMinAgeSec (crashed runs). A live run's root is never touched. A run root is a folder
    /// whose name is a run id (yyyymmdd-hhnnss-&lt;pid&gt;) AND that holds DLT_RUN_MARKER; any other
    /// folder of the base (backup-2024 in a shared DLTESTER_TEMP) is never deleted (REVFIX-166).</summary>
    /// <param name="pBase">The base folder; a missing one sweeps nothing.</param>
    /// <param name="pMinAgeSec">Minimum age (creation time) in seconds; the plan says 3600.</param>
    /// <returns>The number of roots deleted.</returns>
    class function SweepStale(const pBase: string; pMinAgeSec: Integer): Integer;
    /// <summary>Gives the folder of a red run the marker SweepKept goes by; its time is the end of the run.</summary>
    /// <param name="pRoot">The folder.</param>
    /// <param name="pText">What is in it, for a reader.</param>
    /// <remarks>Never raises: a marker that cannot be written is named on stderr, and the folder stays for ever.</remarks>
    class procedure MarkKept(const pRoot, pText: string);
    /// <summary>Deletes the folders of red runs that ended long enough ago.</summary>
    /// <param name="pBase">The folder they stand in; a missing one, or a junction, sweeps nothing.</param>
    /// <param name="pMinAgeHours">Hours since the marker was written.</param>
    /// <param name="pLeft">The folders a delete could not remove, each with what is left in it. They keep their marker with its time, so the next run tries again.</param>
    /// <returns>The number of folders deleted.</returns>
    /// <remarks>Only a folder with DLT_KEPT_MARKER whose name is a run id or begins like a work folder of DLBattery (DLT_RUN_PREFIXES); never a junction, and never
    /// what a junction in it points to. One process at a time sweeps a folder, another one skips it. Never raises for a folder it cannot delete.</remarks>
    class function SweepKept(const pBase: string; pMinAgeHours: Integer; out pLeft: TArray<string>): Integer;
    /// <summary>The form of a path for which Windows has no limit of 260 characters.</summary>
    /// <param name="pPath">A file or folder; it need not exist.</param>
    /// <returns>The full path behind \\?\ (a network path behind \\?\UNC\); a path that has that form already as it is.</returns>
    class function LongPath(const pPath: string): string;
    /// <summary>Deletes a folder tree, retrying while a just-killed child releases a handle.</summary>
    /// <param name="pDir">The folder; '' or missing is a no-op.</param>
    /// <param name="pTries">Attempts, DELETE_RETRY_MS apart (a file the tester itself still holds
    /// open -- an in-process engine's DB -- is only released when the tester exits, so callers
    /// on the test path try briefly and leave the rest to the run end / the exit cleaner).</param>
    /// <returns>True when the folder is gone afterwards.</returns>
    /// <remarks>Never raises. A junction or symbolic link in the tree, or given as the tree, is taken away; what it points to stays. A run root that could not go keeps its marker (it is written again), so the next tester's sweep still knows it as one.</remarks>
    class function DeleteTree(const pDir: string; pTries: Integer = DLT_DELETE_TRIES): Boolean;
    /// <summary>Writes a line to stderr when there is one.</summary>
    /// <param name="pText">The line.</param>
    /// <remarks>The exit cleaner is started without a console and without handles; a plain Writeln ended it with "I/O error 105" (2.13, seven times).</remarks>
    class procedure Say(const pText: string);
    /// <summary>Names what is still inside a folder a delete could not remove (what holds it).</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>Up to three files or folders (a folder ends in `\`), relative to pDir and
    /// comma-separated, then ` +N more` when there are more; '' when the folder is gone or empty.</returns>
    class function Remnant(const pDir: string): string;
    /// <summary>Starts a detached copy of this exe that waits for this process to exit and
    /// then deletes pDir (the run-root remnant the tester's own open handles kept alive).</summary>
    /// <param name="pDir">A run root under the base whose name ends in this process's pid.</param>
    /// <returns>True when the cleaner was started.</returns>
    class function ScheduleDeleteAfterExit(const pDir: string): Boolean;
    /// <summary>Handles the cleaner's command line `--dltester-cleanup &lt;pid&gt; &lt;dir&gt;`:
    /// waits (at most 10 min) for the pid to exit, then deletes dir -- only when dir's name ends
    /// in -&lt;pid&gt; (a cleaner never deletes anything but its tester's run root).</summary>
    /// <param name="pExitCode">0 = deleted (or already gone), 1 = refused or still held.</param>
    /// <returns>True when ParamStr held --dltester-cleanup (the exe must exit with pExitCode).</returns>
    class function HandleCleanupCommandLine(out pExitCode: Integer): Boolean;
  end;


implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  System.Math;

const
  NAME_PART_MAX = 40;
  GUID_TAG_START = 1; { after the opening brace of TGUID.ToString }
  GUID_TAG_LEN = 8;
  DELETE_RETRY_MS = 200;
  MAX_PATH_LONG = 32767;
  SCOPE_DELETE_TRIES = 2;
  REMNANT_NAMES = 3; { files Remnant names before `+N more` }
  LONG_PATH_PREFIX = '\\?\';
  LONG_UNC_PREFIX = '\\?\UNC\';
  UNC_PREFIX = '\\';
  CLEANUP_SWITCH = '--dltester-cleanup';
  CLEANUP_WAIT_MS = 600000;
  { The exit cleaner has time: 30 s, for a file a virus scanner or a child's child lets go late. }
  CLEANUP_TRIES = 150;
  CLEANUP_DIR_ARG = 3;
  SEC_PER_DAY = 86400;
  PROCESS_QUERY_LIMITED_INFORMATION = $1000; { not declared by Winapi.Windows }
  ENSURE_DIR_TRIES = 20; { EnsureDir: attempts while a parallel creator races us }
  ENSURE_DIR_RETRY_MS = 10;

var
  GLock: TObject;
  GRun: TDLTempRun;
  GOrigTemp: string;
  GOrigTmp: string;
  GOrigDlTemp: string;
  GOrigPluginLog: string;
  GOrigLastChange: string;
  GOrigCaptured: Boolean;

function SafePart(const pText: string): string;
begin
  var Chars: TArray<Char>:= pText.ToCharArray;
  for var I: Integer:= 0 to High(Chars) do
    if not CharInSet(Chars[I], ['A'..'Z', 'a'..'z', '0'..'9', '.', '_', '-']) then Chars[I]:= '_';
  Result:= string.Create(Chars);
  if Result = '' then Result:= 'x';
  if Length(Result) > NAME_PART_MAX then Result:= Copy(Result, Length(Result) - NAME_PART_MAX + 1, NAME_PART_MAX);
end;

function ShortTag: string;
begin
  Result:= TGUID.NewGuid.ToString.Substring(GUID_TAG_START, GUID_TAG_LEN);
end;

/// <summary>The long form of an existing folder (C:\Users\SOMEON~1 -> C:\Users\someone);
/// creates it first. The engine canonicalises paths to long form, so a run root in 8.3 form
/// would make every fixture path miss its own index rows.</summary>
function LongPath(const pDir: string): string;
var
  Buf: array[0..MAX_PATH_LONG] of Char;
begin
  TDLTemp.EnsureDir(pDir);
  var N: Cardinal:= GetLongPathName(PChar(pDir), Buf, Length(Buf));
  Result:= if (N > 0) and (N < Cardinal(Length(Buf))) then Copy(string(Buf), 1, N) else pDir;
end;

procedure CaptureOriginalEnv;
begin
  if GOrigCaptured then Exit;
  GOrigTemp:= GetEnvironmentVariable('TEMP');
  GOrigTmp:= GetEnvironmentVariable('TMP');
  GOrigDlTemp:= GetEnvironmentVariable('DRAGLINT_TEMP');
  GOrigPluginLog:= GetEnvironmentVariable(DLT_PLUGIN_LOG_ENV);
  GOrigLastChange:= GetEnvironmentVariable(DLT_LAST_CHANGE_ENV);
  GOrigCaptured:= True;
end;

procedure RestoreEnvVar(const pName, pValue: string);
begin
  SetEnvironmentVariable(PChar(pName), if pValue = '' then nil else PChar(pValue));
end;

{ TDLTempRun }

constructor TDLTempRun.Create(const pBase, pRunId: string; pKeepFailed: Boolean);
begin
  inherited Create;
  FLock:= TObject.Create;
  FTestDirs:= TList<string>.Create;
  FFixtureDirs:= TList<string>.Create;
  FKept:= TList<string>.Create;
  FUndeleted:= TList<string>.Create;
  FTestMade:= TList<string>.Create;
  FFixtureMade:= TList<string>.Create;
  FBase:= LongPath(ExcludeTrailingPathDelimiter(TPath.GetFullPath(pBase)));
  FRunId:= pRunId;
  FKeepFailed:= pKeepFailed;
  FRoot:= TPath.Combine(FBase, FRunId);
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'work'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'tmp'));
  TFile.WriteAllText(TPath.Combine(FRoot, DLT_RUN_MARKER), FRunId); { REVFIX-166: what SweepStale recognises }
end;

destructor TDLTempRun.Destroy;
begin
  FFixtureMade.Free;
  FTestMade.Free;
  FUndeleted.Free;
  FKept.Free;
  FFixtureDirs.Free;
  FTestDirs.Free;
  FLock.Free;
  inherited;
end;

function TDLTempRun.NewTestDir(const pFixture, pTest: string): string;
begin
  TMonitor.Enter(FLock);
  try
    Result:= TPath.Combine(TPath.Combine(FRoot, 'work'), SafePart(pFixture) + '.' + SafePart(pTest) + '-' + ShortTag);
    TDirectory.CreateDirectory(Result);
    if FInTest then FTestDirs.Add(Result)
    else if FInFixture then FFixtureDirs.Add(Result);
    { else: run scope -- EndRun deletes it with the root }
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDLTempRun.IsKept(const pDir: string): Boolean;
begin
  Result:= False;
  for var K: string in FKept do Result:= Result or SameText(K, pDir);
end;

{ EndRun spares whole folders of work\, so of a folder deeper down the one below work\ is kept. }
procedure TDLTempRun.Keep(const pDir: string);
begin
  var Work: string:= IncludeTrailingPathDelimiter(TPath.Combine(FRoot, 'work'));
  var Top: string:= pDir;
  if pDir.StartsWith(Work, True) then Top:= Work + pDir.Substring(Length(Work)).Split(['\'])[0];
  if TDirectory.Exists(Top) and not IsKept(Top) then FKept.Add(Top);
end;

procedure TDLTempRun.NoteMade(const pDir: string);
begin
  TMonitor.Enter(FLock);
  try
    if FInTest then FTestMade.Add(pDir)
    else if FInFixture then FFixtureMade.Add(pDir);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDLTempRun.DropLater(const pDir: string): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    var Dir: string:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(pDir));
    Result:= FKeepFailed and (FInTest or FInFixture) and Dir.StartsWith(IncludeTrailingPathDelimiter(TPath.Combine(FRoot, 'work')), True);
    if not Result then Exit;
    var Dirs: TList<string>:= if FInTest then FTestDirs else FFixtureDirs;
    if not Dirs.Contains(Dir) then Dirs.Add(Dir);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDLTempRun.GivenBack(const pDir: string): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    var Dir: string:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(pDir));
    Result:= not TDirectory.Exists(Dir) or FTestDirs.Contains(Dir) or FFixtureDirs.Contains(Dir);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLTempRun.LeaveScope(const pDirs, pMade: TList<string>; pFailed: Boolean);
begin
  try
    if pFailed and FKeepFailed then
      for var D: string in pDirs.ToArray + pMade.ToArray do Keep(D)
    else
      for var D: string in pDirs do
        if not TDLTemp.DeleteTree(D, SCOPE_DELETE_TRIES) then NoteUndeleted(D + ' -- left: ' + TDLTemp.Remnant(D)); { a held file: the run end retries }
  finally
    pDirs.Clear;
    pMade.Clear;
  end;
end;

procedure TDLTempRun.EnterFixture;
begin
  TMonitor.Enter(FLock);
  try
    FInFixture:= True;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLTempRun.LeaveFixture(pFailed: Boolean);
begin
  TMonitor.Enter(FLock);
  try
    try
      LeaveScope(FFixtureDirs, FFixtureMade, pFailed);
    finally
      FInFixture:= False;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLTempRun.EnterTest;
begin
  TMonitor.Enter(FLock);
  try
    FInTest:= True;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLTempRun.LeaveTest(pFailed: Boolean);
begin
  TMonitor.Enter(FLock);
  try
    try
      LeaveScope(FTestDirs, FTestMade, pFailed);
    finally
      FInTest:= False;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDLTempRun.Kept: TArray<string>;
begin
  TMonitor.Enter(FLock);
  try
    Result:= FKept.ToArray;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDLTempRun.NoteUndeleted(const pNote: string);
begin
  TMonitor.Enter(FLock);
  try
    FUndeleted.Add(pNote);
    Inc(FUndeletedTotal);
  finally
    TMonitor.Exit(FLock);
  end;
  Writeln(ErrOutput, 'DLT.Temp: undeleted ', pNote);
end;

function TDLTempRun.TakeUndeleted: TArray<string>;
begin
  TMonitor.Enter(FLock);
  try
    Result:= FUndeleted.ToArray;
    FUndeleted.Clear;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDLTempRun.EndRun: Integer;
begin
  Result:= 0;
  TMonitor.Enter(FLock);
  try
    if not TDirectory.Exists(FRoot) then Exit;
    for var Sub: string in ['work', 'tmp'] do
    begin
      var Dir: string:= TPath.Combine(FRoot, Sub);
      if not TDirectory.Exists(Dir) then Continue;
      for var Item: string in TDirectory.GetFileSystemEntries(Dir) do
      begin
        if IsKept(Item) then Continue;
        Inc(Result);
        { Both branches delete (the item is ours, inside the run root); the stat only picks folder vs file. }
        if TDirectory.Exists(Item) then TDLTemp.DeleteTree(Item, 1)
        else if not DeleteFile(PChar(Item)) then  // dl:ok stat-gated-destructive@22b3 -- REVIEWED 2026-12-03 DTEST-HYG: both branches delete an item of our own run root; the stat only picks folder vs file
          Writeln(ErrOutput, 'DLT.Temp: could not delete ', Item, ' -- ', SysErrorMessage(GetLastError));
      end;
    end;
    if FKept.Count = 0 then TDLTemp.DeleteTree(FRoot, SCOPE_DELETE_TRIES)
    else
    begin
      { a kept root is not a running tester: --status must not list it }
      if not DeleteFile(PChar(TPath.Combine(FRoot, 'progress.json'))) and (GetLastError <> ERROR_FILE_NOT_FOUND) then
        Writeln(ErrOutput, 'DLT.Temp: progress.json of a kept root not deleted -- ', SysErrorMessage(GetLastError));
      { from now on it holds what somebody may want to read, not what a dead run forgot }
      try
        TDLTemp.MarkKept(FRoot, string.Join(sLineBreak, FKept.ToArray));
        TFile.Delete(TPath.Combine(FRoot, DLT_RUN_MARKER));
      except
        on E: Exception do TDLTemp.Say('DLT.Temp: marker of a kept root: ' + E.Message);  // a red run stays what it is, with or without the marker
      end;
      Writeln(ErrOutput, DLT_KEPT_NOTE, FKept.Count, ' work folder(s) of red tests under ', FRoot);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

{ TDLTemp }

class function TDLTemp.OriginalTemp: string;
begin
  TMonitor.Enter(GLock);
  try
    CaptureOriginalEnv;
    Result:= GOrigTemp;
  finally
    TMonitor.Exit(GLock);
  end;
end;

class function TDLTemp.DefaultBase: string;
begin
  Result:= BaseFor(GetEnvironmentVariable('DLTESTER_TEMP'), OriginalTemp);
end;

class function TDLTemp.BaseFor(const pGiven, pTemp: string): string;
begin
  Result:= if (pGiven <> '') and not InUserTemp(pGiven) then pGiven else TPath.Combine(SafeTemp(pTemp), 'dltester');
  Result:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(Result));
end;

{ The long form of a path whose last parts may not exist; creates nothing. }
function LongName(const pDir: string): string;
var
  Buf: array[0..MAX_PATH_LONG] of Char;
begin
  var N: Cardinal:= GetLongPathName(PChar(pDir), Buf, Length(Buf));
  if (N > 0) and (N < Cardinal(Length(Buf))) then Exit(Copy(string(Buf), 1, N));
  var Parent: string:= ExtractFileDir(pDir);
  Result:= if (Parent = '') or SameText(Parent, pDir) then pDir else TPath.Combine(LongName(Parent), ExtractFileName(pDir));
end;

class function TDLTemp.UserTemp: string;
begin
  Result:= TPath.GetCachePath; { asks Windows, not LOCALAPPDATA: a lane may have changed that }
  if Result <> '' then Result:= LongName(TPath.Combine(Result, 'Temp'));
end;

class function TDLTemp.InUserTemp(const pDir: string): Boolean;
begin
  var User: string:= UserTemp;
  Result:= (pDir <> '') and (User <> '') and
    IncludeTrailingPathDelimiter(LongName(ExcludeTrailingPathDelimiter(TPath.GetFullPath(pDir)))).StartsWith(IncludeTrailingPathDelimiter(User), True);
end;

class function TDLTemp.SafeTemp(const pTemp: string): string;
begin
  Result:= if (pTemp <> '') and not InUserTemp(pTemp) then pTemp else ExtractFileDrive(GetModuleName(0)) + DLT_OWN_TEMP;
end;

class procedure TDLTemp.LeaveUserTemp;
begin
  var Temp: string:= GetEnvironmentVariable('TEMP');
  var Tmp: string:= GetEnvironmentVariable('TMP');
  var Safe: string:= SafeTemp(Temp);
  if SameText(Safe, Temp) and (Tmp <> '') and not InUserTemp(Tmp) then Exit;
  EnsureDir(Safe);
  SetEnvironmentVariable('TEMP', PChar(Safe));
  SetEnvironmentVariable('TMP', PChar(Safe));
end;

class procedure TDLTemp.EnsureDir(const pDir: string);
begin
  { ForceDirectories checks "exists", then CreateDir: a parallel creator can win in between, and CreateDir then fails
    with ERROR_ALREADY_EXISTS for a folder that now exists. Not an error: retry; a later pass finds it (or its parent). }
  var Full: string:= TPath.GetFullPath(pDir);
  var Err: Cardinal:= 0;
  for var I: Integer:= 1 to ENSURE_DIR_TRIES do
  begin
    if ForceDirectories(Full) then Exit;
    Err:= GetLastError;
    if TDirectory.Exists(Full) then Exit;
    Sleep(ENSURE_DIR_RETRY_MS);
  end;
  raise EInOutError.CreateFmt('DLT.Temp: cannot create the folder %s -- %s', [Full, SysErrorMessage(Err)]);
end;

class function TDLTemp.NewRunId: string;
begin
  Result:= FormatDateTime('yyyymmdd"-"hhnnss', Now) + '-' + IntToStr(GetCurrentProcessId);
end;

class function TDLTemp.PidOfRunName(const pName: string): Cardinal;
begin
  Result:= 0;
  var P: Integer:= pName.LastIndexOf('-');
  if P < 0 then Exit;
  var N: Int64;
  if TryStrToInt64(pName.Substring(P + 1), N) and (N > 0) and (N <= High(Cardinal)) then Result:= Cardinal(N);
end;

class function TDLTemp.PidAlive(pPid: Cardinal): Boolean;
var
  Code: DWORD;
begin
  if pPid = 0 then Exit(False);
  var H: THandle:= OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, pPid);
  if H = 0 then Exit(GetLastError = ERROR_ACCESS_DENIED); { exists, not ours to open }
  try
    Result:= GetExitCodeProcess(H, Code) and (Code = STILL_ACTIVE);
  finally
    CloseHandle(H);
  end;
end;

{ Removes an empty folder or a junction, also a read-only one. }
function RemoveDir(const pLong: string): Boolean;
begin
  Result:= RemoveDirectoryW(PChar(pLong));
  if Result or (GetLastError <> ERROR_ACCESS_DENIED) then Exit;
  SetFileAttributesW(PChar(pLong), FILE_ATTRIBUTE_NORMAL);
  Result:= RemoveDirectoryW(PChar(pLong));
end;

{ Deletes a tree through the \\?\ prefix, so paths past MAX_PATH (an npm node_modules under a long run root) and
  read-only files do not defeat it. pLong is the already prefixed folder, no junction. Best effort: a held entry stays. }
procedure DeleteTreeLong(const pLong: string);
var
  Data: TWin32FindData;
begin
  var H: THandle:= FindFirstFileW(PChar(pLong + '\*'), Data);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    repeat
      var Name: string:= Data.cFileName;
      if (Name = '.') or (Name = '..') then Continue;
      var Item: string:= pLong + '\' + Name;
      if Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY <> 0 then
      begin
        { a reparse point (junction, symlink) is unlinked, never followed }
        if Data.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT = 0 then DeleteTreeLong(Item);
        RemoveDir(Item);
      end
      else if not DeleteFileW(PChar(Item)) then
      begin
        SetFileAttributesW(PChar(Item), FILE_ATTRIBUTE_NORMAL); { read-only }
        DeleteFileW(PChar(Item));
      end;
    until not FindNextFileW(H, Data);
  finally
    Winapi.Windows.FindClose(H);
  end;
end;

class function TDLTemp.LongPath(const pPath: string): string;
begin
  if pPath.StartsWith(LONG_PATH_PREFIX) then Exit(pPath);
  Result:= TPath.GetFullPath(pPath);
  Result:= if Result.StartsWith(UNC_PREFIX) then LONG_UNC_PREFIX + Result.Substring(Length(UNC_PREFIX)) else LONG_PATH_PREFIX + Result;
end;

procedure KeepMarker(const pMarker: string);
begin
  try
    TFile.WriteAllText(pMarker, 'left over');
  except
    on E: Exception do TDLTemp.Say('DLT.Temp: ' + pMarker + ': ' + E.Message);  // the folder may have gone this moment; a delete never raises
  end;
end;

class function TDLTemp.DeleteTree(const pDir: string; pTries: Integer): Boolean;
begin
  if (pDir = '') or not TDirectory.Exists(pDir) then Exit(True);
  var Marker: string:= TPath.Combine(pDir, DLT_RUN_MARKER);
  var IsRunRoot: Boolean:= TFile.Exists(Marker);
  var LastError: string:= '';
  var Long: string:= ExcludeTrailingPathDelimiter(LongPath(pDir));
  for var I: Integer:= 1 to pTries do
  begin
    { not TDirectory.Delete: nothing says that it stops at a junction }
    var Attr: DWORD:= GetFileAttributesW(PChar(Long));
    if (Attr <> INVALID_FILE_ATTRIBUTES) and (Attr and FILE_ATTRIBUTE_REPARSE_POINT = 0) then DeleteTreeLong(Long);
    if not RemoveDir(Long) then LastError:= SysErrorMessage(GetLastError);
    if not TDirectory.Exists(pDir) then Exit(True);
    if I < pTries then Sleep(DELETE_RETRY_MS);
  end;
  Result:= False;
  { Brief callers (a test end, the run end) leave the rest to a later pass and say nothing. }
  if pTries >= DLT_DELETE_TRIES then Say('DLT.Temp: could not delete ' + pDir + ' -- ' + LastError);
  if IsRunRoot and not TFile.Exists(Marker) then KeepMarker(Marker);
end;

class procedure TDLTemp.Say(const pText: string);
begin
  {$I-}
  Writeln(ErrOutput, pText);
  {$I+}
  IOResult; { no stderr: nobody to tell }
end;

class function TDLTemp.Remnant(const pDir: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pDir) then Exit;
  var Items: TArray<string>;
  try
    Items:= TDirectory.GetFileSystemEntries(pDir, TSearchOption.soAllDirectories, nil);
  except
    on E: Exception do Exit('(' + E.Message + ')'); // this only words a note: a folder nobody can list must not end a green run
  end;
  var Root: string:= IncludeTrailingPathDelimiter(pDir);
  var Names: TArray<string>;
  SetLength(Names, Min(Length(Items), REMNANT_NAMES));
  for var I: Integer:= 0 to High(Names) do
  begin
    Names[I]:= ExtractRelativePath(Root, Items[I]);
    if TDirectory.Exists(Items[I]) then Names[I]:= IncludeTrailingPathDelimiter(Names[I]);
  end;
  Result:= string.Join(', ', Names);
  if Length(Items) > REMNANT_NAMES then Result:= Result + Format(' +%d more', [Length(Items) - REMNANT_NAMES]);
end;

class function TDLTemp.ScheduleDeleteAfterExit(const pDir: string): Boolean;
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
begin
  var Exe: string:= GetModuleName(0);
  var CmdLine: string:= Format('"%s" %s %d "%s"', [Exe, CLEANUP_SWITCH, GetCurrentProcessId, ExcludeTrailingPathDelimiter(pDir)]);
  UniqueString(CmdLine);
  Si:= Default(TStartupInfo);
  Si.cb:= SizeOf(Si);
  { INTPS24: the cleaner's TEMP / TMP point at the folder ABOVE the root it deletes. It inherits this process's TEMP
    (<root>\tmp), and an EurekaLog build holds a <GUID>.tmp in its TEMP until it exits -- inside the very tree it must
    delete, so the delete failed and the run root stayed behind (DTEST-HYG temp_growth). }
  var SavedTemp: string:= System.SysUtils.GetEnvironmentVariable('TEMP');
  var SavedTmp: string:= System.SysUtils.GetEnvironmentVariable('TMP');
  SetEnvironmentVariable('TEMP', PChar(ExtractFileDir(pDir)));
  SetEnvironmentVariable('TMP', PChar(ExtractFileDir(pDir)));
  try
    { Break away from a job a battery may wrap us in: the cleaner must outlive this process. }
    Result:= CreateProcess(PChar(Exe), PChar(CmdLine), nil, nil, False,
      DETACHED_PROCESS or CREATE_NO_WINDOW or CREATE_BREAKAWAY_FROM_JOB, nil, PChar(ExtractFileDir(pDir)), Si, Pi);
    if not Result then
      Result:= CreateProcess(PChar(Exe), PChar(CmdLine), nil, nil, False, DETACHED_PROCESS or CREATE_NO_WINDOW, nil,
        PChar(ExtractFileDir(pDir)), Si, Pi);
  finally
    SetEnvironmentVariable('TEMP', PChar(SavedTemp));
    SetEnvironmentVariable('TMP', PChar(SavedTmp));
  end;
  if Result then
  begin
    CloseHandle(Pi.hThread);
    CloseHandle(Pi.hProcess);
  end;
end;

class function TDLTemp.HandleCleanupCommandLine(out pExitCode: Integer): Boolean;
begin
  pExitCode:= 0;
  Result:= (ParamCount >= CLEANUP_DIR_ARG) and SameText(ParamStr(1), CLEANUP_SWITCH);
  if not Result then Exit;
  var Pid: Cardinal:= StrToUIntDef(ParamStr(2), 0);
  var Dir: string:= ParamStr(CLEANUP_DIR_ARG);
  if (Pid = 0) or (PidOfRunName(ExtractFileName(ExcludeTrailingPathDelimiter(Dir))) <> Pid) then
  begin
    pExitCode:= 1; { never delete a folder that is not this pid's run root }
    Exit;
  end;
  var H: THandle:= OpenProcess(SYNCHRONIZE, False, Pid);
  if H <> 0 then
    try
      WaitForSingleObject(H, CLEANUP_WAIT_MS);
    finally
      CloseHandle(H);
    end;
  pExitCode:= if DeleteTree(Dir, CLEANUP_TRIES) then 0 else 1;
end;

{ True for a run-id name yyyymmdd-hhnnss-<pid> (NewRunId); backup-2024 or a tool's work-12345 is not one }
function IsRunIdName(const pName: string): Boolean;
const
  DATE_LEN = 8;
  TIME_END = 15; { the 0-based index of the second dash }
begin
  Result:= (Length(pName) > TIME_END + 1) and (pName[DATE_LEN + 1] = '-') and (pName[TIME_END + 1] = '-');
  for var I: Integer:= 1 to Length(pName) do
    if Result and (I <> DATE_LEN + 1) and (I <> TIME_END + 1) then Result:= CharInSet(pName[I], ['0'..'9']);
end;

class function TDLTemp.DeleteLeftRoot(const pDir: string): Boolean;
begin
  if not TDirectory.Exists(pDir) then Exit(True);
  var Name: string:= ExtractFileName(pDir);
  Result:= IsRunIdName(Name) and not PidAlive(PidOfRunName(Name)) and DeleteTree(pDir);
end;

class function TDLTemp.SweepStale(const pBase: string; pMinAgeSec: Integer): Integer;
begin
  Result:= 0;
  if not TDirectory.Exists(pBase) then Exit;
  for var Dir: string in TDirectory.GetDirectories(pBase) do
  begin
    { REVFIX-166: a shared DLTESTER_TEMP holds other folders that end in -<digits>; only a DLTester run root is ours }
    if not IsRunIdName(ExtractFileName(Dir)) or not TFile.Exists(TPath.Combine(Dir, DLT_RUN_MARKER)) then Continue;
    var Pid: Cardinal:= PidOfRunName(ExtractFileName(Dir));
    if Pid = 0 then Continue; { not a run root }
    if (Pid = GetCurrentProcessId) or PidAlive(Pid) then Continue;
    var AgeSec: Double:= (Now - TDirectory.GetCreationTime(Dir)) * SEC_PER_DAY;
    if AgeSec < pMinAgeSec then Continue;
    if DeleteTree(Dir) then Inc(Result);
  end;
end;

class procedure TDLTemp.MarkKept(const pRoot, pText: string);
begin
  try
    TFile.WriteAllText(TPath.Combine(pRoot, DLT_KEPT_MARKER), pText);
  except
    on E: Exception do Say('DLT.Temp: marker of a kept folder: ' + E.Message);  // the run is over: its verdict does not change
  end;
end;

{ True for a folder that is there and is no junction or symbolic link. }
function IsRealFolder(const pDir: string): Boolean;
begin
  var Attr: DWORD:= GetFileAttributes(PChar(pDir));
  Result:= (Attr <> INVALID_FILE_ATTRIBUTES) and (Attr and FILE_ATTRIBUTE_DIRECTORY <> 0) and (Attr and FILE_ATTRIBUTE_REPARSE_POINT = 0);
end;

{ A name the runner gives: a run id, or a work folder of DLBattery. }
function IsRunnerName(const pName: string): Boolean;
begin
  Result:= IsRunIdName(pName);
  for var P: string in DLT_RUN_PREFIXES do Result:= Result or pName.StartsWith(P, True);
end;

{ The end of a red run. False = no such marker: the folder is not one of a red run, or another process deletes it just now. }
function KeptSince(const pRoot: string; out pTime: TFileTime): Boolean;
var
  Data: TWin32FileAttributeData;
begin
  Result:= GetFileAttributesEx(PChar(TPath.Combine(pRoot, DLT_KEPT_MARKER)), GetFileExInfoStandard, @Data) and
    (Data.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT) = 0);
  if Result then pTime:= Data.ftLastWriteTime;
end;

function HoursSince(const pTime: TFileTime): Double;
const
  TICKS_PER_HOUR = 36_000_000_000.0; { of 100 ns }
var
  Now_: TFileTime;
begin
  GetSystemTimeAsFileTime(Now_);
  Result:= (Int64(Now_) - Int64(pTime)) / TICKS_PER_HOUR;
end;

{ What a delete left behind keeps its marker with the old time, so the next run tries again. }
procedure PutMarkerBack(const pRoot: string; const pTime: TFileTime);
begin
  var Marker: string:= TPath.Combine(pRoot, DLT_KEPT_MARKER);
  if not TFile.Exists(Marker) then TDLTemp.MarkKept(pRoot, 'left over');
  var H: THandle:= CreateFile(PChar(Marker), FILE_WRITE_ATTRIBUTES, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then Exit;
  SetFileTime(H, nil, nil, @pTime);
  CloseHandle(H);
end;

class function TDLTemp.SweepKept(const pBase: string; pMinAgeHours: Integer; out pLeft: TArray<string>): Integer;
var
  Ended: TFileTime;
begin
  Result:= 0;
  pLeft:= nil;
  if not IsRealFolder(pBase) then Exit;
  { the testers of a sharded run start together: the file is gone with its handle, also after a crash }
  var Turn: THandle:= CreateFile(PChar(TPath.Combine(pBase, 'dltester-sweep.lock')), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, FILE_FLAG_DELETE_ON_CLOSE, 0);
  if Turn = INVALID_HANDLE_VALUE then Exit;
  try
    for var Dir: string in TDirectory.GetDirectories(pBase) do
    begin
      if not IsRunnerName(ExtractFileName(Dir)) or not IsRealFolder(Dir) or not KeptSince(Dir, Ended) or (HoursSince(Ended) < pMinAgeHours) then Continue;
      if DeleteTree(Dir, SCOPE_DELETE_TRIES) then
      begin
        Inc(Result);
        Continue;
      end;
      pLeft:= pLeft + [Dir + ' -- left: ' + Remnant(Dir)];
      PutMarkerBack(Dir, Ended);
    end;
  finally
    CloseHandle(Turn);
  end;
end;

class function TDLTemp.BeginRun: TDLTempRun;
begin
  TMonitor.Enter(GLock);
  try
    if GRun <> nil then Exit(GRun);
    CaptureOriginalEnv;
    var Base: string:= DefaultBase;
    EnsureDir(Base);
    SweepStale(Base, DLT_STALE_RUN_SEC);
    var Left: TArray<string>;
    SweepKept(Base, DLT_KEPT_HOURS, Left);
    for var L: string in Left do Say('DLT.Temp: folder of an old red run not deleted: ' + L);
    GRun:= TDLTempRun.Create(Base, NewRunId, GetEnvironmentVariable('DLTESTER_KEEP_TEMP') <> '0');
    var Tmp: string:= TPath.Combine(GRun.Root, 'tmp');
    SetEnvironmentVariable('TEMP', PChar(Tmp));
    SetEnvironmentVariable('TMP', PChar(Tmp));
    SetEnvironmentVariable('DRAGLINT_TEMP', PChar(Tmp));
    SetEnvironmentVariable(DLT_PLUGIN_LOG_ENV, PChar(TPath.Combine(GRun.Root, 'pluginlogs')));
    SetEnvironmentVariable(DLT_LAST_CHANGE_ENV, PChar(TPath.Combine(GRun.Root, 'lastchange')));
    Result:= GRun;
  finally
    TMonitor.Exit(GLock);
  end;
end;

class function TDLTemp.Run: TDLTempRun;
begin
  Result:= BeginRun;
end;

class function TDLTemp.EndRun: Integer;
begin
  TMonitor.Enter(GLock);
  try
    if GRun = nil then Exit(-1);
    try
      { Out of the tree first: a process cwd inside the root would pin it. }
      if not SetCurrentDir(GRun.Base) then Writeln(ErrOutput, 'DLT.Temp: could not leave the run root (cwd) -- its delete may be refused');
      RestoreEnvVar('TEMP', GOrigTemp);
      RestoreEnvVar('TMP', GOrigTmp);
      RestoreEnvVar('DRAGLINT_TEMP', GOrigDlTemp);
      RestoreEnvVar(DLT_PLUGIN_LOG_ENV, GOrigPluginLog);
      RestoreEnvVar(DLT_LAST_CHANGE_ENV, GOrigLastChange);
      Result:= GRun.EndRun;
      if (Length(GRun.Kept) = 0) and TDirectory.Exists(GRun.Root) then
        if ScheduleDeleteAfterExit(GRun.Root) then
          Writeln(ErrOutput, DLT_HELD_NOTE, GRun.Root)
        else
          Writeln(ErrOutput, 'DLT.Temp: could not start the exit cleaner; the next run sweeps ', GRun.Root, ' after 1 h');
    finally
      FreeAndNil(GRun);
      if Assigned(AfterEnd) then AfterEnd();
    end;
  finally
    TMonitor.Exit(GLock);
  end;
end;

class function TDLTemp.NewTestDir(const pFixture, pTest: string): string;
begin
  Result:= Run.NewTestDir(pFixture, pTest);
end;

var GCleanupExit: Integer;

initialization
  GLock:= TObject.Create;
  { The exit cleaner stops here, before any other unit starts: one of them opens a run root, and the cleaner inherits DLTESTER_TEMP, which can
    point INTO the tree it must delete (area hyg sets it for a nested run). Its own new folder then kept that tree alive (area ps2508). }
  if TDLTemp.HandleCleanupCommandLine(GCleanupExit) then Halt(GCleanupExit); { Halt, not ExitProcess: the VCL units must give their global atoms back }
  TDLTemp.LeaveUserTemp; { before any unit makes a folder }

finalization
  TDLTemp.EndRun;
  GLock.Free;

end.
