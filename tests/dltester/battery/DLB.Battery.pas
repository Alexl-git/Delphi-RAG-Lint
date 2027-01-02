unit DLB.Battery;

/// <summary>THE battery: runs every run_*.ps1 runner that is left under tests\ and the shards of DLTester.</summary>
/// <remarks>Exit codes: 0 green, 1 a FAIL / TIMEOUT or a TEMP growth, 2 nothing selected / bad arguments / refused, 77 nothing passed (all skipped). Every
/// child runs in its own Job Object (DLB.Spawn): a timeout kills the whole tree, and a runner's leftovers die when it
/// ends. Single-threaded scheduler: WaitForMultipleObjects in 500 ms slices. The runners are started with pwsh.exe
/// (explicit full path, never a shell association); preparing, building and the tester shards are native.</remarks>

interface

uses
  System.SysUtils,
  System.Diagnostics,
  System.Generics.Collections,
  DLB.Discover,
  DLB.ELog,
  DLT.TempGrowth,
  DLB.Inputs,
  DLB.Load,  // dl:ok uses-global-census@b5f5 -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.Tester,  // dl:ok uses-global-census@fa7e -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.TestXml,
  DLB.Tree;

const
  /// <summary>PowerShell 7: starts the script tests of tests\PS-KEEP.txt and the build gate (DL_BUILD_GATE), nothing else.</summary>
  PWSH_EXE = 'pwsh.exe';

type
  /// <summary>Command-line options.</summary>
  TDLBOptions = record
    /// <summary>Repo root; '' = found above the exe.</summary>
    Repo: string;
    /// <summary>--include patterns (already split).</summary>
    Include: TArray<string>;
    /// <summary>--exclude patterns (already split).</summary>
    Exclude: TArray<string>;
    /// <summary>Per-runner budget in seconds.</summary>
    TimeoutSec: Integer;
    /// <summary>Concurrent runners.</summary>
    Jobs: Integer;
    /// <summary>Enumerate only.</summary>
    List: Boolean;
    /// <summary>Minutes between heartbeats; 0 disables.</summary>
    HeartbeatMin: Double;
    /// <summary>Log folder; '' = %TEMP%\draglint_battery_&lt;stamp&gt;.</summary>
    LogDir: string;
    /// <summary>Skip the prepare step.</summary>
    SkipPrepare: Boolean;
    /// <summary>Run although a prerequisite of battery-inputs.tsv is missing (default: refuse with one list).</summary>
    AllowMissingPrereqs: Boolean;
    /// <summary>A missing optional input (checks SKIP without it) makes the run red (default: reported, exit unchanged).</summary>
    StrictInputs: Boolean;
    /// <summary>Previous-release engine; '' = resolved.</summary>
    OldExe: string;
    /// <summary>release, weekly or all; '' = release, or all when Include names the runners.</summary>
    Tier: string;
    /// <summary>File that lists runners proven by their Delphi twin; they are left out.</summary>
    SkipVerified: string;
    /// <summary>Use the tester exe that is there instead of building it first.</summary>
    NoBuild: Boolean;
    /// <summary>DLTester categories the run leaves out.</summary>
    ExcludeCategories: TArray<string>;
    /// <summary>DLTester shards in flight.</summary>
    ShardJobs: Integer;
    /// <summary>Engines or compilers one shard may start side by side; 0 = the processors divided by the shards.</summary>
    Workers: Integer;
    /// <summary>Per-shard cap in minutes.</summary>
    ShardTimeoutMin: Integer;
    /// <summary>Tester exe base name.</summary>
    Tester: string;
    /// <summary>Only these DLTester categories (no catch-all).</summary>
    Categories: TArray<string>;
    /// <summary>More shards for a window station of their own; the GUI areas always get one. all = every shard, none = no shard.</summary>
    OwnStation: TArray<string>;
    /// <summary>pwsh.exe; '' = found on PATH.</summary>
    Pwsh: string;
    /// <summary>The defaults.</summary>
    /// <returns>Options with every default set.</returns>
    class function Defaults: TDLBOptions; static;
    /// <summary>Parses the command line.</summary>
    /// <param name="pArgs">Arguments without the exe.</param>
    /// <param name="pOpts">Out: the options.</param>
    /// <returns>'' when valid, else the error text.</returns>
    class function Parse(const pArgs: TArray<string>; out pOpts: TDLBOptions): string; static;
  end;

  /// <summary>Result counts of a run.</summary>
  TDLBCounts = record
    /// <summary>PASS rows.</summary>
    Pass: Integer;
    /// <summary>FAIL rows, dropped rows included.</summary>
    Fail: Integer;
    /// <summary>TIMEOUT rows.</summary>
    TimeOut: Integer;
    /// <summary>SKIP rows.</summary>
    Skip: Integer;
    /// <summary>Jobs that produced no result.</summary>
    Dropped: Integer;
    /// <summary>The exit code of a run with these counts.</summary>
    /// <param name="pGrowthOk">No work folder was left in TEMP.</param>
    /// <param name="pIncomplete">An optional input was missing.</param>
    /// <param name="pStrict">--strict-inputs.</param>
    /// <returns>1 for a failure, a timeout, a left folder, or an incomplete strict run; 77 when nothing passed (a skip is not a pass); else 0.</returns>
    function ExitCode(pGrowthOk, pIncomplete, pStrict: Boolean): Integer;
  end;

  /// <summary>One battery run.</summary>
  /// <remarks>Create, Run once, Free. Sets process environment variables its children inherit
  /// (DRAGLINT_LAYOUT, DRAGLINT_DOT, DRAGLINT_OLD_EXE, DRAGLINT_BATTERY_PREPARED), like the script.</remarks>
  TDLBattery = class
  private
    FOpt: TDLBOptions;
    FRepo: string;
    FPwsh: string;
    FJobs: TObjectList<TDLBJob>;
    FSw: TStopwatch;
    FBeatEvery: Double;
    FLastBeat: TStopwatch;
    FLoad: TDLBLoad;
    FBeats: Integer;
    FDone: Integer;
    FTotal: Integer;
    FExternal: Integer;
    FAll: TArray<string>;
    FKept: TArray<string>;
    FUntracked: TArray<string>;
    FExcluded: Integer;
    FGit: TDLBGitFacts;
    FLogDir: string;
    FEffective: Integer;
    FShardCount: Integer;
    FFilterLines: TArray<string>;
    FGrowth: TDLTempGrowth;
    FELog: TDLBELog;
    FInputRows: TArray<TDLBInputRow>;
    FMissingInputs: TArray<TDLBInputRow>;
    FInputSkips: TArray<string>;
    FSkips: TArray<TDLBTestCase>;
    FReds: TArray<string>;
    function SetUpEnvironment: Integer;
    procedure Prepare;
    function CheckNames: Integer;
    function Enumerate: Integer;
    function FilterTier: Integer;
    function FilterVerified: Integer;
    function PrintHeader: Boolean;
    procedure PrintSuites;
    procedure PrintPreconditions;
    function CheckInputs: Boolean;
    procedure PrintInputCategory;
    procedure PrintSkipReasons;
    procedure BuildJobs;
    procedure RunJobs;
    function Count: TDLBCounts;
    procedure PrintLists(const pCounts: TDLBCounts);
    function Summarize: Integer;
    procedure StartJob(pJob: TDLBJob);
    procedure ReapJob(pJob: TDLBJob; pKilled: Boolean);
    procedure RunTester(pJob: TDLBJob);
    procedure AddShardRow(pShard: TDLBShard);
    procedure PrintTests;
    function Heartbeat(const pRunning: string): Boolean;
    procedure RunPhase(pSet: TList<TDLBJob>; pConcurrency: Integer; const pStyle: string);
    procedure SweepRunnerTemp(pPid: Cardinal);
  public
    /// <summary>A run with pOpt.</summary>
    /// <param name="pOpt">Parsed options.</param>
    constructor Create(const pOpt: TDLBOptions);
    /// <summary>Frees the jobs (any still running die with their job).</summary>
    destructor Destroy; override;
    /// <summary>Runs the battery.</summary>
    /// <returns>The exit code: 0 green, 1 red, 2 refused.</returns>
    function Run: Integer;
  end;

