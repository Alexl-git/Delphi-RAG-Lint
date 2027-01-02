unit DLB.Tester;

/// <summary>Runs a DLTester exe: one process per DUnitX category (a shard), several at a time, or one process for a narrowed run.</summary>
/// <remarks>Port of tests\dltester\run_dltester.ps1, used by the run verb and, in process, by the battery. Every shard runs in its own Job Object, in
/// its own empty folder (no drag-lint.json above it). The environment variables a run sets for its children are put back when it is freed.
/// Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DLB.Load,  // dl:ok uses-global-census@b5f5 -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.Spawn,
  DLB.TestXml;

type
  /// <summary>What a run takes.</summary>
  TDLBTestOptions = record
    /// <summary>Repo root.</summary>
    Repo: string;
    /// <summary>Tester base name.</summary>
    Tester: string;
    /// <summary>Categories or area folders for ONE process.</summary>
    Include: TArray<string>;
    /// <summary>Fixture or test names for ONE process, comma separated.</summary>
    Run: string;
    /// <summary>The engine under test; '' = DLTESTER_ENGINE_EXE, else this tree's build.</summary>
    Exe: string;
    /// <summary>exe, inproc or '' (see TDLBTesterRun.ResolveMode).</summary>
    EngineMode: string;
    /// <summary>Working folder of the run; '' = a new one below TEMP, deleted at the end.</summary>
    WorkDir: string;
    /// <summary>Sharded run of only these categories.</summary>
    Categories: TArray<string>;
    /// <summary>Categories a sharded run leaves out; each is printed as NOT RUN.</summary>
    ExcludeCategories: TArray<string>;
    /// <summary>More shards for a window station of their own (GUI areas always get one); all = every shard, none = no shard.</summary>
    OwnStation: TArray<string>;
    /// <summary>Use the tester exe that is there.</summary>
    NoBuild: Boolean;
    /// <summary>Do not build the helper programs that the chosen categories need.</summary>
    SkipPrepare: Boolean;
    /// <summary>Print the plan and stop.</summary>
    PlanOnly: Boolean;
    /// <summary>Print no line for a passed test.</summary>
    Quiet: Boolean;
    /// <summary>The split plan; '' = tests\dltester\battery\shard-plan.tsv of Repo.</summary>
    PlanFile: string;
    /// <summary>Where the failed tests are written, and nothing else; '' = a new file below TEMP, only when there are any.</summary>
    RedsFile: string;
    /// <summary>Folder of the check lists; '' = TDLBChecks.Dir of Repo.</summary>
    ChecksDir: string;
    /// <summary>Write the check lists of the categories that run instead of comparing with them (DLB.Checks).</summary>
    UpdateChecks: Boolean;
    /// <summary>Cap per shard in minutes; battery\shard-caps.tsv can raise it.</summary>
    TimeoutMin: Integer;
    /// <summary>Shards at a time.</summary>
    ShardJobs: Integer;
    /// <summary>How many engines or compilers one tester may start side by side; 0 = see WorkersFor.</summary>
    Workers: Integer;
    /// <summary>The defaults: DLTester1, 60 minutes, 4 shards.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>The options.</returns>
    class function Defaults(const pRepo: string): TDLBTestOptions; static;
  end;

  /// <summary>One tester process and its result.</summary>
  TDLBShard = class
  public
    /// <summary>Category, or the selection of a narrowed run.</summary>
    Name: string;  // dl:ok public-field@bc8e -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>Filter arguments.</summary>
    Argv: TArray<string>;  // dl:ok public-field@cd34 -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>The categories it runs whole; empty when only a part runs, then its checks are not compared with the lists.</summary>
    Categories: TArray<string>;  // dl:ok public-field@e172 -- REVIEWED 2026-12-24 PARITY27: plain data carrier of the test driver, no invariant to guard
    /// <summary>The other processes of the same category and this one; 1 = it runs whole.</summary>
    Parts: Integer;  // dl:ok public-field@cf8e -- REVIEWED 2026-12-27 TESTS311: plain data carrier of the test driver, no invariant to guard
    /// <summary>Nothing else of this run beside it.</summary>
    Alone: Boolean;  // dl:ok public-field@65ee -- REVIEWED 2026-12-27 TESTS311: plain data carrier of the test driver, no invariant to guard
    /// <summary>Seconds it is expected to take; long ones start first.</summary>
    Expected: Double;  // dl:ok public-field@0b59 -- REVIEWED 2026-12-27 TESTS311: plain data carrier of the test driver, no invariant to guard
    /// <summary>Cap in minutes.</summary>
    CapMin: Integer;  // dl:ok public-field@15c9 -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>Working folder.</summary>
    Dir: string;  // dl:ok public-field@e0ed -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>NUnit XML.</summary>
    Xml: string;  // dl:ok public-field@377c -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>stdout file; stderr = this + '.err'.</summary>
    Log: string;  // dl:ok public-field@5e98 -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>The process; nil before the start and after the end.</summary>
    Child: TDLBChild;  // dl:ok public-field@9686 -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>It has written something. A tester writes its first lines before its first test, so one that is silent for minutes hangs in its start.</summary>
    Spoke: Boolean;  // dl:ok public-field@1fa2 -- REVIEWED 2026-12-28 TESTS311: plain data carrier of the test driver, no invariant to guard
    /// <summary>It was silent after its start, was ended and started once more.</summary>
    Restarted: Boolean;  // dl:ok public-field@0ce2 -- REVIEWED 2026-12-28 TESTS311: plain data carrier of the test driver, no invariant to guard
    /// <summary>Counts. A shard that died or was killed counts as ONE failed test: how many it would have run is not known.</summary>
    Pass, Fail, Skip: Integer;  // dl:ok public-field@ce58, grouped-declaration@ce58 -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard; REVIEWED 2026-12-24 SELFLZ26: the counters of one test result, always read together
    /// <summary>PASS, SKIP (nothing was checked), FAIL, TIMEOUT; '' = never ran.</summary>
    State: string;  // dl:ok public-field@0bdf -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>Exit code; '' when killed or not started.</summary>
    ExitCode: string;  // dl:ok public-field@cf21 -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>Elapsed seconds.</summary>
    Seconds: Double;  // dl:ok public-field@6efb -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>Why it died; '' when it ended by itself.</summary>
    Why: string;  // dl:ok public-field@f719 -- REVIEWED 2026-12-28 TESTS312: plain data carrier of the test driver, no invariant to guard
    /// <summary>The test cases.</summary>
    Cases: TArray<TDLBTestCase>;  // dl:ok public-field@5656 -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard
    /// <summary>Ends the process when it still runs.</summary>
    destructor Destroy; override;
    /// <summary>All tests of the shard.</summary>
    /// <returns>Pass + Fail + Skip.</returns>
    function Tests: Integer;
  end;

  /// <summary>One run of a tester.</summary>
  /// <remarks>Create, MakePlan, Execute, Free; Main does it all.</remarks>
  TDLBTesterRun = class  // dl:ok high-response@e494 -- REVIEWED 2026-12-24 PSINFRA26: one driver class per battery phase, RTL file and string calls make up the count
  strict private
    FOpt: TDLBTestOptions;
    FShards: TObjectList<TDLBShard>;
    FSavedEnv: TDictionary<string, string>;
    FLoad: TDLBLoad;
    FSharded: Boolean;
    FP4: Boolean;
    FMode: string;
    FWork: string;
    FP4File: string;
    FP4Given: string;
    FP4Dir: string;
    FTesterExe: string;
    FOnTick: TProc<string>;
    FReds: TArray<string>;
    procedure SetEnv(const pName, pValue: string);
    function AreasDir: string;
    function ReadPlan: string;
    function AddShard(const pName, pFilter: string; pGui: Boolean; const pCategories: TArray<string>): TDLBShard;
    procedure AddCategory(const pCategory: string; pGui: Boolean);
    procedure OrderShards;
    function PlanSharded: Integer;
    function PlanNarrowed: Integer;
    function PrepareEngine: Integer;
    function Partial: Boolean;
    function Helpers: TArray<string>;
    procedure PrepareHelpers;
    procedure PrepareEvidence;
    procedure JoinEvidence;
    function RunsAlone(const pShard: TDLBShard): Boolean;
    function ChecksDir: string;
    function CasesOfCategory(const pShard: TDLBShard; out pCases: TArray<TDLBTestCase>): Boolean;
    procedure CompareChecks(pShard: TDLBShard);  // dl:ok feature-envy@0378 -- REVIEWED 2026-12-24 PARITY27: the run judges its shard; the shard stays a plain record of one process
    procedure WriteList(const pCategory: string; const pNames: TArray<string>);
    function UpdateLists: Integer;
    procedure CheckGoneCategories(const pAll: TArray<string>);
    function EndedSilent(pShard: TDLBShard): Boolean;
    procedure RunShards;
    procedure Start(pShard: TDLBShard);
    procedure Reap(pShard: TDLBShard; pKilled: Boolean);
    procedure Dead(pShard: TDLBShard; const pState, pWhy: string);
    procedure CheckAreas;
    function RedsPath: string;
    procedure ListReds;
    procedure StopHere(pRunning: TList<TDLBShard>);
    function Verdict: Integer;
    function OwnWork: Boolean;
    class procedure SweepOldReds; static;
    class procedure DeleteWork(const pDir: string; pTries: Integer); static;
    function CleanUp(pExit: Integer): Integer;
  public
    /// <summary>A run with pOpt.</summary>
    /// <param name="pOpt">The options.</param>
    constructor Create(const pOpt: TDLBTestOptions);
    /// <summary>Ends what still runs and restores the environment.</summary>
    destructor Destroy; override;
    /// <summary>The engine mode of a run.</summary>
    /// <param name="pOpt">Its options.</param>
    /// <param name="pEnv">Value of DLTESTER_ENGINE_MODE.</param>
    /// <returns>EngineMode when given; exe when an engine was named, also for a narrowed run; else pEnv; else exe for the full run and inproc for a narrowed one.</returns>
    /// <remarks>In inproc mode TDLEngine.Run tests the code linked into the tester: a run that names an engine must not pass on that.</remarks>
    class function ResolveMode(const pOpt: TDLBTestOptions; const pEnv: string): string; static;
    /// <summary>How many jobs of its own a tester may run side by side (DLT.Workers).</summary>
    /// <param name="pOpt">The options of the run.</param>
    /// <param name="pEnv">Value of DLTESTER_WORKERS.</param>
    /// <param name="pCores">Logical processors of the machine.</param>
    /// <returns>Workers when given; else pEnv; else the processors divided by the shards. One shard at a time is the run of somebody who shares the
    /// machine: it gets the number of a tester started by hand.</returns>
    class function WorkersFor(const pOpt: TDLBTestOptions; const pEnv: string; pCores: Integer): Integer; static;
    /// <summary>The categories of areas that open windows.</summary>
    /// <param name="pAreasDir">tests\dltester\areas.</param>
    /// <returns>Every category declared in an area folder with a unit that uses DLT.GuiDriver, DLT.GuiStop or DLT.OwnStation.</returns>
    class function GuiCategories(const pAreasDir: string): TArray<string>; static;
    /// <summary>Makes the shard list.</summary>
    /// <returns>-1 = go on, 5 = a name that selects nothing, 2 = refused.</returns>
    function MakePlan: Integer;
    /// <summary>Builds the tester, checks the engine, runs the shards and prints the totals.</summary>
    /// <returns>0 green, 1 a test failed or none ran, 2 nothing could run or a shard died, 77 every test was skipped.</returns>
    function Execute: Integer;
    /// <summary>MakePlan, then the plan or Execute.</summary>
    /// <returns>As Execute.</returns>
    function Main: Integer;
    /// <summary>The shards in plan order; a failed area check adds one called areareg.</summary>
    property Shards: TObjectList<TDLBShard> read FShards;
    /// <summary>One line per failed test and dead shard, for the end of the battery.</summary>
    property Reds: TArray<string> read FReds;
    /// <summary>Called about twice a second with what runs now.</summary>
    property OnTick: TProc<string> read FOnTick write FOnTick;
  end;

