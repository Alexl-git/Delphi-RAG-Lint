unit DLB.Cli;

/// <summary>The command line of DLBattery.exe: which verb runs, and the options of every verb but the battery itself.</summary>
/// <remarks>Exit code 2 for an unknown option, printed with the usage text. Stateless.</remarks>

interface

uses
  DLB.Tester;

type
  /// <summary>Verb dispatch.</summary>
  TDLBCli = class
  public
    /// <summary>Runs what the arguments ask for.</summary>
    /// <param name="pArgs">Arguments without the exe; a first one that is no verb belongs to the battery.</param>
    /// <returns>The process exit code.</returns>
    class function Main(const pArgs: TArray<string>): Integer; static;
    /// <summary>Parses the options of the run verb.</summary>
    /// <param name="pArgs">Arguments after the verb.</param>
    /// <param name="pOpt">Out: the options, Repo filled in only when given.</param>
    /// <exception cref="EArgumentException">An unknown option, or a value is missing or wrong.</exception>
    class procedure ParseRun(const pArgs: TArray<string>; out pOpt: TDLBTestOptions); static;
    /// <summary>The help text.</summary>
    /// <returns>Several lines.</returns>
    class function Usage: string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Math,
  DLB.Battery,
  DLB.Build,
  DLB.Engine,
  DLB.Glob,
  DLB.Parity,
  DLB.Prepare,
  DLB.Report,
  DLB.SelfCheck,
  DLB.Spawn,
  DLB.Stop,
  DLB.Tiers,
  DLB.Tree,
  DLT.UnitLists;

const
  EXIT_USAGE = 2;

type
  { Walks over option names and their values. }
  TArgs = record
    Items: TArray<string>;
    At: Integer;
    Name: string;
    constructor Create(const pItems: TArray<string>);
    function Next: Boolean;
    function Value: string;
    function IntValue: Integer;
    function FloatValue: Double;
    procedure Unknown;
  end;

constructor TArgs.Create(const pItems: TArray<string>);
begin
  Items:= pItems;
  At:= -1;
  Name:= '';
end;

function TArgs.Next: Boolean;
begin
  Inc(At);
  Result:= At <= High(Items);
  if Result then Name:= Items[At].ToLower;
end;

function TArgs.Value: string;
begin
  if (At >= High(Items)) or Items[At + 1].StartsWith('--') then raise EArgumentException.Create(Name + ' needs a value');
  Inc(At);
  Result:= Items[At];
end;

function TArgs.IntValue: Integer;
begin
  var S: string:= Value;
  if not TryStrToInt(S, Result) then raise EArgumentException.CreateFmt('%s: not a number: %s', [Name, S]);
end;

function TArgs.FloatValue: Double;
begin
  var S: string:= Value;
  if not TryStrToFloat(S, Result, TFormatSettings.Invariant) then raise EArgumentException.CreateFmt('%s: not a number: %s', [Name, S]);
end;

procedure TArgs.Unknown;
begin
  raise EArgumentException.Create('unknown argument: ' + Name);
end;

{ The repo root: --repo, else the checkout this exe lies in. }
function RepoOf(const pGiven: string): string;
begin
  Result:= if pGiven <> '' then pGiven else TDLBTree.FindRepo(ExtractFilePath(ParamStr(0)));
  if Result = '' then raise EArgumentException.Create('no repo (tests\dltester\battery\DLBattery.dpr) above the exe; pass --repo <dir>');
  Result:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(Result));
end;