const
  /// <summary>Driver version printed in the header.</summary>
  DLB_VERSION = '2.0';

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Math,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Defaults,
  DLB.Engine,  // dl:ok uses-global-census@0dd2 -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.Glob,
  DLB.Prepare,
  DLB.Report,
  DLB.Spawn,
  DLT.Paths,
  DLT.Temp,
  DLB.Tiers;  // dl:ok uses-global-census@eddf -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift

const
  SLICE_MS = 500;
  STOP_DELETE_TRIES = 150; { half a minute: on a full machine a file can stay open for seconds after its process }
  GO_ON = -1;
  EXIT_GREEN = 0;
  EXIT_RED = 1;
  EXIT_REFUSED = 2;
  MS_PER_SEC = 1000;
  SEC_PER_MIN = 60;
  STALE_SHOWN = 12;
  DEFAULT_TIMEOUT_SEC = 600;
  DEFAULT_HEARTBEAT_MIN = 10;
  DEFAULT_SHARD_JOBS = 4;
  DEFAULT_SHARD_TIMEOUT_MIN = 60;
  JOBS_BUDGET_FACTOR = 2;
  STYLE_SERIAL = 'serial';
  STYLE_PARALLEL = 'parallel';
  STYLE_QUARANTINE = 'quarantine';
  SUITE_WIDTH = 16;
  REDS_FILE = 'reds.txt';
  SERIAL_WIDTH = 56;

procedure Say(const pLine: string);
begin
  TDLBReport.Say(pLine);
end;

function Pad(const pText: string; pWidth: Integer): string;
begin
  Result:= pText;
  while Length(Result) < pWidth do Result:= Result + ' ';
end;

function PadLeft(const pText: string; pWidth: Integer): string;
begin
  Result:= pText;
  while Length(Result) < pWidth do Result:= ' ' + Result;
end;

procedure SetEnv(const pName, pValue: string);
begin
  if pValue = '' then SetEnvironmentVariable(PChar(pName), nil)
  else SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

{ TDLBOptions }

class function TDLBOptions.Defaults: TDLBOptions;
begin
  Result:= Default(TDLBOptions);
  Result.TimeoutSec:= DEFAULT_TIMEOUT_SEC;
  Result.Jobs:= 1;
  Result.HeartbeatMin:= DEFAULT_HEARTBEAT_MIN;
  Result.ShardJobs:= DEFAULT_SHARD_JOBS;
  Result.ShardTimeoutMin:= DEFAULT_SHARD_TIMEOUT_MIN;
  Result.Tester:= DLB_DEFAULT_TESTER;
end;

class function TDLBOptions.Parse(const pArgs: TArray<string>; out pOpts: TDLBOptions): string;
var
  I: Integer;

  function Value: string;
  begin
    if (I + 1 > High(pArgs)) or pArgs[I + 1].StartsWith('--') then raise EArgumentException.CreateFmt('%s needs a value', [pArgs[I]]);
    Inc(I);
    Result:= pArgs[I];
  end;

  function IntValue: Integer;
  begin
    var S: string:= Value;
    if not TryStrToInt(S, Result) then raise EArgumentException.CreateFmt('%s: not a number: %s', [pArgs[I - 1], S]);
  end;

begin
  pOpts:= Defaults;
  Result:= '';
  I:= 0;
  try
    while I <= High(pArgs) do
    begin
      var A: string:= pArgs[I].ToLower;
      if A = '--repo' then pOpts.Repo:= Value
      else if A = '--include' then pOpts.Include:= pOpts.Include + SplitPatterns([Value])
      else if A = '--exclude' then pOpts.Exclude:= pOpts.Exclude + SplitPatterns([Value])
      else if A = '--timeout-sec' then pOpts.TimeoutSec:= IntValue
      else if A = '--jobs' then pOpts.Jobs:= IntValue
      else if A = '--list' then pOpts.List:= True
      else if A = '--heartbeat-min' then
      begin
        var S: string:= Value;
        if not TryStrToFloat(S, pOpts.HeartbeatMin, TFormatSettings.Invariant) then
          raise EArgumentException.Create('--heartbeat-min: not a number: ' + S);
      end
      else if A = '--log-dir' then pOpts.LogDir:= Value
      else if A = '--skip-prepare' then pOpts.SkipPrepare:= True
      else if A = '--allow-missing-prereqs' then pOpts.AllowMissingPrereqs:= True
      else if A = '--strict-inputs' then pOpts.StrictInputs:= True
      else if A = '--old-exe' then pOpts.OldExe:= Value
      else if A = '--tier' then
      begin
        pOpts.Tier:= Value.ToLower;
        if not MatchStr(pOpts.Tier, [DLB_TIER_RELEASE, DLB_TIER_WEEKLY, DLB_TIER_ALL]) then
          raise EArgumentException.Create('--tier: release, weekly or all');
      end
      else if A = '--skip-verified' then pOpts.SkipVerified:= Value
      else if A = '--no-build' then pOpts.NoBuild:= True
      else if A = '--exclude-categories' then pOpts.ExcludeCategories:= SplitPatterns([Value])
      else if A = '--shard-jobs' then pOpts.ShardJobs:= Max(1, IntValue)
      else if A = '--workers' then pOpts.Workers:= Max(1, IntValue)
      else if A = '--shard-timeout-min' then pOpts.ShardTimeoutMin:= IntValue
      else if A = '--tester' then pOpts.Tester:= Value
      else if A = '--categories' then pOpts.Categories:= SplitPatterns([Value])
      else if A = '--own-station' then pOpts.OwnStation:= SplitPatterns([Value])
      else if A = '--pwsh' then pOpts.Pwsh:= Value
      else raise EArgumentException.Create('unknown argument: ' + pArgs[I]);
      Inc(I);
    end;
  except
    on E: EArgumentException do Result:= E.Message;
  end;
end;

{ TDLBattery }

constructor TDLBattery.Create(const pOpt: TDLBOptions);
begin
  inherited Create;
  FOpt:= pOpt;
  FJobs:= TObjectList<TDLBJob>.Create(True);
  FLoad:= TDLBLoad.Create(DLB_LOAD_WINDOW_MS);
end;

destructor TDLBattery.Destroy;
begin
  FGrowth.Free;
  FELog.Free;
  FJobs.Free;
  FLoad.Free;
  inherited;
end;