const
  /// <summary>Exit code of a run or runner that checked nothing.</summary>
  DLB_EXIT_SKIP = 77;
  /// <summary>Exit code of a run in which a given name (test, category, area or runner) matched nothing.</summary>
  DLB_EXIT_NO_MATCH = 5;
  /// <summary>The name --categories takes for the tests without a category.</summary>
  DLB_NO_CATEGORY = 'uncategorised';

/// <summary>Sets DRAGLINT_DOT to the Graphviz of a dev machine when the caller set none; the engine itself looks under %ProgramFiles% only.</summary>
procedure UseDevGraphviz;

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  System.Math,
  System.Hash,
  System.IOUtils,
  System.Generics.Defaults,
  System.RegularExpressions,
  System.SyncObjs,
  DLB.Build,
  DLB.Checks,
  DLB.Discover,  // dl:ok uses-global-census@f8e2 -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.ELog,
  DLB.Engine,
  DLB.Inputs,
  DLB.Plan,
  DLB.Prepare,
  DLB.Reds,
  DLB.Report,
  DLT.JobAtoms,
  DLT.Paths,
  DLT.Temp,
  DLT.Workers;

const
  GO_ON = -1;
  SHARED_FOLDER = 'shared';
  EXIT_GREEN = 0;
  EXIT_RED = 1;
  EXIT_FATAL = 2;
  SLICE_MS = 500;
  { a tester that wrote nothing for this long hangs before its first line; on a full machine a start took up to 70 s }
  SILENT_START_S = 300;
  SILENT_START_ENV = 'DLBATTERY_SILENT_START_S'; { shorter in the test of this }
  MS_PER_MIN = 60_000;
  LISTING_LIMIT_MS = 300_000;
  MS_PER_SEC = 1000;
  TAIL_LINES = 15;
  { the folder of a green area: the other areas wait meanwhile }
  GREEN_DELETE_TRIES = 3;
  PARITY_SHARD = 'parity';
  { Tests that measure seconds: this shard runs when no other one does. }
  TIMING_SHARD = 'timing';
  GONE_SHARD = 'gone-categories';
  MODE_EXE = 'exe';
  MODE_INPROC = 'inproc';
  STATE_PASS = 'PASS';
  STATE_FAIL = 'FAIL';
  STATE_SKIP = 'SKIP';
  STATE_TIMEOUT = 'TIMEOUT';
  NOTE_PREFIX = 'DLT.Note: ';
  REPEAT_PREFIX = NOTE_PREFIX + 'REPEATED '; { DLT.UnderLoad.LOAD_NOTE }
  ERROR_MARK = ': ERROR ';  { the tester names a --run name or category without a test (DLT.EmptyRun) }
  AREAREG_TEST = 'DLT.SelfTest.AreaReg.TDLAreaRegCases.NoAreaRanZeroTestsInTheBatteryReport';
  GUI_UNITS = '\bDLT\.(GuiDriver|GuiStop|OwnStation)\b';
  { the dev machines' Graphviz }
  DEV_GRAPHVIZ = 'C:\Projects\GraphWiz';  // dl:ok hardcoded-absolute-path@95d5 -- REVIEWED 2026-12-24 PSINFRA26: a deliberate developer machine default of the test driver


procedure Say(const pLine: string);
begin
  TDLBReport.Say(pLine);
end;

function Fatal(const pWhy: string): Integer;
begin
  Say('FATAL: ' + pWhy);
  Result:= EXIT_FATAL;
end;

{ A name that matches nothing has its own exit code: the caller made a typing error, no test is red. }
function NoMatch(const pWhy: string): Integer;
begin
  Say('FATAL: ' + pWhy);
  Result:= DLB_EXIT_NO_MATCH;
end;

procedure UseDevGraphviz;
begin
  if (GetEnvironmentVariable('DRAGLINT_DOT') <> '') or not TDirectory.Exists(DEV_GRAPHVIZ) then Exit;
  var Dots: TArray<string>:= [TPath.Combine(DEV_GRAPHVIZ, 'dot.exe')];
  for var D: string in TDirectory.GetDirectories(DEV_GRAPHVIZ) do Dots:= Dots + [TPath.Combine(D, 'bin\dot.exe')];
  for var D: string in Dots do
    if TFile.Exists(D) then
    begin
      SetEnvironmentVariable('DRAGLINT_DOT', PChar(D));
      Say('NOTE: DRAGLINT_DOT unset -- using the dev Graphviz ' + D);
      Exit;
    end;
end;

{ What an -Include token means: a category as written, in any case, or the categories an area folder declares. }
function ResolveToken(const pToken, pAreasDir: string; const pKnown: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var K: string in pKnown do
    if K = pToken then Exit(TArray<string>.Create(K));
  for var K: string in pKnown do
    if SameText(K, pToken) then Result:= Result + [K];
  if (Length(Result) = 0) and TPath.HasValidFileNameChars(pToken, False) and TDirectory.Exists(TPath.Combine(pAreasDir, pToken)) then
    Result:= TDLBDiscover.Categories(TPath.Combine(pAreasDir, pToken));
end;

function IsGuiUnit(const pFile: string): Boolean;
begin
  Result:= TRegEx.IsMatch(TFile.ReadAllText(pFile), GUI_UNITS);
end;

{ Whether --run names a test in a unit that opens windows. }
function RunNamesGuiUnit(const pRun, pAreasDir: string): Boolean;
begin
  for var F: string in TDirectory.GetFiles(pAreasDir, '*.pas', TSearchOption.soAllDirectories) do
  begin
    var U: string:= TPath.GetFileNameWithoutExtension(F);
    for var Item: string in pRun.Split([',']) do
      if (Item.StartsWith(U + '.', True) or SameText(Item, U) or U.StartsWith(Item + '.', True)) and IsGuiUnit(F) then Exit(True);
  end;
  Result:= False;
end;

{ TDLBTestOptions }

class function TDLBTestOptions.Defaults(const pRepo: string): TDLBTestOptions;
begin
  Result:= Default(TDLBTestOptions);
  Result.Repo:= pRepo;
  Result.Tester:= DLB_DEFAULT_TESTER;
  Result.TimeoutMin:= 60;
  Result.ShardJobs:= 4;
end;

{ TDLBShard }

destructor TDLBShard.Destroy;
begin
  Child.Free;
  inherited;
end;

function TDLBShard.Tests: Integer;
begin
  Result:= Pass + Fail + Skip;
end;

{ TDLBTesterRun }

constructor TDLBTesterRun.Create(const pOpt: TDLBTestOptions);
begin
  inherited Create;
  FOpt:= pOpt;
  FOpt.ShardJobs:= EnsureRange(pOpt.ShardJobs, 1, MAXIMUM_WAIT_OBJECTS);
  FShards:= TObjectList<TDLBShard>.Create(True);
  FSavedEnv:= TDictionary<string, string>.Create;
  FLoad:= TDLBLoad.Create(DLB_LOAD_WINDOW_MS);
  FTesterExe:= TPath.Combine(pOpt.Repo, 'tests\dltester\Win64\Debug\' + pOpt.Tester + '.exe');
end;

destructor TDLBTesterRun.Destroy;
begin
  FShards.Free;
  if Assigned(FSavedEnv) then
    for var E: TPair<string, string> in FSavedEnv do
      SetEnvironmentVariable(PChar(E.Key), if E.Value = '' then nil else PChar(E.Value));
  FSavedEnv.Free;
  FLoad.Free;
  inherited;
end;

procedure TDLBTesterRun.SetEnv(const pName, pValue: string);  // dl:ok method-order@72c2 -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  FSavedEnv.TryAdd(pName, GetEnvironmentVariable(pName));
  SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

function TDLBTesterRun.AreasDir: string;
begin
  Result:= TPath.Combine(FOpt.Repo, 'tests\dltester\areas');
end;

class function TDLBTesterRun.ResolveMode(const pOpt: TDLBTestOptions; const pEnv: string): string;
begin
  if pOpt.EngineMode <> '' then Exit(pOpt.EngineMode.ToLower);
  if pOpt.Exe <> '' then Exit(MODE_EXE);
  if pEnv <> '' then Exit(pEnv);
  var Full: Boolean:= (Length(pOpt.Include) = 0) and (pOpt.Run = '') and (Length(pOpt.Categories) = 0);
  Result:= if Full then MODE_EXE else MODE_INPROC;
end;

class function TDLBTesterRun.WorkersFor(const pOpt: TDLBTestOptions; const pEnv: string; pCores: Integer): Integer;
begin
  if pOpt.Workers > 0 then Exit(pOpt.Workers);
  Result:= StrToIntDef(pEnv, 0);
  if Result > 0 then Exit;
  Result:= if pOpt.ShardJobs <= 1 then WORKERS_BY_HAND else Max(1, pCores div pOpt.ShardJobs);
end;

class function TDLBTesterRun.GuiCategories(const pAreasDir: string): TArray<string>;
begin
  Result:= nil;
  if not TDirectory.Exists(pAreasDir) then Exit;
  for var D: string in TDirectory.GetDirectories(pAreasDir) do
    for var F: string in TDirectory.GetFiles(D, '*.pas') do
      if IsGuiUnit(F) then
      begin
        Result:= Result + TDLBDiscover.Categories(D);
        Break;
      end;
end;

function TDLBTesterRun.AddShard(const pName, pFilter: string; pGui: Boolean; const pCategories: TArray<string>): TDLBShard;  // dl:ok boolean-flag-parameter@2aa3 -- REVIEWED 2026-12-24 PARITY27: a fact of the one caller (interactive shard), not a mode of the code
begin
  var S: TDLBShard:= TDLBShard.Create;
  Result:= S;
  FShards.Add(S);
  S.Parts:= 1;
  S.Expected:= DLB_PLAN_SECONDS;
  S.Name:= pName;
  S.Categories:= pCategories;
  S.Argv:= [pFilter];
  if (pGui or MatchText(pName, FOpt.OwnStation) or MatchText('all', FOpt.OwnStation)) and not MatchText('none', FOpt.OwnStation) then
    S.Argv:= S.Argv + ['--own-station'];
  var CapsFile: string:= TPath.Combine(FOpt.Repo, 'tests\dltester\battery\shard-caps.tsv');
  S.CapMin:= TDLBInputs.ShardCapMin(if TFile.Exists(CapsFile) then TFile.ReadAllText(CapsFile) else '', pName, FOpt.TimeoutMin);
end;

function TDLBTesterRun.ReadPlan: string;
begin
  var F: string:= if FOpt.PlanFile <> '' then FOpt.PlanFile else TPath.Combine(FOpt.Repo, 'tests\dltester\battery\shard-plan.tsv');
  Result:= if TFile.Exists(F) or (FOpt.PlanFile <> '') then TFile.ReadAllText(F) else '';
end;

{ One category: whole, or as many processes as its row in shard-plan.tsv says. The tester deals its tests to the parts itself (DLT.Parts), so a new test
  is in one of them without a word here. Lists are written from one process that names all. }
procedure TDLBTesterRun.AddCategory(const pCategory: string; pGui: Boolean);  // dl:ok boolean-flag-parameter@c90b -- REVIEWED 2026-12-27 TESTS311: a fact of the category (it opens windows), not a mode of the code
begin
  var P: TDLBShardPlan:= TDLBPlan.ForCategory(ReadPlan, pCategory);
  if FOpt.UpdateChecks then P.Parts:= 1;
  for var I: Integer:= 1 to P.Parts do
  begin
    var S: TDLBShard:= AddShard(pCategory, '--include:' + pCategory, pGui, [pCategory]);
    S.Parts:= P.Parts;
    S.Alone:= P.Alone;
    S.Expected:= P.PartSeconds;
    if P.Parts = 1 then Continue;
    S.Name:= Format('%s.%dof%d', [pCategory, I, P.Parts]);
    S.Argv:= S.Argv + [Format('--part:%d/%d%s', [I, P.Parts, if P.ByTest then ':test' else ''])];
  end;
end;

{ Long ones first, those of equal length as they were found (most fixtures first), or the last of them runs alone at the end of the battery; then what must run alone; parity judges all others and is the last. }
procedure TDLBTesterRun.OrderShards;
begin
  var Rank: TFunc<TDLBShard, Integer>:= function(pShard: TDLBShard): Integer
  begin
    Result:= if FP4 and (pShard.Name = PARITY_SHARD) then 2 else if RunsAlone(pShard) then 1 else 0;
  end;
  var Found: TArray<TDLBShard>:= FShards.ToArray;
  FShards.Sort(TComparer<TDLBShard>.Construct(
    function(const A, B: TDLBShard): Integer
    begin
      Result:= CompareValue(Rank(A), Rank(B));
      if Result = 0 then Result:= CompareValue(B.Expected, A.Expected);
      if Result = 0 then Result:= CompareValue(TArray.IndexOf<TDLBShard>(Found, A), TArray.IndexOf<TDLBShard>(Found, B));
    end));
end;

function TDLBTesterRun.PlanSharded: Integer;  // dl:ok separate-query-from-modifier@9e50 -- REVIEWED 2026-12-24 SELFLZ26: a step of the run: it does its work and answers with a count or whether to go on
begin
  var All: TArray<string>:= TDLBDiscover.Categories(AreasDir);
  if Length(All) = 0 then Exit(Fatal('no [Category(''x'')] attribute found under ' + AreasDir));
  for var C: string in FOpt.ExcludeCategories do
    if not MatchText(C, All) then Exit(NoMatch('unknown category in --exclude-categories: ' + C));
  for var C: string in FOpt.Categories do
    if not MatchText(C, All + [DLB_NO_CATEGORY]) then Exit(NoMatch(Format('unknown category: %s (known: %s)', [C, string.Join(', ', All)])));
  var Gui: TArray<string>:= GuiCategories(AreasDir);
  var Full: Boolean:= Length(FOpt.Categories) = 0;
  FP4:= Full and (FMode = MODE_EXE);
  var Wanted: TArray<string>:= if Full then All else FOpt.Categories;
  for var C: string in Wanted do
    if SameText(C, DLB_NO_CATEGORY) then AddShard(DLB_NO_CATEGORY, '--exclude:' + string.Join(',', All), False, [DLB_NO_CATEGORY])
    else if not MatchText(C, FOpt.ExcludeCategories) and (C <> TIMING_SHARD) and not (FP4 and (C = PARITY_SHARD)) then AddCategory(C, MatchText(C, Gui));
  if Full then AddShard(DLB_NO_CATEGORY, '--exclude:' + string.Join(',', All), False, [DLB_NO_CATEGORY]);
  if MatchText(TIMING_SHARD, Wanted) and not MatchText(TIMING_SHARD, FOpt.ExcludeCategories) then AddCategory(TIMING_SHARD, MatchText(TIMING_SHARD, Gui));
  { P4 judges what every other shard wrote, so it is the last one }
  if FP4 and MatchText(PARITY_SHARD, All) and not MatchText(PARITY_SHARD, FOpt.ExcludeCategories) then
    AddShard(PARITY_SHARD, '--include:' + PARITY_SHARD, False, [PARITY_SHARD]);
  if not FOpt.UpdateChecks then OrderShards;
  for var C: string in FOpt.ExcludeCategories do Say(Format('NOT RUN category=%s (--exclude-categories)', [C]));
  Result:= GO_ON;
end;

function TDLBTesterRun.PlanNarrowed: Integer;
begin
  Result:= GO_ON;
  var Cats: TArray<string>:= nil;
  var Unknown: TArray<string>:= nil;
  if Length(FOpt.Include) > 0 then
  begin
    var Known: TArray<string>:= TDLBDiscover.Categories(AreasDir);
    for var T: string in FOpt.Include do
    begin
      var Hit: TArray<string>:= ResolveToken(T, AreasDir, Known);
      if Length(Hit) = 0 then Unknown:= Unknown + [T];
      for var H: string in Hit do
        if not MatchStr(H, Cats) then Cats:= Cats + [H];
    end;
    if Length(Unknown) > 0 then
      Exit(NoMatch(Format('--include selects no test: ''%s'' is neither a DUnitX [Category] nor an area folder under %s (known categories: %s)',
        [string.Join(', ', Unknown), AreasDir, string.Join(', ', Known)])));
    if string.Join(',', Cats) <> string.Join(',', FOpt.Include) then
      Say(Format('NOTE: --include ''%s'' resolved to categories: %s', [string.Join(',', FOpt.Include), string.Join(',', Cats)]));
  end;
  var Gui: Boolean:= False;
  var GuiCats: TArray<string>:= GuiCategories(AreasDir);
  for var C: string in Cats do Gui:= Gui or MatchText(C, GuiCats);
  if FOpt.Run <> '' then Gui:= Gui or RunNamesGuiUnit(FOpt.Run, AreasDir);
  if Length(Cats) = 0 then
  begin
    AddShard(FOpt.Run, '--run:' + FOpt.Run, Gui, nil);
    Exit;
  end;
  AddShard(string.Join(',', Cats), '--include:' + string.Join(',', Cats), Gui, if FOpt.Run = '' then Cats else nil);
  if FOpt.Run <> '' then FShards[0].Argv:= FShards[0].Argv + ['--run:' + FOpt.Run];
end;

function TDLBTesterRun.MakePlan: Integer;  // dl:ok separate-query-from-modifier@6311 -- REVIEWED 2026-12-24 SELFLZ26: a step of the run: it does its work and answers with a count or whether to go on
begin
  FMode:= ResolveMode(FOpt, GetEnvironmentVariable('DLTESTER_ENGINE_MODE'));
  if FOpt.UpdateChecks and ((Length(FOpt.Include) > 0) or (FOpt.Run <> '')) then
    Exit(Fatal('--update-checks writes one list per category: use --categories, not --include or --run'));
  if (Length(FOpt.Categories) + Length(FOpt.ExcludeCategories) > 0) and ((Length(FOpt.Include) > 0) or (FOpt.Run <> '')) then
    Exit(Fatal('--categories and --exclude-categories choose shards; with --include or --run they do nothing: use one or the other'));
  if (FMode = MODE_INPROC) and (FOpt.Exe <> '') then
    Say('NOTE: --engine-mode inproc: --exe is not the engine of TDLEngine.Run, only of the process-route tests');
  SetEnv('DLTESTER_ENGINE_MODE', FMode);
  var Workers: string:= WorkersFor(FOpt, GetEnvironmentVariable(WORKERS_ENV), CPUCount).ToString;
  SetEnv(WORKERS_ENV, Workers);
  if GetEnvironmentVariable(LINT_JOBS_ENV) = '' then SetEnv(LINT_JOBS_ENV, Workers); // the scan processes of one lint-all, 8 without it
  FSharded:= (Length(FOpt.Include) = 0) and (FOpt.Run = '');
  Result:= if FSharded then PlanSharded else PlanNarrowed;
end;

function TDLBTesterRun.PrepareEngine: Integer;
begin
  Result:= GO_ON;
  if FOpt.Exe = '' then FOpt.Exe:= GetEnvironmentVariable('DLTESTER_ENGINE_EXE');
  if FOpt.Exe = '' then
  begin
    FOpt.Exe:= TDLPaths.DefaultEngine(FOpt.Repo);
    if FOpt.Exe = '' then
      Exit(Fatal(Format('no engine under %s (neither src\cli\Win64\Debug nor third_party\dll-win64 holds drag-lint.exe, as in a lane worktree): ' +
        'pass --exe <drag-lint.exe> or set DLTESTER_ENGINE_EXE', [FOpt.Repo])));
    Say('NOTE: --exe omitted: using this worktree''s engine ' + FOpt.Exe);
  end;
  { the engine the caller asked for must exist: the tree's own build must not stand in for it }
  if not TFile.Exists(FOpt.Exe) then Exit(Fatal('engine not found: ' + FOpt.Exe));
  FOpt.Exe:= TPath.GetFullPath(FOpt.Exe);
  var Rules: string:= TPath.Combine(ExtractFileDir(FOpt.Exe), 'rules');
  if not TDirectory.Exists(Rules) then
    Exit(Fatal(Format('no rules folder beside the engine: %s (engine %s): copy rules\ there', [Rules, FOpt.Exe])));
  { a released engine, read only, for the twins that compare with one from before 1.63 }
  if GetEnvironmentVariable('DRAGLINT_OLD_EXE') <> '' then Exit;
  var Missing: string:= TDLPaths.FrozenEngineMissing;
  if Missing <> '' then
  begin
    Say('NOTE: ' + Missing);
    Exit;
  end;
  SetEnv('DRAGLINT_OLD_EXE', TDLPaths.FrozenEngine);
  Say('NOTE: DRAGLINT_OLD_EXE unset: using ' + TDLPaths.FrozenEngine);
end;

{ Only some areas: what the whole battery prepares or judges is not there. }
function TDLBTesterRun.Partial: Boolean;
begin
  Result:= not FSharded or (Length(FOpt.Categories) > 0);
end;

{ What the chosen areas start; nothing in a whole run, in which the battery has prepared everything. }
function TDLBTesterRun.Helpers: TArray<string>;
begin
  Result:= nil;
  if not Partial or FOpt.SkipPrepare or (GetEnvironmentVariable(PREPARED_ENV) <> '') then Exit;
  var Cats: TArray<string>:= FOpt.Categories;
  for var S: TDLBShard in FShards do
    if FOpt.Run = '' then Cats:= Cats + S.Categories;
  Result:= TDLBPrepare.NeededBy(AreasDir, Cats, FOpt.Run);
end;

{ One run at a time builds in a checkout. A program that does not build is named; the tests that need it then say so themselves. }
procedure TDLBTesterRun.PrepareHelpers;
const
  LIMIT_MS = 30 * MS_PER_MIN;
begin
  var Only: TArray<string>:= Helpers;
  if Length(Only) = 0 then Exit;
  Say('NOTE: a run of some areas: their helper programs are built when they are missing: ' + string.Join(', ', Only));
  var O: TDLBPrepareOptions:= Default(TDLBPrepareOptions);
  O.Repo:= FOpt.Repo;
  O.Exe:= FOpt.Exe;
  O.Only:= Only;
  var Turn: TMutex:= TMutex.Create(nil, False, 'Global\DLBattery.prepare.' + THashSHA2.GetHashString(FOpt.Repo.ToLower));
  try
    var Mine: Boolean:= Turn.WaitFor(LIMIT_MS) in [wrSignaled, wrAbandoned];
    var P: TDLBPrepare:= TDLBPrepare.Create(O);
    try
      if P.Run <> EXIT_GREEN then Say('NOTE: a helper program is missing; the tests that need it are red');
    finally
      P.Free;
      if Mine then Turn.Release;
    end;
  finally
    Turn.Free;
  end;
end;

{ For a folder that no other run, also no dead one with this process id, can have. }
function UniqueTag: string;
const
  TAG_LENGTH = 8;
begin
  Result:= TGUID.NewGuid.ToString.Substring(1, TAG_LENGTH);
end;

procedure TDLBTesterRun.PrepareEvidence;
begin
  if not FP4 then Exit;
  FP4File:= GetEnvironmentVariable('DLTESTER_P4_RESULTS');
  { a file that is there is evidence the caller gives: it is read, never written or deleted }
  if TFile.Exists(FP4File) then FP4Given:= FP4File;
  if (FP4File = '') or (FP4Given <> '') then
  begin
    FP4Dir:= TPath.Combine(TPath.GetTempPath, Format('dltester-exe-%d-%s', [GetCurrentProcessId, UniqueTag]));
    TDirectory.CreateDirectory(FP4Dir);
    FP4File:= TPath.Combine(FP4Dir, 'results.tsv');
  end;
  SetEnv('DLTESTER_P4_RESULTS', FP4File);
  SetEnv('DLTESTER_RESULTS', FP4File);
  if FP4Given <> '' then Say(Format('NOTE: DLTESTER_P4_RESULTS names a file that exists: %s is read as evidence and stays as it is', [FP4Given]));
  Say(Format('DLTESTER %s mode=exe P4 evidence: %s (shard %s runs last)', [FOpt.Tester, FP4File, PARITY_SHARD]));
end;

function TDLBTesterRun.ChecksDir: string;
begin
  Result:= if FOpt.ChecksDir <> '' then FOpt.ChecksDir else TDLBChecks.Dir(FOpt.Repo);
end;

{ P4 takes one file, and of two lines for a test the later one: first what the caller gave, then this run. The file of this run stays pure, the area
  check counts what is in it. }
procedure TDLBTesterRun.JoinEvidence;
begin
  if FP4Given = '' then Exit;
  var Joined: string:= TPath.Combine(FP4Dir, 'evidence.tsv');
  var Bytes: TBytes:= TFile.ReadAllBytes(FP4Given); { not TFile.Copy: a read-only file would stay read-only }
  if TFile.Exists(FP4File) then Bytes:= Bytes + TEncoding.ASCII.GetBytes(sLineBreak) + TFile.ReadAllBytes(FP4File);
  TFile.WriteAllBytes(Joined, Bytes);
  SetEnv('DLTESTER_P4_RESULTS', Joined);
end;

{ What the category answered, from all its processes. False: one of them still runs, or died, and then what is missing is not known. }
function TDLBTesterRun.CasesOfCategory(const pShard: TDLBShard; out pCases: TArray<TDLBTestCase>): Boolean;
begin
  pCases:= pShard.Cases;
  if pShard.Parts = 1 then Exit(True);
  for var S: TDLBShard in FShards do
  begin
    if (S = pShard) or (string.Join(',', S.Categories) <> string.Join(',', pShard.Categories)) then Continue;
    if Length(S.Cases) = 0 then Exit(False);
    pCases:= pCases + S.Cases;
  end;
  Result:= True;
end;

{ A listed check without a result becomes a failed case of the shard; a check that is in no list is only named. A category in parts is judged when its
  last part ends. }
procedure TDLBTesterRun.CompareChecks(pShard: TDLBShard);
begin
  var Cases: TArray<TDLBTestCase>;
  if (Length(pShard.Categories) = 0) or not TDirectory.Exists(ChecksDir) or not CasesOfCategory(pShard, Cases) then Exit;
  var Lists: TArray<TArray<string>>:= nil;
  for var C: string in pShard.Categories do
  begin
    var F: string:= TDLBChecks.FileOf(ChecksDir, C);
    if TFile.Exists(F) then Lists:= Lists + [TDLBChecks.Parse(TFile.ReadAllText(F, TEncoding.UTF8))];
  end;
  var Ran: TArray<string>:= nil;
  for var C: TDLBTestCase in Cases do Ran:= Ran + [C.Name];
  var D: TDLBCheckDiff:= TDLBChecks.Compare(TDLBChecks.Union(Lists), TDLBChecks.Keys(Ran));
  for var N: string in D.Lost do
  begin
    var Gone: TDLBTestCase:= Default(TDLBTestCase);
    Gone.Name:= N;
    Gone.Verdict:= tvFail;
    Gone.Outcome:= 'Lost';
    Gone.Text:= 'this check is in the list of its category (tests\dltester\checks) and has no result: lost, renamed, or the tester is stale';
    pShard.Cases:= pShard.Cases + [Gone];
  end;
  if Length(D.Unlisted) > 0 then
    Say(Format('NOTE: %d check(s) of %s are in no list, so their loss would not be seen (first: %s); add them: DLBattery.exe run --update-checks --categories %s',
      [Length(D.Unlisted), string.Join(',', pShard.Categories), D.Unlisted[0], string.Join(',', pShard.Categories)]));
end;

{ Writes the list of a category; says what it adds and removes when there was one. }
procedure TDLBTesterRun.WriteList(const pCategory: string; const pNames: TArray<string>);
begin
  var F: string:= TDLBChecks.FileOf(ChecksDir, pCategory);
  var Old: string:= if TFile.Exists(F) then TFile.ReadAllText(F, TEncoding.UTF8) else '';
  var Text: string:= TDLBChecks.Format(pNames);
  if SameStr(Old, Text) then Exit;
  var D: TDLBCheckDiff:= TDLBChecks.Compare(TDLBChecks.Parse(Old), TDLBChecks.Keys(pNames));
  for var N: string in D.Lost do Say('CHECK REMOVED ' + N);
  if Old <> '' then
    for var N: string in D.Unlisted do Say('CHECK ADDED   ' + N);
  TFile.WriteAllBytes(F, TEncoding.UTF8.GetBytes(Text));
  Say(Format('CHECKS %s: %d listed, %d added, %d removed', [F, Length(pNames), Length(D.Unlisted), Length(D.Lost)]));
end;

{ The tester names its checks and runs none, so this needs no engine and no input. }
function TDLBTesterRun.UpdateLists: Integer;
begin
  var Listing: string:= TPath.GetTempFileName;
  var Names: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  try
    var Child: TDLBChild:= TDLBChild.Create;
    try
      Child.Start(FTesterExe, ['--list-checks', Listing], FOpt.Repo, '', '');
      if not Child.Wait(LISTING_LIMIT_MS) then Exit(Fatal(FTesterExe + ' --list-checks did not end'));
      if Child.ExitCode <> EXIT_GREEN then Exit(Fatal(Format('%s --list-checks: exit %d', [FTesterExe, Child.ExitCode])));
    finally
      Child.Free;
    end;
    for var Row: string in TFile.ReadAllLines(Listing, TEncoding.UTF8) do
    begin
      var Cut: Integer:= Row.IndexOf(#9);
      if Cut < 0 then Continue;
      var C: string:= Row.Substring(0, Cut).ToLower;
      var Known: TArray<string>:= nil;
      Names.TryGetValue(C, Known);
      Names.AddOrSetValue(C, Known + [Row.Substring(Cut + 1)]);
    end;
    if Names.Count = 0 then Exit(Fatal(FTesterExe + ' --list-checks named no check'));
    TDirectory.CreateDirectory(ChecksDir);
    for var S: TDLBShard in FShards do
    begin
      var Mine: TArray<string>:= nil;
      if Names.TryGetValue(S.Name.ToLower, Mine) then WriteList(S.Name, Mine);
    end;
    if Length(FOpt.Categories) = 0 then
      for var F: string in TDirectory.GetFiles(ChecksDir, '*.txt') do
        if not Names.ContainsKey(TPath.GetFileNameWithoutExtension(F).ToLower) then
        begin
          TFile.Delete(F);
          Say('CHECKS REMOVED ' + F + ': no test has this category');
        end;
    Result:= EXIT_GREEN;
  finally
    Names.Free;
    TFile.Delete(Listing);
  end;
end;
{ A whole category that is gone has no shard which could miss its checks. }
procedure TDLBTesterRun.CheckGoneCategories(const pAll: TArray<string>);
begin
  if not TDirectory.Exists(ChecksDir) then Exit;
  var S: TDLBShard:= TDLBShard.Create;
  try
    S.Name:= GONE_SHARD;
    S.State:= STATE_FAIL;
    for var F: string in TDirectory.GetFiles(ChecksDir, '*.txt') do
    begin
      var C: string:= TPath.GetFileNameWithoutExtension(F);
      if MatchText(C, pAll) or SameText(C, DLB_NO_CATEGORY) then Continue;
      var Gone: TDLBTestCase:= Default(TDLBTestCase);
      Gone.Name:= C;
      Gone.Verdict:= tvFail;
      Gone.Outcome:= 'Lost';
      Gone.Text:= Format('%d listed check(s), but no unit declares this category: %s', [Length(TDLBChecks.Parse(TFile.ReadAllText(F, TEncoding.UTF8))), F]);
      S.Cases:= S.Cases + [Gone];
      Inc(S.Fail);
      Say(Format('[FAIL] %s  %s: %s', [Gone.Name, Gone.Outcome, Gone.Text]));
    end;
    if S.Fail = 0 then Exit;
    FShards.Add(S);
    S:= nil;
  finally
    S.Free;
  end;
end;

procedure TDLBTesterRun.Dead(pShard: TDLBShard; const pState, pWhy: string);
begin
  pShard.State:= pState;
  pShard.Why:= pWhy;
  pShard.Pass:= 0;
  pShard.Skip:= 0;
  pShard.Fail:= 1;
  Say(Format('FATAL: %s shard=%s %s', [FOpt.Tester, pShard.Name, pWhy]));
  var Lines: TArray<string>:= nil;
  for var F: string in [pShard.Log, pShard.Log + '.err'] do
    Lines:= Lines + TDLBChild.ReadLog(F).Replace(#13, '').TrimRight([#10]).Split([#10], TStringSplitOptions.ExcludeEmpty);
  for var I: Integer:= Max(0, Length(Lines) - TAIL_LINES) to High(Lines) do Say('  ' + Lines[I]);
  Say(Format('[FAIL] %s shard=%s  %s: its tests did not run (counted as 1 failed test)', [FOpt.Tester, pShard.Name, pWhy]));
end;

procedure TDLBTesterRun.Start(pShard: TDLBShard);
begin
  pShard.Child:= TDLBChild.Create;
  try
    var Args: TArray<string>:= ['--exitbehavior:Continue', '--xml:' + pShard.Xml];
    pShard.Child.OwnAtoms:= MatchText('--own-station', pShard.Argv); { it only starts the working tester; one that works finds no forms with a table of its own }
  pShard.Child.Start(FTesterExe, Args + pShard.Argv, pShard.Dir, pShard.Log, pShard.Log + '.err');
  except
    on E: EOSError do
    begin
      FreeAndNil(pShard.Child);
      Dead(pShard, STATE_FAIL, 'could not start: ' + E.Message);
    end;
  end;
end;

procedure TDLBTesterRun.Reap(pShard: TDLBShard; pKilled: Boolean);  // dl:ok boolean-flag-parameter@0dec -- REVIEWED 2026-12-24 SELFLZ26: a fact of the one caller (interactive shard, killed shard, EurekaLog, keep the exe, strict), not a mode of the code
begin
  pShard.Seconds:= pShard.Child.ElapsedMs / MS_PER_SEC;
  if not pKilled then pShard.ExitCode:= pShard.Child.ExitCode.ToString;
  FreeAndNil(pShard.Child); { the job closes: what the shard left running ends here }
  if pKilled then
  begin
    Dead(pShard, STATE_TIMEOUT, Format('killed at the %d min cap (with its tree)', [pShard.CapMin]));
    Exit;
  end;
  var Xml: string:= TDLBChild.ReadLog(pShard.Xml).TrimLeft([#$FEFF]);
  if not TDLBTestXml.Complete(Xml) then
  begin
    Dead(pShard, STATE_FAIL, Format('exit=%s, wrote no %sXML', [pShard.ExitCode, if Xml = '' then '' else 'complete ']));
    Exit;
  end;
  var Err: string:= TDLBChild.ReadLog(pShard.Log + '.err');
  pShard.Cases:= TDLBTestXml.Cases(Xml, Err);
  CompareChecks(pShard);
  for var C: TDLBTestCase in pShard.Cases do
    case C.Verdict of
      tvPass:
        begin
          Inc(pShard.Pass);
          if not FOpt.Quiet then Say('[PASS] ' + C.Name);
        end;
      tvSkip:
        begin
          Inc(pShard.Skip);
          Say(Format('[SKIP] %s  %s', [C.Name, C.Text]));
        end;
    else
      Inc(pShard.Fail);
      Say('[FAIL] ' + TDLBReds.Line(C, FOpt.Repo));
      Say(TDLBReds.Detail(C));
    end;
  { a passing test can have a line for the reader, e.g. the version guard's re-pin line }
  if not FSharded then
    for var L: string in Err.Replace(#13, '').Split([#10]) do
      if L.StartsWith(NOTE_PREFIX) and not L.StartsWith(REPEAT_PREFIX) then Say(L);
  { a time limit that was missed on a full machine and measured again: always shown, so a green run does not hide it }
  for var L: string in Err.Replace(#13, '').Split([#10]) do
    if L.StartsWith(REPEAT_PREFIX) then Say(Format('%s  (shard %s)', [L, pShard.Name]));
  Say(Format('DLTESTER %s shard=%s tests=%d pass=%d fail=%d seconds=%s skip=%d', [FOpt.Tester, pShard.Name, pShard.Tests, pShard.Pass, pShard.Fail,
    TDLBReport.N1(pShard.Seconds), pShard.Skip]));
  for var L: string in Err.Replace(#13, '').Split([#10]) do
    if L.StartsWith(FOpt.Tester + ERROR_MARK) then Say('[FAIL] ' + L)
    else if L.StartsWith(DLT_HELD_NOTE) then
    begin
      if not TDLTemp.DeleteLeftRoot(L.Substring(Length(DLT_HELD_NOTE))) then Say('  (left behind: ' + L.Substring(Length(DLT_HELD_NOTE)) + ')');
    end
    else if (pShard.Fail > 0) and L.StartsWith(DLT_KEPT_NOTE) then Say('  ' + L); { a green area tests this with runs of its own }
  if (pShard.Fail > 0) or (pShard.ExitCode <> '0') then
  begin
    pShard.State:= STATE_FAIL;
    Say(Format('FAIL: shard ''%s'' (exit=%s fail=%d)', [pShard.Name, pShard.ExitCode, pShard.Fail]));
  end
  else
  begin
    pShard.State:= if pShard.Pass > 0 then STATE_PASS else STATE_SKIP;
    if OwnWork then DeleteWork(pShard.Dir, GREEN_DELETE_TRIES); { not at the end of the run: hours later }
  end;
end;

{ The work folder is ours to delete: nobody named it and nobody asked to keep it. }
function TDLBTesterRun.OwnWork: Boolean;
begin
  Result:= (FOpt.WorkDir = '') and (GetEnvironmentVariable('DL_KEEP_WORKDIR') <> '1');
end;

{ The folders of red runs that ended two days ago, of the testers and of this program. }
class procedure TDLBTesterRun.SweepOldReds;
var
  Left: TArray<string>;
begin
  var Gone: Integer:= 0;
  for var Base: string in [ExcludeTrailingPathDelimiter(TPath.GetTempPath), TDLTemp.DefaultBase] do
  begin
    Inc(Gone, TDLTemp.SweepKept(Base, DLT_KEPT_HOURS, Left));
    for var L: string in Left do Say('  (folder of an old red run not deleted: ' + L + ')');
  end;
  if Gone > 0 then Say(Format('NOTE: deleted %d folder(s) of red runs that ended more than %d hours ago', [Gone, DLT_KEPT_HOURS]));
end;

{ A folder that cannot be deleted is named; it changes no result. }
class procedure TDLBTesterRun.DeleteWork(const pDir: string; pTries: Integer);
begin
  if not TDLTemp.DeleteTree(pDir, pTries) then Say(Format('  (left behind: %s -- %s)', [pDir, TDLTemp.Remnant(pDir)]));
end;

{ The timing tests measure seconds, and so does what the plan calls alone; parity judges what every other shard wrote. }
function TDLBTesterRun.RunsAlone(const pShard: TDLBShard): Boolean;
begin
  Result:= pShard.Alone or (pShard.Name = TIMING_SHARD) or FP4 and (pShard.Name = PARITY_SHARD);
end;

{ True = the shard was silent for too long after its start. It is ended; the first time it starts once more, the second time it has failed. }
function TDLBTesterRun.EndedSilent(pShard: TDLBShard): Boolean;
begin
  var Limit: Integer:= StrToIntDef(GetEnvironmentVariable(SILENT_START_ENV), SILENT_START_S);
  if pShard.Spoke or (pShard.Child.ElapsedMs < Int64(Limit) * MS_PER_SEC) then Exit(False);
  pShard.Spoke:= (TDLBChild.ReadLog(pShard.Log) <> '') or (TDLBChild.ReadLog(pShard.Log + '.err') <> '');
  if pShard.Spoke then Exit(False);
  Result:= True;
  pShard.Child.KillTree;
  pShard.Seconds:= pShard.Child.ElapsedMs / MS_PER_SEC;
  FreeAndNil(pShard.Child);
  if pShard.Restarted then
  begin
    Dead(pShard, STATE_TIMEOUT, Format('wrote nothing for %d s after its start, twice: it hangs before its first line', [Limit]));
    Exit;
  end;
  pShard.Restarted:= True;
  Say(Format('RESTARTED %s shard=%s: it wrote nothing for %d s after its start, so it was ended and started once more', [FOpt.Tester, pShard.Name, Limit]));
  Start(pShard);
end;

{ The run was stopped: DLB.Stop has asked the testers and ends them after the grace time. Each job closes here, before the folders are deleted. }
procedure TDLBTesterRun.StopHere(pRunning: TList<TDLBShard>);
begin
  for var S: TDLBShard in pRunning do
  begin
    S.Child.Wait(INFINITE);
    FreeAndNil(S.Child);
    Say(Format('STOPPED %s shard=%s', [FOpt.Tester, S.Name]));
  end;
  raise EDLBStopped.Create('stopped');
end;

procedure TDLBTesterRun.RunShards;
var
  Handles: TArray<THandle>;
begin
  var Queue: TQueue<TDLBShard>:= TQueue<TDLBShard>.Create;
  var Running: TList<TDLBShard>:= TList<TDLBShard>.Create;
  try
    for var I: Integer:= 0 to FShards.Count - 1 do
    begin
      var S: TDLBShard:= FShards[I];
      S.Dir:= TPath.Combine(FWork, Format('s%.2d', [I + 1]));
      TDirectory.CreateDirectory(S.Dir); { an empty folder: no drag-lint.json above it }
      S.Xml:= TPath.Combine(S.Dir, 'results.xml');
      S.Log:= TPath.Combine(S.Dir, 'console.log');
      Queue.Enqueue(S);
    end;
    while (Queue.Count > 0) or (Running.Count > 0) do
    begin
      while (Queue.Count > 0) and (Running.Count < FOpt.ShardJobs) do
      begin
        if (Running.Count > 0) and (RunsAlone(Queue.Peek) or RunsAlone(Running[0])) then Break;
        var S: TDLBShard:= Queue.Dequeue;
        if FP4 and (S.Name = PARITY_SHARD) then JoinEvidence;
        Start(S);
        if Assigned(S.Child) then Running.Add(S);
      end;
      if TDLBChild.Closed then StopHere(Running);
      if Running.Count = 0 then Continue;
      Handles:= nil;
      for var S: TDLBShard in Running do Handles:= Handles + [S.Child.ProcessHandle];
      WaitForMultipleObjects(Length(Handles), @Handles[0], False, SLICE_MS);
      FLoad.Sample;
      if TDLBChild.Closed then Continue; { StopHere: what ended now was ended by the stop }
      for var S: TDLBShard in Running.ToArray do
      begin
        var Ended: Boolean:= S.Child.Wait(0);
        if not Ended and EndedSilent(S) then
        begin
          if not Assigned(S.Child) then Running.Remove(S);
          Continue;
        end;
        var Late: Boolean:= not Ended and (S.Child.ElapsedMs >= Int64(S.CapMin) * MS_PER_MIN);
        if Late then S.Child.KillTree;
        if not (Ended or Late) then Continue;
        Running.Remove(S);
        Reap(S, Late);
      end;
      if Assigned(FOnTick) and (Running.Count > 0) then
        FOnTick(Format('%d shard(s), %d waiting, longest: %s (%d s so far)', [Running.Count, Queue.Count, Running[0].Name, Running[0].Child.ElapsedMs div MS_PER_SEC]));
    end;
  finally
    Running.Free;
    Queue.Free;
  end;
end;

{ Only a full run has a complete report, so only there an area that ran no test can be named. }
procedure TDLBTesterRun.CheckAreas;
begin
  if not FP4 or not TFile.Exists(FP4File) then Exit;
  SetEnv('DLTESTER_AREAREG_REPORT', FP4File);
  var S: TDLBShard:= TDLBShard.Create;
  try
    S.Name:= 'areareg';
    S.Log:= TPath.Combine(FWork, 'areareg.log');
    S.Child:= TDLBChild.Create;
    S.Child.Start(FTesterExe, ['--exitbehavior:Continue', '--run:' + AREAREG_TEST], FWork, S.Log, S.Log + '.err');
    S.Child.Wait(INFINITE);
    S.Seconds:= S.Child.ElapsedMs / MS_PER_SEC;
    S.ExitCode:= S.Child.ExitCode.ToString;
    if S.Child.ExitCode = 0 then Exit;
    S.State:= STATE_FAIL;
    S.Fail:= 1;
    Say(Format('[FAIL] %s areareg: an area ran 0 tests in this run (see AREAREG-ALLOW.tsv)', [FOpt.Tester]));
    for var L: string in TDLBChild.ReadLog(S.Log).Replace(#13, '').Split([#10]) do
      if L.Contains('Message:') then Say('  ' + L.Trim);
    FShards.Add(S);
    S:= nil;
  finally
    S.Free;
  end;
end;

function TDLBTesterRun.RedsPath: string;
begin
  if FOpt.RedsFile <> '' then Exit(FOpt.RedsFile);
  Result:= TPath.Combine(TDLTemp.DefaultBase, Format('reds-%s-%d.txt', [FormatDateTime('yyyymmdd-hhnnss', Now), GetCurrentProcessId]));
end;

{ All failed tests once more, together, and in a file of their own. }
procedure TDLBTesterRun.ListReds;
begin
  FReds:= nil;
  var Full: TArray<string>:= nil;
  for var S: TDLBShard in FShards do
  begin
    if S.Why <> '' then
    begin
      FReds:= FReds + [Format('%s shard=%s  %s', [FOpt.Tester, S.Name, S.Why])];
      Full:= Full + [FReds[High(FReds)], '       log: ' + S.Log];
    end;
    for var C: TDLBTestCase in S.Cases do
      if C.Verdict = tvFail then
      begin
        FReds:= FReds + [TDLBReds.Line(C, FOpt.Repo)];
        Full:= Full + [FReds[High(FReds)], TDLBReds.Detail(C)];
      end;
  end;
  if (FReds = nil) and (FOpt.RedsFile = '') then Exit;
  var F: string:= RedsPath;
  TDLTemp.EnsureDir(ExtractFileDir(F));
  TFile.WriteAllBytes(F, TEncoding.UTF8.GetBytes(string.Join(sLineBreak, Full + ['']))); { a named file is written even when it is empty: an old one would lie }
  if FReds = nil then Exit;
  Say(Format('=== RED: %d ===', [Length(FReds)]));
  for var L: string in FReds do Say('RED ' + L);
  Say('reds only: ' + F);
end;

function TDLBTesterRun.Verdict: Integer;
begin
  Result:= EXIT_GREEN;
  var Tests, Pass, Skip: Integer;
  Tests:= 0;
  Pass:= 0;
  Skip:= 0;
  var All: TArray<TDLBTestCase>:= nil;
  for var S: TDLBShard in FShards do
  begin
    Inc(Tests, S.Tests);
    Inc(Pass, S.Pass);
    Inc(Skip, S.Skip);
    All:= All + S.Cases;
    var NoTest: Boolean:= S.ExitCode = DLB_EXIT_NO_MATCH.ToString;
    var Died: Boolean:= (S.State = STATE_TIMEOUT) or ((S.State = STATE_FAIL) and (Length(S.Cases) = 0) and (S.Fail > 0) and (S.Name <> 'areareg'));
    Result:= Max(Result, if NoTest then DLB_EXIT_NO_MATCH else if Died then EXIT_FATAL else if S.State = STATE_FAIL then EXIT_RED else EXIT_GREEN);
  end;
  if FSharded then
    Say(Format('DLTESTER %s shard=all tests=%d pass=%d fail=%d seconds=%s skip=%d', [FOpt.Tester, Tests, Pass, Tests - Pass - Skip,
      TDLBReport.N1(FLoad.RunSeconds), Skip]));
  for var S: TDLBShard in FShards do
    if S.Restarted then Say(Format('NOTE: shard %s was started twice: the first tester hung before its first line', [S.Name]));
  Say(Format('load: cpu %.0f %% (average of the whole run)', [Max(0.0, FLoad.RunPercent)]));
  if not FOpt.Quiet then
  begin
    var Why: TArray<string>:= TDLBTestXml.SkipReasons(All);
    if Length(Why) > 0 then Say('skipped, by reason (not a pass):');
    for var L: string in Why do Say(L);
  end;
  { a run that executed nothing is a broken filter, not a pass }
  if (Tests = 0) and FSharded then Say('FAIL: shard ''all'' selected no test')
  else if Tests = 0 then
    Say(Format('FAIL: shard ''%s'' selected no test: the category is declared under areas\ but %s.exe holds no test of it -- the exe is stale or ' +
      'the area manifest is not linked in %s.dpr (rebuild without --no-build; an unregistered area runs 0 tests)', [FShards[0].Name, FOpt.Tester, FOpt.Tester]));
  if Tests = 0 then Result:= Max(Result, EXIT_RED);
  if (Result = EXIT_GREEN) and (Pass = 0) then Result:= DLB_EXIT_SKIP;
  ListReds;
  Say(if Result = EXIT_GREEN then STATE_PASS else if Result = DLB_EXIT_SKIP then 'SKIP: every test was skipped, nothing was checked' else STATE_FAIL);
end;

function TDLBTesterRun.CleanUp(pExit: Integer): Integer;
begin
  Result:= pExit;
  var Green: Boolean:= (pExit = EXIT_GREEN) or (pExit = DLB_EXIT_SKIP) or TDLBChild.Closed;
  { of a red run the folders of its red areas stay, without what can be made again }
  var Gone: TArray<string>:= [TPath.Combine(FWork, 'hermetic-engine'), TPath.Combine(FWork, SHARED_FOLDER), TPath.Combine(FWork, 'rule-cache')];
  if OwnWork and Green then Gone:= [FWork];
  if OwnWork and not Green then
  begin
    TDLTemp.MarkKept(FWork, 'red areas'); { SweepKept goes by it }
    Say(Format('  work folders of the red areas: %s (a run that starts %d hours from now deletes them)', [FWork, DLT_KEPT_HOURS]));
  end;
  if FP4Dir <> '' then
    if (pExit = EXIT_GREEN) or TDLBChild.Closed then Gone:= Gone + [FP4Dir]
    else
    begin
      if OwnWork then TDLTemp.MarkKept(FP4Dir, 'results of a red run');
      Say('  results and failures.log of this run: ' + FP4Dir);
    end;
  for var D: string in Gone do DeleteWork(D, DLT_DELETE_TRIES);
end;

function TDLBTesterRun.Execute: Integer;
begin
  if not FOpt.NoBuild then
  begin
    var B: TDLBBuildOptions:= TDLBBuildOptions.Defaults(FOpt.Repo);
    B.Tester:= FOpt.Tester;
    if TDLBBuild.Build(B) <> EXIT_GREEN then Exit(Fatal(FOpt.Tester + ' did not build'));
  end;
  if not TFile.Exists(FTesterExe) then Exit(Fatal(FTesterExe + ' not found (run DLBattery.exe build)'));
  if FOpt.UpdateChecks then Exit(UpdateLists);
  Result:= PrepareEngine;
  if Result <> GO_ON then Exit;
  SetEnv(DLT_PARTIAL_ENV, if Partial then '1' else '0');
  PrepareHelpers;
  UseDevGraphviz;
  SweepOldReds;
  { every child runs the flat v1 layout unless the caller chose one, so a test engine never touches the real %APPDATA%\drag-lint }
  if GetEnvironmentVariable('DRAGLINT_LAYOUT') = '' then SetEnv('DRAGLINT_LAYOUT', 'v1');
  FWork:= FOpt.WorkDir;
  if FWork = '' then
    FWork:= TPath.Combine(TPath.GetTempPath, Format('dltester-run-%d-%s', [GetCurrentProcessId, UniqueTag]));
  TDirectory.CreateDirectory(FWork);
  Result:= EXIT_FATAL;
  var ELog: TDLBELog:= TDLBELog.Create(TDLBELog.DefaultRoot);
  try
    { every index a test builds leaves one entry in the rule cache: not in the user's own folder (2.8) }
    if GetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR') = '' then SetEnv('DRAGLINT_RULE_CACHE_DIR', TPath.Combine(FWork, 'rule-cache'));
    { what the shards of this run make once and only read (DLT.SharedFixture) }
    SetEnv('DLTESTER_SHARED_DIR', TPath.Combine(FWork, SHARED_FOLDER));
    SetEnv('DLTESTER_ENGINE_EXE', TDLBEngine.Hermetic(FOpt.Exe, FWork));
    Say(Format('NOTE: global atoms of this window station: %d of 16384 used', [TDLJobAtoms.Used]));
    Say(Format('NOTE: process-route engine: %s; mode=%s%s', [GetEnvironmentVariable('DLTESTER_ENGINE_EXE'), FMode,
      if FMode = MODE_INPROC then ' (TDLEngine.Run tests the engine code linked into the tester)' else '']));
    PrepareEvidence;
    try
      RunShards;
    except
      on EDLBStopped do
      begin
        Say(TDLBELog.Report(ELog.NewEntries));
        ListReds;
        raise;
      end;
    end;
    CheckAreas;
    if FSharded and (Length(FOpt.Categories) = 0) then CheckGoneCategories(TDLBDiscover.Categories(AreasDir));
    Say(TDLBELog.Report(ELog.NewEntries));
    Result:= Verdict;
  finally
    ELog.Free;
    CleanUp(Result);  // dl:ok function-result-ignored@38d6 -- REVIEWED 2026-12-24 SELFLZ26: the clean-up / heartbeat runs for its effect here; other callers read the answer
  end;
end;

function TDLBTesterRun.Main: Integer;
begin
  Result:= MakePlan;
  if Result <> GO_ON then Exit;
  if not FOpt.PlanOnly then Exit(Execute);
  Say(Format('DLTESTER %s plan shards=%d jobs=%d mode=%s', [FOpt.Tester, FShards.Count, if FSharded then FOpt.ShardJobs else 1, FMode]));
  Say('PLAN helpers: ' + string.Join(', ', Helpers));
  for var S: TDLBShard in FShards do Say(Format('PLAN shard=%s cap=%d argv=%s', [S.Name, S.CapMin, string.Join(' ', S.Argv)]));
  Result:= EXIT_GREEN;
end;

end.