{ An exe older than its sources tests with yesterday's rules; say so, the bootstrap rebuilds it in seconds. }
procedure WarnWhenStale(const pRepo: string);
begin
  var Dir: string:= TPath.Combine(pRepo, 'tests\dltester\battery');
  if not SameText(TPath.GetFullPath(ParamStr(0)), TPath.Combine(Dir, 'Win64\Debug\DLBattery.exe')) then Exit;
  for var F: string in TDirectory.GetFiles(Dir, '*.pas') do
    if TFile.GetLastWriteTimeUtc(F) > TFile.GetLastWriteTimeUtc(ParamStr(0)) then
    begin
      TDLBReport.Say(Format('WARNING: DLBattery.exe is older than %s; rebuild it: %s\build_dlbattery.bat', [ExtractFileName(F), Dir]));
      Exit;
    end;
end;

class procedure TDLBCli.ParseRun(const pArgs: TArray<string>; out pOpt: TDLBTestOptions);
begin
  pOpt:= TDLBTestOptions.Defaults('');
  var A: TArgs:= TArgs.Create(pArgs);
  while A.Next do
    if A.Name = '--repo' then pOpt.Repo:= A.Value
    else if A.Name = '--tester' then pOpt.Tester:= A.Value
    else if A.Name = '--include' then pOpt.Include:= pOpt.Include + SplitPatterns([A.Value])
    else if A.Name = '--run' then pOpt.Run:= pOpt.Run + (if pOpt.Run = '' then '' else ',') + A.Value
    else if A.Name = '--exe' then pOpt.Exe:= A.Value
    else if A.Name = '--no-build' then pOpt.NoBuild:= True
    else if A.Name = '--skip-prepare' then pOpt.SkipPrepare:= True
    else if A.Name = '--timeout-min' then pOpt.TimeoutMin:= A.IntValue
    else if A.Name = '--shard-jobs' then pOpt.ShardJobs:= A.IntValue
    else if A.Name = '--workers' then pOpt.Workers:= Max(1, A.IntValue)
    else if A.Name = '--categories' then pOpt.Categories:= SplitPatterns([A.Value])
    else if A.Name = '--exclude-categories' then pOpt.ExcludeCategories:= SplitPatterns([A.Value])
    else if A.Name = '--own-station' then pOpt.OwnStation:= SplitPatterns([A.Value])
    else if A.Name = '--quiet' then pOpt.Quiet:= True
    else if A.Name = '--update-checks' then pOpt.UpdateChecks:= True
    else if A.Name = '--checks-dir' then pOpt.ChecksDir:= A.Value
    else if A.Name = '--plan-file' then pOpt.PlanFile:= A.Value
    else if A.Name = '--plan-only' then pOpt.PlanOnly:= True
    else if A.Name = '--reds-file' then pOpt.RedsFile:= TPath.GetFullPath(A.Value)
    else if A.Name = '--engine-mode' then
    begin
      pOpt.EngineMode:= A.Value.ToLower;
      if not MatchStr(pOpt.EngineMode, ['exe', 'inproc']) then raise EArgumentException.Create('--engine-mode: exe or inproc');
    end
    else A.Unknown;
end;

function RunTests(const pArgs: TArray<string>): Integer;
var
  O: TDLBTestOptions;
begin
  TDLBCli.ParseRun(pArgs, O);
  O.Repo:= RepoOf(O.Repo);
  WarnWhenStale(O.Repo);
  var R: TDLBTesterRun:= TDLBTesterRun.Create(O);
  try
    Result:= R.Main;
  finally
    R.Free;
  end;
end;

function Build(const pArgs: TArray<string>): Integer;
begin
  var O: TDLBBuildOptions:= TDLBBuildOptions.Defaults('');
  var A: TArgs:= TArgs.Create(pArgs);
  while A.Next do
    if A.Name = '--repo' then O.Repo:= A.Value
    else if A.Name = '--tester' then O.Tester:= A.Value
    else if A.Name = '--rebuild' then O.Rebuild:= True
    else if A.Name = '--no-eurekalog' then O.NoEurekaLog:= True
    else if A.Name = '--eurekalog-dir' then O.EurekaLogDir:= A.Value
    else A.Unknown;
  O.Repo:= RepoOf(O.Repo);
  Result:= TDLBBuild.Build(O);
end;

function Prepare(const pArgs: TArray<string>): Integer;
begin
  var O: TDLBPrepareOptions:= Default(TDLBPrepareOptions);
  var A: TArgs:= TArgs.Create(pArgs);
  while A.Next do
    if A.Name = '--repo' then O.Repo:= A.Value
    else if A.Name = '--exe' then O.Exe:= A.Value
    else if A.Name = '--force' then O.Force:= True
    else if A.Name = '--skip-self-index' then O.SkipSelfIndex:= True
    else if A.Name = '--keep-deployed-exe' then O.KeepDeployedExe:= True
    else if A.Name = '--only' then O.Only:= SplitPatterns([A.Value])
    else A.Unknown;
  O.Repo:= RepoOf(O.Repo);
  var P: TDLBPrepare:= TDLBPrepare.Create(O);
  try
    Result:= P.Run;
  finally
    P.Free;
  end;
end;

function Tiers(const pArgs: TArray<string>): Integer;
begin
  var O: TDLBTierOptions:= TDLBTierOptions.Defaults;
  var A: TArgs:= TArgs.Create(pArgs);
  while A.Next do
    if A.Name = '--repo' then O.Repo:= A.Value
    else if A.Name = '--timings' then O.Timings:= O.Timings + SplitPatterns([A.Value])
    else if A.Name = '--slow-sec' then O.SlowSec:= A.FloatValue
    else if A.Name = '--lintall-sec' then O.LintAllSec:= A.FloatValue
    else if A.Name = '--add-missing' then O.AddMissing:= True
    else if A.Name = '--manifest' then O.Manifest:= A.Value
    else if A.Name = '--overrides' then O.Overrides:= A.Value
    else A.Unknown;
  O.Repo:= RepoOf(O.Repo);
  Result:= TDLBTiers.Generate(O);
end;

{ is-current: 0 when this exe was built from the sources of the checkout, else 1; --stamp is for build_dlbattery.bat. }
function IsCurrent(const pArgs: TArray<string>): Integer;
begin
  var Repo: string:= '';
  var Started: string:= '';
  var A: TArgs:= TArgs.Create(pArgs);
  while A.Next do
    if A.Name = '--repo' then Repo:= A.Value
    else if A.Name = '--stamp' then Started:= A.Value
    else A.Unknown;
  var Dir: string:= TPath.Combine(RepoOf(Repo), 'tests\dltester\battery');
  if Started = '' then Exit(if TDLBSelfCheck.IsCurrent(Dir) then 0 else 1);
  if not TDLBSelfCheck.Stamp(Dir, Started) then TDLBReport.Say('NOTE: a source changed during the build; the next call builds again');
  Result:= 0;
end;

function GenDproj(const pArgs: TArray<string>): Integer;
begin
  var Repo: string:= '';
  var A: TArgs:= TArgs.Create(pArgs);
  while A.Next do
    if A.Name = '--repo' then Repo:= A.Value else A.Unknown;
  Result:= TDLBBuild.GenDproj(RepoOf(Repo));
end;

{ unit-lists: what the guard of area v280testprojects reports; --apply writes the entries. }
function UnitLists(const pArgs: TArray<string>): Integer;
begin
  var Repo: string:= '';
  var Write_: Boolean:= False;
  var A: TArgs:= TArgs.Create(pArgs);
  while A.Next do
    if A.Name = '--repo' then Repo:= A.Value
    else if A.Name = '--apply' then Write_:= True
    else A.Unknown;
  Repo:= RepoOf(Repo);
  var Args: TArray<string>:= ['ls-files'];
  for var Spec: string in DL_UNITS_SPECS do Args:= Args + [Spec];
  var Files: TArray<string>:= TDLBTree.Capture('git.exe', Args, Repo, TPath.GetTempPath);
  if Length(Files) = 0 then
  begin
    TDLBReport.Say('DLBattery: git ls-files found nothing in ' + Repo);
    Exit(EXIT_USAGE);
  end;
  if Write_ then
  begin
    var Failed: TArray<string>;
    TDLBReport.Say(Format('unit-lists: %d entries written', [TDLUnitLists.Apply(Repo, Files, Failed)]));
    for var Line: string in Failed do TDLBReport.Say('unit-lists: NOT written: ' + Line);
  end;
  var Left: TArray<TULFinding>:= TDLUnitLists.Open(Repo, Files);
  for var F: TULFinding in Left do TDLBReport.Say(F.&Program + #9 + F.Where + #9 + F.UnitFile);
  TDLBReport.Say(Format('unit-lists: %d units used but not listed', [Length(Left)]));
  Result:= if Length(Left) = 0 then 0 else 1;
end;

{ stop: ends the runs of a checkout, or the one of --pid. }
function Stop(const pArgs: TArray<string>): Integer;
begin
  var Repo: string:= '';
  var Pid: Integer:= 0;
  var Grace: Integer:= DLB_STOP_GRACE_SEC;
  var List: Boolean:= False;
  var A: TArgs:= TArgs.Create(pArgs);
  while A.Next do
    if A.Name = '--repo' then Repo:= A.Value  // dl:ok string-if-chain -- REVIEWED 2026-12-28 TESTS312: the shape of every verb in this unit
    else if A.Name = '--pid' then Pid:= A.IntValue
    else if A.Name = '--grace-sec' then Grace:= Max(0, A.IntValue)
    else if A.Name = '--list' then List:= True
    else A.Unknown;
  Result:= TDLBStop.StopRuns(if List or (Pid <> 0) then '' else RepoOf(Repo), Cardinal(Pid), Grace, List);
end;

{ The checkout a run works for; '' when it cannot be known, the verb itself will say so. }
function RepoForStop(const pArgs: TArray<string>): string;
begin
  var Given: string:= '';
  for var I: Integer:= 0 to High(pArgs) - 1 do
    if SameText(pArgs[I], '--repo') then Given:= pArgs[I + 1];
  try
    Result:= RepoOf(Given);
  except
    on EArgumentException do Result:= '';
  end;
end;

function Battery(const pArgs: TArray<string>): Integer;
var
  O: TDLBOptions;
begin
  var Err: string:= TDLBOptions.Parse(pArgs, O);
  if Err <> '' then raise EArgumentException.Create(Err);
  O.Repo:= RepoOf(O.Repo);
  WarnWhenStale(O.Repo);
  var B: TDLBattery:= TDLBattery.Create(O);
  try
    Result:= B.Run;
  finally
    B.Free;
  end;
end;

class function TDLBCli.Usage: string;
begin
  Result:= string.Join(sLineBreak, [
    'usage: DLBattery.exe [battery options]     run the battery: the run_*.ps1 runners and every DLTester shard',
    '         [--tier release|weekly|all] [--include a,b] [--exclude c] [--skip-verified <file>] [--list] [--jobs N] [--timeout-sec N]',
    '         [--heartbeat-min M] [--log-dir <dir>] [--skip-prepare] [--allow-missing-prereqs] [--strict-inputs] [--old-exe <exe>] [--pwsh <exe>]',
    '         [--tester DLTester1] [--no-build] [--shard-jobs N] [--workers N] [--shard-timeout-min M] [--categories a,b] [--exclude-categories a,b] [--own-station a,b|all|none]',
    '       DLBattery.exe run       run DLTester only: all shards, or one process with --include / --run',
    '         [--include a,b] [--run <unit.class.test>] [--exe <drag-lint.exe>] [--engine-mode exe|inproc] [--no-build] [--plan-only] [--quiet]',
    '         [--categories a,b] [--exclude-categories a,b] [--own-station a,b|all|none] [--shard-jobs N] [--workers N] [--timeout-min M] [--tester DLTester1]',
    '         [--skip-prepare]  with --categories, --include or --run: do not build the helper programs these tests start and that are missing',
    '         [--update-checks]  write tests\dltester\checks\<category>.txt, the names whose loss makes a run red',
    '         [--reds-file FILE]  the failed tests only, with their full text; without it a red run names the file it wrote below TEMP',
    '         [--checks-dir DIR]  the lists are in DIR   [--plan-file FILE]  which category runs in parts or alone (battery\shard-plan.tsv)',
    '       DLBattery.exe build     build DLTester and stage it as an engine home',
    '         [--tester DLTester1] [--rebuild] [--no-eurekalog] [--eurekalog-dir <dir>]',
    '       DLBattery.exe stop      end the runs of this checkout with their testers and engines; no process and no temp folder is left',
    '         [--pid N]  one run, of whatever checkout   [--grace-sec N]  time a tester gets to end its test (20)   [--list]  name all runs, stop none',
    '       DLBattery.exe prepare   make the untracked artifacts the battery needs',
    '         [--exe <drag-lint.exe>] [--force] [--skip-self-index] [--keep-deployed-exe] [--only <step or file>,..: a wrong one lists them]',
    '       DLBattery.exe tiers     write tests\battery-tiers.tsv',
    '         [--add-missing] [--timings <results.csv>] [--slow-sec N] [--lintall-sec N] [--manifest <tsv>] [--overrides <tsv>]',
    '       DLBattery.exe gen-dproj rewrite the search path of DLTester1.dproj (index only)',
    '       DLBattery.exe unit-lists  repository units a program uses and does not list (area v280testprojects)',
    '         [--apply]  write the entries into the .dpr / .dpk / .dproj files',
    '       DLBattery.exe is-current  exit 0 when this exe was built from the sources beside it, 1 when not (tests\battery.bat asks this)',
    '       DLBattery.exe --harvest-labels [--log-dir <dir>]... [--out <dir>]',
    '       DLBattery.exe --match-parity <area> [--labels <dir>] [--out <dir>]',
    '       every verb takes --repo <dir>; the default is the checkout the exe lies in',
    'exit: 0 green, 1 red, 2 bad arguments / refused / a shard died, 4 stopped, 5 a name (test, category, area, runner) matches nothing,',
    '      77 nothing passed: every test or runner was skipped,',
    '      3 (--harvest-labels) no usable seed logs']);
end;

class function TDLBCli.Main(const pArgs: TArray<string>): Integer;
type
  TVerb = reference to function(const pArgs: TArray<string>): Integer;
var
  Verb: TVerb;
begin
  TDLBEngine.NoErrorPopup; { every verb starts children, and they inherit it }
  if TDLBParityCli.Wants(pArgs) then Exit(TDLBParityCli.Main(pArgs));
  var First: string:= if Length(pArgs) > 0 then pArgs[0].ToLower else '';
  if MatchStr(First, ['--help', '-h', '/?', 'help']) then
  begin
    TDLBReport.Say(Usage);
    Exit(0);
  end;
  var Rest: TArray<string>:= Copy(pArgs, 1);
  var Stoppable: Boolean:= not MatchStr(First, ['stop', 'is-current']);
  if First = 'run' then Verb:= RunTests
  else if First = 'stop' then Verb:= Stop
  else if First = 'build' then Verb:= Build
  else if First = 'prepare' then Verb:= Prepare
  else if First = 'tiers' then Verb:= Tiers
  else if First = 'gen-dproj' then Verb:= GenDproj
  else if First = 'unit-lists' then Verb:= UnitLists
  else if First = 'is-current' then Verb:= IsCurrent
  else
  begin
    Verb:= Battery;
    Rest:= pArgs;
  end;
  if Stoppable then TDLBStop.Listen(RepoForStop(pArgs), string.Join(' ', pArgs));
  try
    Result:= Verb(Rest);
  except
    on E: EDLBStopped do Result:= DLB_EXIT_STOPPED;
    on E: EArgumentException do
    begin
      TDLBReport.Say('DLBattery: ' + E.Message);
      TDLBReport.Say(Usage);
      Result:= EXIT_USAGE;
    end;
  end;
  if Stoppable then Result:= TDLBStop.Finish(Result);
end;

end.