procedure TDLBattery.SweepRunnerTemp(pPid: Cardinal);
begin
  var Locked: TArray<string>;
  TDLBTree.RemoveRunnerTemp(pPid, TArray<string>.Create(TPath.GetTempPath, GetEnvironmentVariable('LOCALAPPDATA')), Locked);
  for var L: string in Locked do TDLBReport.Say('      (runner temp dir left behind, locked: ' + L + ')');
end;

procedure TDLBattery.StartJob(pJob: TDLBJob);
begin
  pJob.Child:= TDLBChild.Create;
  try
    Inc(FExternal);
    var Args: TArray<string>:= ['-NoProfile', '-NonInteractive', '-File', pJob.FullPath];
    if pJob.NeedsExe then Args:= Args + ['-Exe', TPath.Combine(FRepo, DLB_BUILT_ENGINE)];
    { CWD = the repo root, the deliberate worst case: a runner that depends on its own folder must fail here }
    pJob.Child.Start(FPwsh, Args, FRepo, pJob.LogFile, pJob.LogFile + '.err');
  except
    on E: EOSError do
    begin
      FreeAndNil(pJob.Child);
      pJob.State:= 'FAIL';
      pJob.ExitCode:= '';
      TFile.WriteAllText(pJob.LogFile + '.err', 'DLBattery: could not start: ' + E.Message + sLineBreak);
    end;
  end;
end;

procedure TDLBattery.AddShardRow(pShard: TDLBShard);
begin
  var J: TDLBJob:= TDLBJob.Create;
  FJobs.Add(J);
  Inc(FShardCount);
  J.Kind:= jkShard;
  J.Rel:= TDLBDiscover.TesterItem(FOpt.Tester) + '#' + pShard.Name;
  J.Name:= FOpt.Tester + '.exe';
  J.Budget:= pShard.CapMin * SEC_PER_MIN;
  J.State:= pShard.State;
  J.ExitCode:= pShard.ExitCode;
  J.Seconds:= pShard.Seconds;
  J.LogFile:= pShard.Log;
  J.TestPass:= pShard.Pass;
  J.TestFail:= pShard.Fail;
  J.TestSkip:= pShard.Skip;
  for var C: TDLBTestCase in pShard.Cases do
  begin
    if C.Verdict = tvSkip then FSkips:= FSkips + [C];
    var Inp: string:= if C.Verdict = tvSkip then TDLBInputs.SkipInput(FInputRows, C.Name + '  ' + C.Text) else '';
    if Inp <> '' then FInputSkips:= FInputSkips + [Format('%s :: %s  %s', [Inp, C.Name, C.Text])];
  end;
end;

procedure TDLBattery.RunTester(pJob: TDLBJob);
var
  R: TDLBTesterRun;
begin
  Say('');
  Say(Format('=== %s: %d shard(s) at a time, cap %d min each (battery\shard-caps.tsv can raise it) ===', [FOpt.Tester, FOpt.ShardJobs, FOpt.ShardTimeoutMin]));
  var O: TDLBTestOptions:= TDLBTestOptions.Defaults(FRepo);
  O.Tester:= FOpt.Tester;
  O.Categories:= FOpt.Categories;
  O.ExcludeCategories:= FOpt.ExcludeCategories;
  O.OwnStation:= FOpt.OwnStation;
  O.NoBuild:= FOpt.NoBuild;
  O.Quiet:= True;
  O.TimeoutMin:= FOpt.ShardTimeoutMin;
  O.ShardJobs:= FOpt.ShardJobs;
  O.Workers:= FOpt.Workers;
  O.WorkDir:= TPath.Combine(FLogDir, 'dltester');
  O.RedsFile:= TPath.Combine(FLogDir, REDS_FILE);
  var Before: Integer:= FTotal - 1;
  R:= TDLBTesterRun.Create(O);
  try
    var Code: Integer:= R.MakePlan;
    FTotal:= Before + R.Shards.Count;
    R.OnTick:=
      procedure(pWhat: string)
      begin
        FLoad.Sample;
        FDone:= 0;
        for var S: TDLBShard in R.Shards do
          if S.State <> '' then Inc(FDone);
        Heartbeat(pWhat);  // dl:ok function-result-ignored@7b29 -- REVIEWED 2026-12-24 SELFLZ26: the clean-up / heartbeat runs for its effect here; other callers read the answer
      end;
    if Code = GO_ON then Code:= R.Execute;
    var Ran: Boolean:= False;
    for var S: TDLBShard in R.Shards do Ran:= Ran or (S.State <> '');
    if Ran then
    begin
      for var S: TDLBShard in R.Shards do AddShardRow(S);
      FReds:= R.Reds;
      FDone:= R.Shards.Count;
      FJobs.Remove(pJob); { its shards stand for it }
      Exit;
    end;
    pJob.State:= 'FAIL';
    pJob.ExitCode:= Code.ToString;
    TFile.WriteAllText(pJob.LogFile, 'DLBattery: no shard was started; the reason is the FATAL line of the console output' + sLineBreak);
    FTotal:= Before + 1;
    FDone:= 1;
  finally
    R.Free;
  end;
end;

procedure TDLBattery.ReapJob(pJob: TDLBJob; pKilled: Boolean);
begin
  pJob.Seconds:= pJob.Child.ElapsedMs / MS_PER_SEC;
  if pKilled then
  begin
    pJob.State:= 'TIMEOUT';
    pJob.ExitCode:= '';
  end
  else
  begin
    pJob.ExitCode:= IntToStr(pJob.Child.ExitCode);
    if pJob.Child.ExitCode = 0 then pJob.State:= 'PASS'
    else if pJob.Child.ExitCode = DLB_EXIT_SKIP then pJob.State:= 'SKIP'
    else pJob.State:= 'FAIL';
    pJob.Leftovers:= pJob.Child.ActiveProcesses;
  end;
  var Pid: Cardinal:= pJob.Child.Pid;
  FreeAndNil(pJob.Child); { job close: whatever the runner left running dies here }
  SweepRunnerTemp(Pid);
  Inc(FDone);
end;

function TDLBattery.Heartbeat(const pRunning: string): Boolean;  // dl:ok separate-query-from-modifier@e1e9 -- REVIEWED 2026-12-24 SELFLZ26: a step of the run: it does its work and answers with a count or whether to go on
begin
  Result:= False;
  if FBeatEvery <= 0 then Exit;
  if FLastBeat.Elapsed.TotalMinutes < FBeatEvery then Exit;
  FLastBeat:= TStopwatch.StartNew;
  Inc(FBeats);
  var Elapsed: Double:= FSw.Elapsed.TotalSeconds;
  var Eta: string:= 'n/a (no runner has completed yet)';
  if FDone > 0 then
  begin
    var Remain: Double:= (Elapsed / FDone) * (FTotal - FDone);
    Eta:= Format('%s min remaining (est), finish ~%s', [TDLBReport.N1(Remain / SEC_PER_MIN),
      FormatDateTime('hh:nn', IncSecond(Now, Round(Remain)))]);
  end;
  TDLBReport.Banner(Format('BATTERY STILL RUNNING -- heartbeat #%d', [FBeats]), [
    'elapsed   : ' + TDLBReport.N1(Elapsed / SEC_PER_MIN) + ' min',
    Format('progress  : %d of %d runners done, %d remaining', [FDone, FTotal, FTotal - FDone]),
    'running   : ' + pRunning,
    'load      : ' + FLoad.Text,
    'eta       : ' + Eta,
    'This run is NOT finished. Do not type the next command yet.']);
  Result:= True;
end;

procedure TDLBattery.RunPhase(pSet: TList<TDLBJob>; pConcurrency: Integer; const pStyle: string);
var
  Handles: array of THandle;
begin
  var Queue: TQueue<TDLBJob>:= TQueue<TDLBJob>.Create;
  var Running: TList<TDLBJob>:= TList<TDLBJob>.Create;
  var Deadline: TDictionary<TDLBJob, Int64>:= TDictionary<TDLBJob, Int64>.Create;
  try
    for var J: TDLBJob in pSet do Queue.Enqueue(J);
    var N: Integer:= 0;
    while (Queue.Count > 0) or (Running.Count > 0) do
    begin
      while (Queue.Count > 0) and (Running.Count < pConcurrency) do
      begin
        var J: TDLBJob:= Queue.Dequeue;
        Inc(N);
        if pStyle = STYLE_SERIAL then
          TDLBReport.SayNoNewline(Format('[%s/%d] %s ... ', [PadLeft(IntToStr(N), 3), pSet.Count, J.Rel]))
        else if pStyle = STYLE_QUARANTINE then
          TDLBReport.SayNoNewline(Format('[serial %s/%d] %s ... ', [PadLeft(IntToStr(N), 2), pSet.Count, J.Rel]));
        StartJob(J);
        if J.Child = nil then
        begin
          Inc(FDone);
          if (pStyle = STYLE_SERIAL) or (pStyle = STYLE_QUARANTINE) then TDLBReport.Say('FAIL (0.0s)')
          else TDLBReport.Say(Format('  %s %s (0.0s)', [Pad('FAIL', 7), J.Rel]));
          Continue;
        end;
        Running.Add(J);
        Deadline.Add(J, FSw.ElapsedMilliseconds + Int64(J.Budget) * MS_PER_SEC);
      end;
      if TDLBChild.Closed then
      begin
        for var J: TDLBJob in Running do
        begin
          J.Child.WaitTree; { a process that is still ending has its log open }
          var Pid: Cardinal:= J.Child.Pid;
          FreeAndNil(J.Child);
          SweepRunnerTemp(Pid);
        end;
        raise EDLBStopped.Create('stopped');
      end;
      if Running.Count = 0 then Continue;
      SetLength(Handles, Running.Count);
      for var I: Integer:= 0 to Running.Count - 1 do Handles[I]:= Running[I].Child.ProcessHandle;
      WaitForMultipleObjects(Length(Handles), @Handles[0], False, SLICE_MS);
      FLoad.Sample;
      if TDLBChild.Closed then Continue; { a child that ended now was ended by the stop: it is no red test, and the run has no result }
      for var J: TDLBJob in Running.ToArray do
      begin
        var Ended: Boolean:= J.Child.Wait(0);
        var Killed: Boolean:= False;
        if (not Ended) and (FSw.ElapsedMilliseconds >= Deadline[J]) then
        begin
          J.Child.KillTree;
          Killed:= True;
        end;
        if not (Ended or Killed) then Continue;
        Running.Remove(J);
        ReapJob(J, Killed);
        var Tail: string:= Format('%s (%ss)', [J.State, TDLBReport.N1(J.Seconds)]);
        if (pStyle = STYLE_SERIAL) or (pStyle = STYLE_QUARANTINE) then TDLBReport.Say(Tail)
        else TDLBReport.Say(Format('  %s %s (%ss)', [Pad(J.State, 7), J.Rel, TDLBReport.N1(J.Seconds)]));
        if J.Leftovers > 0 then
          TDLBReport.Say(Format('      (%s left %d process(es) running -- killed with its job)', [J.Rel, J.Leftovers]));
      end;
      if (Running.Count > 0) and Heartbeat(Format('%s  (%ds so far, budget %ds)', [Running[0].Rel, Running[0].Child.ElapsedMs div MS_PER_SEC,
        Running[0].Budget])) and (pStyle = STYLE_SERIAL) then
        TDLBReport.SayNoNewline(Format('[%s/%d] %s ... ', [PadLeft(IntToStr(N), 3), pSet.Count, Running[0].Rel]));
    end;
  finally
    Deadline.Free;
    Running.Free;
    Queue.Free;
  end;
end;

function TDLBattery.SetUpEnvironment: Integer;
begin
  Result:= -1;
  FRepo:= FOpt.Repo;
  if FRepo = '' then FRepo:= TDLBTree.FindRepo(ExtractFilePath(ParamStr(0)));
  if FRepo = '' then
  begin
    TDLBReport.Say('DLBattery: no repo (tests\dltester\battery\DLBattery.dpr) above the exe; pass --repo <dir>');
    Exit(EXIT_REFUSED);
  end;
  FRepo:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(FRepo));
  FPwsh:= TDLBChild.FindOnPath(if FOpt.Pwsh <> '' then FOpt.Pwsh else PWSH_EXE);
  UseDevGraphviz;
  SetEnv('DRAGLINT_LAYOUT', 'v1');
  if not FOpt.List then
  begin
    var Old: TDLBOldEngine:= TDLBTree.OldEngine(FRepo, FOpt.OldExe);
    if Old.Refusal <> '' then
    begin
      TDLBReport.Say(Old.Refusal);
      Exit(EXIT_REFUSED);
    end;
    SetEnv('DRAGLINT_OLD_EXE', Old.Path);
    if Old.Path <> '' then TDLBReport.Say('  old engine (DRAGLINT_OLD_EXE)                   : ' + Old.Path)
    else TDLBReport.Say('  WARNING: no previous-release engine found (no rel-* release folder in the temp root); ' +
      'old-vs-new runners will SKIP/FAIL');
    if TDLPaths.FrozenEngineMissing <> '' then TDLBReport.Say('  WARNING: ' + TDLPaths.FrozenEngineMissing);
  end;
end;

procedure TDLBattery.Prepare;
var
  O: TDLBPrepareOptions;
begin
  if FOpt.SkipPrepare or (GetEnvironmentVariable(PREPARED_ENV) <> '') then Exit;
  SetEnv(PREPARED_ENV, '1');
  O:= Default(TDLBPrepareOptions);
  O.Repo:= FRepo;
  var P: TDLBPrepare:= TDLBPrepare.Create(O);
  try
    try
      if P.Run <> EXIT_GREEN then Say('prepare: some prerequisites are missing; checks that need them will fail.');
    except
      on E: Exception do Say('prepare: ' + E.Message);
    end;
  finally
    P.Free;
  end;
end;

function TDLBattery.FilterTier: Integer;  // dl:ok separate-query-from-modifier@58dd -- REVIEWED 2026-12-24 SELFLZ26: a step of the run: it does its work and answers with a count or whether to go on
var
  Rows: TArray<TDLBTierRow>;
  Row: TArray<TDLBTierRow>;
begin
  Result:= GO_ON;
  var Tier: string:= FOpt.Tier;
  if Tier = '' then Tier:= if Length(FOpt.Include) > 0 then DLB_TIER_ALL else DLB_TIER_RELEASE;
  if Tier = DLB_TIER_ALL then
  begin
    FFilterLines:= FFilterLines + ['  --tier                                           : all' +
      (if FOpt.Tier = '' then ' (--include names the runners; pass --tier to filter)' else '')];
    Exit;
  end;
  var F: string:= TPath.Combine(FRepo, 'tests\battery-tiers.tsv');
  if not TFile.Exists(F) then
  begin
    Say(Format('  ERROR: --tier %s needs the tier manifest %s; it is missing. Use --tier all for the whole battery.', [Tier, F]));
    Exit(EXIT_REFUSED);
  end;
  Rows:= TDLBTiers.Parse(TFile.ReadAllText(F));
  var Kept: TArray<string>:= nil;
  var Unlisted: TArray<string>:= nil;
  for var K: string in FKept do
  begin
    Row:= nil;
    for var R: TDLBTierRow in Rows do
      if SameText(R.Runner, K) then Row:= [R];
    if Length(Row) = 0 then Unlisted:= Unlisted + [K];
    if (Length(Row) = 0) or (Row[0].Tier = Tier) then Kept:= Kept + [K];
  end;
  FFilterLines:= FFilterLines + [Format('  --tier %s : runners skipped by tier = %d (the other tier in tests\battery-tiers.tsv)', [Tier, Length(FKept) - Length(Kept)])];
  for var U: string in Unlisted do
    FFilterLines:= FFilterLines + [Format('  WARNING: %s has no tier in tests\battery-tiers.tsv -- it runs in every tier; classify it: DLBattery.exe tiers --add-missing', [U])];
  FKept:= Kept;
end;

function TDLBattery.FilterVerified: Integer;  // dl:ok separate-query-from-modifier@945a -- REVIEWED 2026-12-24 SELFLZ26: a step of the run: it does its work and answers with a count or whether to go on
begin
  Result:= GO_ON;
  if FOpt.SkipVerified = '' then Exit;
  if not TFile.Exists(FOpt.SkipVerified) then
  begin
    Say('  ERROR: --skip-verified file not found: ' + FOpt.SkipVerified);
    Exit(EXIT_REFUSED);
  end;
  var Listed: TArray<string>:= nil;
  for var L: string in TFile.ReadAllLines(FOpt.SkipVerified) do
  begin
    var T: string:= L.Trim.Replace('\', '/');
    if (T = '') or T.StartsWith('#') then Continue;
    { an absolute path of any tree counts from its tests folder on }
    var P: Integer:= T.ToLower.LastIndexOf('/tests/') + 1;
    if (P > 0) and not T.StartsWith('tests/', True) then T:= T.Substring(P);
    if not MatchText(T, Listed) then Listed:= Listed + [T];
  end;
  var Kept: TArray<string>:= nil;
  for var K: string in FKept do
    if not MatchText(K, Listed) then Kept:= Kept + [K];
  var Left: Integer:= Length(FKept) - Length(Kept);
  FFilterLines:= FFilterLines + [Format('  --skip-verified %s : skipped %d runner(s) proven by their Delphi twin', [FOpt.SkipVerified, Left]),
    Format('  --skip-verified listed runners not found in this selection : %d', [Length(Listed) - Left])];
  FKept:= Kept;
end;

function AnyMatches(const pItems: TArray<string>; const pPattern: string): Boolean;
begin
  for var S: string in pItems do
    if MatchesAny(S, [pPattern]) then Exit(True);
  Result:= False;
end;

{ One wrong name among good ones would leave the run green without its runners. }
function TDLBattery.CheckNames: Integer;
begin
  Result:= GO_ON;
  var Bad: TArray<string>:= nil;
  for var P: string in FOpt.Include do
    if not AnyMatches(FAll, P) then Bad:= Bad + ['--include matches nothing: ' + P];
  for var P: string in FOpt.Exclude do
    if not AnyMatches(FAll, P) then Bad:= Bad + ['--exclude matches nothing: ' + P];
  var Areas: string:= TPath.Combine(FRepo, 'tests\dltester\areas');
  var Known: TArray<string>:= [DLB_NO_CATEGORY];
  if TDirectory.Exists(Areas) then Known:= Known + TDLBDiscover.Categories(Areas);
  for var C: string in FOpt.Categories do
    if not MatchText(C, Known) then Bad:= Bad + ['--categories matches nothing: ' + C];
  for var C: string in FOpt.ExcludeCategories do
    if not MatchText(C, Known) then Bad:= Bad + ['--exclude-categories matches nothing: ' + C];
  if Bad = nil then Exit;
  for var L: string in Bad do Say('  ERROR: ' + L);
  Say('         Runner patterns match the repo-relative path, e.g. tests/autotest/run_name.ps1; nothing was run.');
  Result:= DLB_EXIT_NO_MATCH;
end;

function TDLBattery.Enumerate: Integer;  // dl:ok separate-query-from-modifier@4acb -- REVIEWED 2026-12-24 SELFLZ26: a step of the run: it does its work and answers with a count or whether to go on
begin
  FAll:= TDLBDiscover.BatteryItems(FRepo, FOpt.Tester);
  FKept:= nil;
  FExcluded:= 0;
  Result:= CheckNames;
  if Result <> GO_ON then Exit;
  for var Rel: string in FAll do
    if MatchesAny(Rel, FOpt.Exclude) then Inc(FExcluded)
    else if (Length(FOpt.Include) = 0) or MatchesAny(Rel, FOpt.Include) then FKept:= FKept + [Rel];
  Result:= FilterTier;
  if Result = GO_ON then Result:= FilterVerified;
  if Result <> GO_ON then Exit;
  FGit:= TDLBTree.Git(FRepo, TPath.GetTempPath);
  FUntracked:= nil;
  if Length(FGit.Tracked) = 0 then Exit;
  for var Rel: string in FAll do
    if not MatchText(Rel, FGit.Tracked) and (Rel <> TDLBDiscover.TesterItem(FOpt.Tester)) then FUntracked:= FUntracked + [Rel];
end;

function TDLBattery.PrintHeader: Boolean;
var
  Dark: Integer;
begin
  Say('');
  Say('=== drag-lint battery ===');
  Say('  tree                                             : ' + FRepo);
  Say(Format('  commit / worktree state                          : %s / %s',
    [if FGit.Head <> '' then FGit.Head else '(git unavailable)', if FGit.Dirty <> '' then FGit.Dirty else 'unknown']));
  Say('  driver                                           : DLBattery.exe ' + DLB_VERSION + ' (pwsh ' + FPwsh + ')');
  Say(Format('  found under tests\ (run_*.ps1 and the tester)     : %d', [Length(FAll)]));
  Say(Format('  ... of which UNTRACKED in this tree              : %d', [Length(FUntracked)]));
  for var U: string in FUntracked do
    Say(Format('      %s  -- exists only in THIS tree; a clean checkout does not enumerate it', [U]));
  var Bats: Integer:= TDLBTree.LegacyBat(FRepo, Dark);
  Say(Format('  legacy .bat tests                                : %d (%d driven by a DLTester twin)', [Bats, Bats - Dark]));
  Say(Format('  ... still reached by NOTHING (status unknown)    : %d', [Dark]));
  if Dark > 0 then Say('      see docs\INBOX-68-bat-tests-are-invisible-to-the-battery.md');
  Say(Format('  excluded by policy                               : %d', [FExcluded]));
  for var K: string in FOpt.Exclude do Say(Format('      %s  -- (caller-supplied --exclude)', [K]));
  if Length(FOpt.Exclude) > 0 then
  begin
    Say('  --exclude filter                                 : ' + string.Join(', ', FOpt.Exclude));
    Say('  EXCLUSIONS APPLIED -- this is NOT the full battery.');
    Say('  Every --exclude entry needs a stated reason in the report that quotes this run.');
  end;
  if Length(FOpt.Include) > 0 then
  begin
    Say('  --include filter                                 : ' + string.Join(', ', FOpt.Include));
    Say('  SUBSET RUN -- this is NOT the full battery.');
  end;
  for var L: string in FFilterLines do Say(L);
  Say('  load                                             : ' + FLoad.Text);
  Say(Format('  runners to execute                               : %d', [Length(FKept)]));
  Say(Format('  per-runner timeout                               : %ds', [FOpt.TimeoutSec]));
  Result:= Length(FKept) > 0;
  if Result then Exit;
  Say('');
  Say('  ERROR: the filters selected ZERO runners. Refusing to report a green empty battery.');
  if Length(FOpt.Include) > 0 then Say('         --include: ' + string.Join(' | ', FOpt.Include));
  if Length(FOpt.Exclude) > 0 then Say('         --exclude: ' + string.Join(' | ', FOpt.Exclude));
  Say('         Patterns match the repo-relative path, e.g. tests/autodoc/run_doc_cap.ps1');
  Say('');
end;

procedure TDLBattery.PrintSuites;
begin
  var Suites: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var F: string in FKept do
    begin
      var S: string:= TDLBDiscover.SuiteOf(F);
      var C: Integer;
      if not Suites.TryGetValue(S, C) then C:= 0;
      Suites.AddOrSetValue(S, C + 1);
    end;
    var Names: TArray<string>:= Suites.Keys.ToArray;
    TArray.Sort<string>(Names, TComparer<string>.Construct(DLBSortCompare));
    Say('  by suite:');
    for var S: string in Names do Say(Format('      %s %d', [Pad(S, SUITE_WIDTH), Suites[S]]));
  finally
    Suites.Free;
  end;
  Say('');
end;

procedure TDLBattery.PrintPreconditions;
begin
  var Missing: TArray<string>:= TDLBTree.MissingRules(FRepo);
  var Stale: TArray<string>:= TDLBTree.StaleRules(FRepo);
  var RulesSrc: string:= TPath.Combine(FRepo, 'rules');
  if Length(Stale) > 0 then
  begin
    Say('  *** RULE CATALOGUE BESIDE THE EXE IS STALE ***');
    for var I: Integer:= 0 to Min(STALE_SHOWN, Length(Stale)) - 1 do Say('      ' + Stale[I]);
    if Length(Stale) > STALE_SHOWN then Say(Format('      ... and %d more', [Length(Stale) - STALE_SHOWN]));
    Say('      The suites below will measure the OLD rules, and will PASS while doing it.');
    Say('      Fix:');
    for var M: string in TDLBTree.RulesDsts do
      Say(Format('        Copy-Item "%s\*.scm","%s\*.json" "%s\%s\" -Force', [RulesSrc, RulesSrc, FRepo, M]));
    Say('      Continuing anyway -- same reasoning as the presence check below.');
    Say('');
  end
  else if Length(Missing) = 0 then Say('  rule catalogue matches rules\ by content     : yes');
  var StaleC: TArray<string>:= TDLBTree.StaleCast(FRepo);
  if Length(StaleC) > 0 then
  begin
    Say(Format('  *** casts.castlib beside the exe is MISSING or STALE: %s ***', [string.Join(', ', StaleC)]));
    Say(Format('      Fix: rebuild with build\build_draglint_win64.bat, or Copy-Item "%s" to each.',
      [TPath.Combine(FRepo, 'docs\examples\convrules\casts.castlib')]));
  end
  else Say('  casts.castlib beside the exe matches docs\   : yes');
  if Length(Missing) = 0 then
  begin
    Say('  rule catalogue beside the exe                     : present (' + string.Join(', ', TDLBTree.RulesDsts) + ')');
    Say('');
    Exit;
  end;
  Say('  *** PRECONDITION MISSING: no rule catalogue beside the exe ***');
  for var M: string in Missing do Say('      absent or empty: ' + M);
  Say('      Runners that invoke the exe without --rules-dir resolve <exe-dir>\rules and');
  Say('      will fail WITHOUT naming this as the cause. The tracked source is rules\ at');
  Say('      the repo root; the copies beside the exe are gitignored and nothing stages');
  Say('      them, so a fresh clone never has them. Fix:');
  for var M: string in Missing do
    Say(Format('        Copy-Item "%s\*.scm","%s\*.json" "%s\%s\" -Force', [RulesSrc, RulesSrc, FRepo, M]));
  Say('      Continuing anyway -- a battery that refuses to start hides more than it saves.');
  Say('');
end;

function TDLBattery.CheckInputs: Boolean;
begin
  Result:= True;
  var Dir: string:= TPath.Combine(FRepo, 'tests\dltester\battery');
  var InFile: string:= TPath.Combine(Dir, 'battery-inputs.tsv');
  if not TFile.Exists(InFile) then
  begin
    Say('  WARNING: ' + InFile + ' not found -- prerequisites and inputs are not checked');
    Exit;
  end;
  FInputRows:= TDLBInputs.Parse(TFile.ReadAllText(InFile));
  TDLBInputs.ExportEnv(FInputRows, FRepo);
  FMissingInputs:= TDLBInputs.Missing(FInputRows, ikInput, FRepo, FKept);
  var Pre: TArray<TDLBInputRow>:= TDLBInputs.Missing(FInputRows, ikPrereq, FRepo, FKept);
  if Length(Pre) = 0 then
  begin
    Say(Format('  battery prerequisites (battery-inputs.tsv)       : all present (%d optional input(s) missing)', [Length(FMissingInputs)]));
    Exit;
  end;
  Say('');
  Say(Format('  *** %d BATTERY PREREQUISITE(S) MISSING -- one list instead of scattered failures ***', [Length(Pre)]));
  for var R: TDLBInputRow in Pre do
  begin
    Say('      missing : ' + R.Name + '  (' + TDLBInputs.Resolve(R, FRepo) + ')');
    Say('        made by: ' + R.Provider);
  end;
  Say('      Fix: DLBattery.exe prepare   (or run without --skip-prepare), then re-run.');
  if FOpt.AllowMissingPrereqs then
  begin
    Say('      --allow-missing-prereqs: continuing; every check that needs them will FAIL.');
    Exit;
  end;
  Say('      Refusing to start (exit 2). Override with --allow-missing-prereqs.');
  Say('');
  Result:= False;
end;

procedure TDLBattery.PrintInputCategory;
begin
  if (Length(FMissingInputs) = 0) and (Length(FInputSkips) = 0) then Exit;
  Say('');
  Say('=== INPUT-MISSING (not a pass: these checks did not run) ===');
  for var R: TDLBInputRow in FMissingInputs do
  begin
    Say('  input absent : ' + R.Name + '  (' + TDLBInputs.Resolve(R, FRepo) + ')');
    Say('    made by    : ' + R.Provider);
  end;
  for var S: string in FInputSkips do Say('  skipped      : ' + S);
  Say('  A green run with this block is INCOMPLETE; --strict-inputs makes it red.');
end;

procedure TDLBattery.PrintSkipReasons;
begin
  if Length(FSkips) = 0 then Exit;
  Say('');
  Say(Format('=== SKIPPED TESTS BY REASON: %d (not a pass) ===', [Length(FSkips)]));
  for var L: string in TDLBTestXml.SkipReasons(FSkips) do Say('  ' + L);
end;

procedure TDLBattery.BuildJobs;
begin
  FEffective:= if FOpt.Jobs > 1 then FOpt.TimeoutSec * JOBS_BUDGET_FACTOR else FOpt.TimeoutSec;
  for var Rel: string in FKept do
  begin
    var J: TDLBJob:= TDLBJob.Create;
    FJobs.Add(J);
    J.Kind:= if Rel = TDLBDiscover.TesterItem(FOpt.Tester) then jkTester else jkRunner;
    J.FullPath:= TPath.Combine(FRepo, Rel.Replace('/', '\'));
    J.Rel:= Rel;
    J.Name:= ExtractFileName(J.FullPath);
    J.LogFile:= TPath.Combine(FLogDir, TDLBReport.LogName(Rel));
    if J.Kind = jkTester then Continue;
    J.NeedsExe:= TDLBDiscover.NeedsExe(J.FullPath);
    J.Budget:= FEffective;
  end;
  FTotal:= FJobs.Count;
end;

procedure TDLBattery.RunJobs;
begin
  for var J: TDLBJob in FJobs.ToArray do
    if J.Kind = jkTester then RunTester(J);
  var Par: TList<TDLBJob>:= TList<TDLBJob>.Create;
  var Ser: TList<TDLBJob>:= TList<TDLBJob>.Create;
  try
    for var J: TDLBJob in FJobs do
      if J.Kind <> jkRunner then Continue
      else if FOpt.Jobs > 1 then
      begin
        J.SerialWhy:= TDLBDiscover.SerialReason(J.FullPath);
        if J.SerialWhy <> '' then Ser.Add(J) else Par.Add(J);
      end
      else Par.Add(J);
    if FOpt.Jobs <= 1 then
    begin
      RunPhase(Par, 1, STYLE_SERIAL);
      Exit;
    end;
    Say('');
    Say(Format('=== --jobs %d: %d concurrent, %d quarantined serial ===', [FOpt.Jobs, Par.Count, Ser.Count]));
    for var J: TDLBJob in Ser do Say(Format('      serial: %s %s', [Pad(J.Rel, SERIAL_WIDTH), J.SerialWhy]));
    Say('');
    RunPhase(Par, FOpt.Jobs, STYLE_PARALLEL);
    RunPhase(Ser, 1, STYLE_QUARANTINE);
  finally
    Ser.Free;
    Par.Free;
  end;
end;

procedure TDLBattery.PrintLists(const pCounts: TDLBCounts);
begin
  if pCounts.Fail > 0 then
  begin
    Say('');
    Say('  FAIL:');
    for var J: TDLBJob in FJobs do
      if (J.State = 'FAIL') or (J.State = '') then Say(Format('    %s  (exit %s)', [J.Rel, J.ExitCode]));
  end;
  if Length(FReds) > 0 then
  begin
    Say('');
    Say(Format('  RED TESTS: %d, with their full text in %s', [Length(FReds), TPath.Combine(FLogDir, REDS_FILE)]));
    for var L: string in FReds do Say('    ' + L);
  end;
  if pCounts.Skip > 0 then
  begin
    Say('');
    Say('  SKIP (exit 77 -- the reason is the runner''s last SKIP: line):');
    for var J: TDLBJob in FJobs do
      if J.State = 'SKIP' then
      begin
        var Why: string:= if J.Kind = jkShard then Format('%d test(s), every one skipped: nothing was checked', [J.TestSkip]) else '';
        if (Why = '') and TFile.Exists(J.LogFile) then
          for var L: string in TFile.ReadAllLines(J.LogFile) do
            if L.StartsWith('SKIP:', True) then Why:= L;
        Say(Format('    %s  %s', [J.Rel, if Why <> '' then Why else '(no SKIP: line in the log)']));
      end;
  end;
  if pCounts.TimeOut > 0 then
  begin
    Say('');
    Say('  TIMEOUT:');
    for var J: TDLBJob in FJobs do
      if J.State = 'TIMEOUT' then Say(Format('    %s  (budget %ds)', [J.Rel, J.Budget]));
  end;
end;

function TDLBattery.Count: TDLBCounts;
begin
  Result:= Default(TDLBCounts);
  for var J: TDLBJob in FJobs do
    if J.State = 'PASS' then Inc(Result.Pass)
    else if J.State = 'SKIP' then Inc(Result.Skip)
    else if J.State = 'TIMEOUT' then Inc(Result.TimeOut)
    else
    begin
      Inc(Result.Fail);
      if J.State = '' then Inc(Result.Dropped);
    end;
end;

{ The tests of all shards, added up from the shards themselves (never from their printed lines). }
procedure TDLBattery.PrintTests;
begin
  var Pass, Fail, Skip: Integer;
  Pass:= 0;
  Fail:= 0;
  Skip:= 0;
  for var J: TDLBJob in FJobs do
  begin
    Inc(Pass, J.TestPass);
    Inc(Fail, J.TestFail);
    Inc(Skip, J.TestSkip);
  end;
  if FShardCount > 0 then Say(Format('  tests in %d shard(s): %d pass / %d skip / %d fail out of %d', [FShardCount, Pass, Skip, Fail, Pass + Skip + Fail]));
end;

function TDLBCounts.ExitCode(pGrowthOk, pIncomplete, pStrict: Boolean): Integer;  // dl:ok boolean-flag-parameter@5d50 -- REVIEWED 2026-12-24 SELFLZ26: a fact of the one caller (interactive shard, killed shard, EurekaLog, keep the exe, strict), not a mode of the code
begin
  if (Fail > 0) or (TimeOut > 0) or not pGrowthOk or (pStrict and pIncomplete) then Exit(EXIT_RED);
  Result:= if Pass > 0 then EXIT_GREEN else DLB_EXIT_SKIP;
end;

function TDLBattery.Summarize: Integer;
begin
  var N: TDLBCounts:= Count;
  if N.Dropped > 0 then
  begin
    Say(Format('  !! %d runner(s) produced NO result. This is a', [N.Dropped]));
    Say('  !! driver defect, not a test failure. Re-run with --jobs 1.');
  end;
  var Narrowed: Boolean:= (Length(FOpt.Exclude) > 0) or (Length(FOpt.Include) > 0) or (Length(FOpt.Categories) > 0) or
    (Length(FOpt.ExcludeCategories) > 0);
  Say('');
  Say('=== battery summary ===');
  Say(Format('  %d pass / %d skip / %d fail / %d timeout out of %d executed  (of %d found)',
    [N.Pass, N.Skip, N.Fail, N.TimeOut, FJobs.Count, Length(FAll)]));
  PrintTests;
  Say(Format('  counted in: %s  @ %s (%s)%s', [FRepo, if FGit.Head <> '' then FGit.Head else '(git unavailable)', FGit.Dirty,
    if Length(FUntracked) > 0 then Format('  -- INCLUDING %d UNTRACKED runner(s)', [Length(FUntracked)]) else '']));
  Say('  wall clock: ' + TDLBReport.N1(FSw.Elapsed.TotalMinutes) + ' min');
  Say(Format('  external (pwsh) processes: %d; native shards: %d', [FExternal, FShardCount]));
  Say(Format('  load: cpu %.0f %% (average of the whole run)', [Max(0.0, FLoad.RunPercent)]));
  if Narrowed then
  begin
    Say('');
    Say('  *** NARROWED RUN -- this is NOT the full battery. Do not report it as one. ***');
    if Length(FOpt.Exclude) > 0 then Say('      --exclude: ' + string.Join(', ', FOpt.Exclude));
    if Length(FOpt.Include) > 0 then Say('      --include: ' + string.Join(', ', FOpt.Include));
  end;
  PrintLists(N);
  PrintSkipReasons;
  PrintInputCategory;
  var Csv: string:= TPath.Combine(FLogDir, 'results.csv');
  TDLBReport.WriteCsv(Csv, FJobs);
  Say('');
  Say('  results: ' + Csv);
  var Grown: TArray<string>:= FGrowth.NewDirs;
  var GrowthOk: Boolean:= Length(Grown) = 0;
  Say(TDLTempGrowth.Report(Grown));
  Say(TDLBELog.Report(FELog.NewEntries));
  var Incomplete: Boolean:= (Length(FMissingInputs) > 0) or (Length(FInputSkips) > 0);
  Result:= N.ExitCode(GrowthOk, Incomplete, FOpt.StrictInputs);
  var Green: Boolean:= Result <> EXIT_RED;
  TDLBReport.WriteTsv(FJobs, IncMilliSecond(Now, -FSw.ElapsedMilliseconds), FSw.ElapsedMilliseconds, Result,
    [N.Pass, N.Fail + N.TimeOut, N.Skip]);
  var Title: string:= 'BATTERY FINISHED -- ALL GREEN';
  if not Green then Title:= 'BATTERY FINISHED -- RED'
  else if N.Pass = 0 then Title:= Format('BATTERY FINISHED -- NOTHING WAS CHECKED, %d SKIPPED', [N.Skip])
  else if Incomplete then Title:= Format('BATTERY FINISHED -- GREEN BUT INCOMPLETE: %d INPUT(S) MISSING, %d CHECK(S) SKIPPED FOR IT', [Length(FMissingInputs), Length(FInputSkips)])
  else if N.Skip > 0 then Title:= Format('BATTERY FINISHED -- GREEN, %d SKIPPED', [N.Skip]);
  TDLBReport.Banner(Title, [
    'finished  : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now),
    Format('result    : %d pass / %d skip / %d fail / %d timeout of %d executed', [N.Pass, N.Skip, N.Fail, N.TimeOut, FJobs.Count]),
    Format('inputs    : %d missing, %d check(s) skipped for a missing input', [Length(FMissingInputs), Length(FInputSkips)]),
    'wall clock: ' + TDLBReport.N1(FSw.Elapsed.TotalMinutes) + ' min',
    'results   : ' + Csv,
    if Narrowed then 'NARROWED RUN -- this is NOT the full battery.' else 'Whole tier -- no --include/--exclude narrowing.',
    'The run is over. It is safe to type the next command.']);
end;

function TDLBattery.Run: Integer;
begin
  FSw:= TStopwatch.StartNew;
  Result:= SetUpEnvironment;
  if Result >= 0 then Exit;
  Result:= Enumerate;
  if Result >= 0 then Exit;
  if not PrintHeader then Exit(EXIT_REFUSED);
  if (FPwsh = '') and not FOpt.List and (string.Join('|', FKept) <> TDLBDiscover.TesterItem(FOpt.Tester)) then
  begin
    Say('DLBattery: pwsh.exe (PowerShell 7) not found -- the selected run_*.ps1 runners need it; pass --pwsh <path>');
    Exit(EXIT_REFUSED);
  end;
  PrintSuites;
  if not FOpt.List then Prepare;
  PrintPreconditions;
  if (not FOpt.List) and not CheckInputs then Exit(EXIT_REFUSED);
  if FOpt.List then
  begin
    for var F: string in FKept do Say(F);
    Exit(EXIT_GREEN);
  end;
  FLogDir:= FOpt.LogDir;
  if FLogDir = '' then FLogDir:= TPath.Combine(TPath.GetTempPath, DLT_LOG_PREFIX + FormatDateTime('yyyymmdd-hhnnss', Now));
  FLogDir:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(FLogDir));
  TDirectory.CreateDirectory(FLogDir);
  Say('  logs: ' + FLogDir);
  Say('');
  BuildJobs;
  { H01 growth guard: snapshot now, compare at the end }
  FGrowth:= TDLTempGrowth.Create(TDLTempGrowth.DefaultRoots);
  FELog:= TDLBELog.Create(TDLBELog.DefaultRoot);
  FBeatEvery:= Max(0.0, FOpt.HeartbeatMin);
  FLastBeat:= TStopwatch.StartNew;
  TDLBReport.Banner('BATTERY STARTED', [
    'started   : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now),
    Format('runners   : %d to execute (of %d found)', [Length(FKept), Length(FAll)]),
    'mode      : ' + (if FOpt.Jobs > 1 then Format('--jobs %d (parallel + serial quarantine)', [FOpt.Jobs]) else 'serial (--jobs 1)'),
    Format('budget    : %ds per runner', [FEffective]),
    'logs      : ' + FLogDir,
    'heartbeat : ' + (if FBeatEvery > 0 then Format('every %s min while a runner blocks', [FloatToStr(FOpt.HeartbeatMin,
      TFormatSettings.Invariant)]) else 'DISABLED (--heartbeat-min 0)'),
    'Long silences are NORMAL.']);
  try
    RunJobs;
  except
    on EDLBStopped do
    begin
      { half a run has no result; the failed tests so far stand above. A folder the caller named is his }
      var Reds: string:= TPath.Combine(FLogDir, REDS_FILE);
      if FOpt.LogDir <> '' then Say('  logs of the stopped run: ' + FLogDir)
      else if TFile.Exists(Reds) and (TFile.GetSize(Reds) > 0) then
      begin
        var Kept: string:= TPath.Combine(TDLTemp.DefaultBase, Format('reds-%s-%d.txt', [FormatDateTime('yyyymmdd-hhnnss', Now), GetCurrentProcessId]));
        TFile.Copy(Reds, Kept);
        Say('  its failed tests: ' + Kept);
      end;
      if FOpt.LogDir <> '' then raise;
      if not TDLTemp.DeleteTree(FLogDir, STOP_DELETE_TRIES) then Say('  left behind: ' + FLogDir);
      raise;
    end;
  end;
  FSw.Stop;
  Result:= Summarize;
  if FOpt.LogDir = '' then
  begin
    TDLTemp.MarkKept(FLogDir, 'logs of a battery');
    Say(Format('  the logs stay %d hours: a later run deletes them (--log-dir names a folder no run deletes)', [DLT_KEPT_HOURS]));
  end;
end;

end.
