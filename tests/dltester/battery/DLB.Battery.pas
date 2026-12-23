unit DLB.Battery;

/// <summary>THE battery, in Delphi: the port of tests\run_battery.ps1 (DESIGN.txt).</summary>
/// <remarks>Same denominator, same filters, same per-runner budget, same log names, same
/// results.csv, same summary and banners, same exit codes (0 green, 1 a FAIL / TIMEOUT or a TEMP
/// growth, 2 nothing selected / bad arguments / refused old engine). Every child runs in its own
/// Job Object (DLB.Spawn): a timeout kills the whole tree, and a runner's leftovers die when it
/// ends. Single-threaded scheduler: WaitForMultipleObjects in 500 ms slices.
/// Steps still run by pwsh.exe (explicit full path, never a shell association): every run_*.ps1
/// runner, tests\autotest\prepare_battery.ps1 and tests\autotest\run_battery_temp_growth_guard.ps1.</remarks>

interface

uses
  System.SysUtils,
  System.Diagnostics,
  System.Generics.Collections,
  DLB.Discover,
  DLB.Inputs,
  DLB.Tree;

type
  /// <summary>Command-line options (run_battery.ps1 parameters, DESIGN.txt section 2).</summary>
  TDLBOptions = record
    /// <summary>Repo root; '' = found above the exe.</summary>
    Repo: string;
    /// <summary>-Include patterns (already split).</summary>
    Include: TArray<string>;
    /// <summary>-Exclude patterns (already split).</summary>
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
    /// <summary>Skip tests\autotest\prepare_battery.ps1.</summary>
    SkipPrepare: Boolean;
    /// <summary>Run although a prerequisite of battery-inputs.tsv is missing (default: refuse with one list).</summary>
    AllowMissingPrereqs: Boolean;
    /// <summary>A missing optional input (checks SKIP without it) makes the run red (default: reported, exit unchanged).</summary>
    StrictInputs: Boolean;
    /// <summary>Previous-release engine; '' = resolved.</summary>
    OldExe: string;
    /// <summary>True = shard DLTester natively instead of running run_dltester.ps1.</summary>
    NativeDLTester: Boolean;
    /// <summary>DLTester shards in flight.</summary>
    ShardJobs: Integer;
    /// <summary>Per-shard cap in minutes.</summary>
    ShardTimeoutMin: Integer;
    /// <summary>Tester exe base name.</summary>
    Tester: string;
    /// <summary>Only these DLTester categories (no catch-all).</summary>
    Categories: TArray<string>;
    /// <summary>pwsh.exe; '' = found on PATH.</summary>
    Pwsh: string;
    /// <summary>The defaults of run_battery.ps1.</summary>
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
    FTesterExe: string;
    FShardCount: Integer;
    FGrowthSnap: string;
    FGrowthGuard: string;
    FInputRows: TArray<TDLBInputRow>;
    FCapsText: string;
    FMissingInputs: TArray<TDLBInputRow>;
    FInputSkips: TArray<string>;
    function SetUpEnvironment: Integer;
    procedure Enumerate;
    function PrintHeader: Boolean;
    procedure PrintSuites;
    procedure PrintPreconditions;
    function CheckInputs: Boolean;
    procedure PrintInputCategory;
    procedure AddShardJobs;
    procedure BuildJobs;
    procedure RunJobs;
    function Count: TDLBCounts;
    procedure PrintLists(const pCounts: TDLBCounts);
    function Summarize: Integer;
    procedure StartJob(pJob: TDLBJob);
    procedure ReapJob(pJob: TDLBJob; pKilled: Boolean);
    procedure ReapShard(pJob: TDLBJob);
    function Heartbeat(pCurrent: TDLBJob): Boolean;
    procedure RunPhase(pSet: TList<TDLBJob>; pConcurrency: Integer; const pStyle: string);
    function RunPwshEcho(const pScript: string; const pArgs: array of string; pEcho: Boolean; out pText: string): Integer;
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
  DLB_VERSION = '1.0';

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Math,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  System.Generics.Defaults,
  DLB.Glob,
  DLB.Spawn,
  DLB.Report;

const
  SLICE_MS = 500;
  EXIT_SKIP = 77;
  SKIP_PREFIX = 'DLT.Skip: ';  { DLT.RunLogger.DLT_SKIP_PREFIX, kept here: DLBattery does not link the tester units }
  EXIT_GREEN = 0;
  EXIT_RED = 1;
  EXIT_REFUSED = 2;
  MS_PER_SEC = 1000;
  SEC_PER_MIN = 60;
  STALE_SHOWN = 12;
  DEFAULT_TIMEOUT_SEC = 600;
  DEFAULT_HEARTBEAT_MIN = 10;
  DEFAULT_SHARD_JOBS = 4;
  DEFAULT_SHARD_TIMEOUT_MIN = 30;
  JOBS_BUDGET_FACTOR = 2;
  STYLE_SERIAL = 'serial';
  STYLE_PARALLEL = 'parallel';
  STYLE_QUARANTINE = 'quarantine';
  STYLE_SHARD = 'shard';
  DLTESTER_RUNNER = 'tests/dltester/run_dltester.ps1';
  SUITE_WIDTH = 16;
  SERIAL_WIDTH = 56;
  { the dev machines' Graphviz (run_battery.ps1 uses the same folder) }
  DEV_GRAPHVIZ = 'C:\Projects\GraphWiz';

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
  Result.Tester:= 'DLTester1';
end;

class function TDLBOptions.Parse(const pArgs: TArray<string>; out pOpts: TDLBOptions): string;
var
  I: Integer;

  function Value: string;
  begin
    if I + 1 > High(pArgs) then raise EArgumentException.CreateFmt('%s needs a value', [pArgs[I]]);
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
      else if A = '--dltester' then
      begin
        var S: string:= Value.ToLower;
        if (S <> 'native') and (S <> 'runner') then raise EArgumentException.Create('--dltester: native or runner');
        pOpts.NativeDLTester:= S = 'native';
      end
      else if A = '--shard-jobs' then pOpts.ShardJobs:= Max(1, IntValue)
      else if A = '--shard-timeout-min' then pOpts.ShardTimeoutMin:= IntValue
      else if A = '--tester' then pOpts.Tester:= Value
      else if A = '--categories' then pOpts.Categories:= SplitPatterns([Value])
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
end;

destructor TDLBattery.Destroy;
begin
  FJobs.Free;
  inherited;
end;

function TDLBattery.RunPwshEcho(const pScript: string; const pArgs: array of string; pEcho: Boolean; out pText: string): Integer;
begin
  Inc(FExternal);
  var OutFile: string:= TPath.Combine(TPath.GetTempPath, Format('dlb-pwsh-%d-%s.txt', [GetCurrentProcessId,
    TGUID.NewGuid.ToString.Substring(1, 8)]));
  var Args: TArray<string>:= ['-NoProfile', '-File', pScript];
  for var A: string in pArgs do Args:= Args + [A];
  var C: TDLBChild:= TDLBChild.Create;
  try
    C.Start(FPwsh, Args, FRepo, OutFile, OutFile + '.err');
    C.Wait(INFINITE);
    Result:= C.ExitCode;
  finally
    C.Free;
  end;
  pText:= '';
  for var F: string in [OutFile, OutFile + '.err'] do
    if TFile.Exists(F) then
    begin
      pText:= pText + TFile.ReadAllText(F, TEncoding.UTF8);
      System.SysUtils.DeleteFile(F);
    end;
  if pEcho and (Trim(pText) <> '') then TDLBReport.Say(TrimRight(pText));
end;

procedure TDLBattery.SweepRunnerTemp(pPid: Cardinal);
begin
  { Remove-RunnerTempDirs: a runner killed on timeout never reaches its finally; drop its drag-lint-*-<pid> dirs. }
  for var Root: string in [TPath.GetTempPath, GetEnvironmentVariable('LOCALAPPDATA')] do
  begin
    if (Root = '') or not TDirectory.Exists(Root) then Continue;
    for var D: string in TDirectory.GetDirectories(Root, Format('drag-lint-*-%d', [pPid])) do
      try
        TDirectory.Delete(D, True);
      except
        on E: Exception do TDLBReport.Say(Format('      (runner temp dir left behind, locked: %s -- %s)', [D, E.Message]));
      end;
  end;
end;

procedure TDLBattery.StartJob(pJob: TDLBJob);
begin
  pJob.Child:= TDLBChild.Create;
  try
    if pJob.Kind = jkRunner then
    begin
      Inc(FExternal);
      var Args: TArray<string>:= ['-NoProfile', '-NonInteractive', '-File', pJob.FullPath];
      if pJob.NeedsExe then Args:= Args + ['-Exe', TPath.Combine(FRepo, 'src\cli\Win64\Debug\drag-lint.exe')];
      { CWD = the repo root: the deliberate worst case (run_battery.ps1 explains why; do not "fix" it) }
      pJob.Child.Start(FPwsh, Args, FRepo, pJob.LogFile, pJob.LogFile + '.err');
    end
    else
    begin
      TDirectory.CreateDirectory(pJob.WorkDir);
      var ShardArgv: TArray<string>:= ['--exitbehavior:Continue', '--xml:' + pJob.XmlPath];
      ShardArgv:= ShardArgv + pJob.ShardArgs;
      pJob.Child.Start(pJob.FullPath, ShardArgv,
        pJob.WorkDir, pJob.LogFile, pJob.LogFile + '.err');
    end;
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

procedure TDLBattery.ReapShard(pJob: TDLBJob);
begin
  pJob.ShardPass:= 0;
  pJob.ShardFail:= 0;
  { DLT.RunLogger names every test that passed without checking anything on stderr (the NUnit XML shows a plain Success) }
  var Skipped: TArray<string>:= nil;
  if TFile.Exists(pJob.LogFile + '.err') then
    for var E: string in TFile.ReadAllLines(pJob.LogFile + '.err') do
      if E.StartsWith(SKIP_PREFIX) then
        Skipped:= Skipped + [E.Substring(Length(SKIP_PREFIX)).Replace(#9, '  ')];
  var Failed: TArray<string>:= nil;
  if TFile.Exists(pJob.XmlPath) then
    for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(pJob.XmlPath), '<test-case\b([^>]*)>') do
    begin
      var Attrs: string:= M.Groups[1].Value;
      var Ok: Boolean:= TRegEx.IsMatch(Attrs, '\bresult="Success"', [roIgnoreCase]) or
        TRegEx.IsMatch(Attrs, '\bsuccess="True"', [roIgnoreCase]);
      if Ok then Inc(pJob.ShardPass)
      else
      begin
        Inc(pJob.ShardFail);
        Failed:= Failed + [TRegEx.Match(Attrs, '\bname="([^"]*)"').Groups[1].Value];
      end;
    end;
  var Total: Integer:= pJob.ShardPass + pJob.ShardFail;
  Dec(pJob.ShardPass, Length(Skipped));
  var Line: string:= Format('DLTESTER %s shard=%s tests=%d pass=%d fail=%d seconds=%s skip=%d', [FOpt.Tester, pJob.ShardName,
    Total, pJob.ShardPass, pJob.ShardFail, TDLBReport.N1(pJob.Seconds), Length(Skipped)]);
  if pJob.State = 'TIMEOUT' then Exit;
  if not TFile.Exists(pJob.XmlPath) then
  begin
    TDLBReport.Say(Format('[FAIL] %s shard=%s  exit=%s, wrote no XML: its tests did not run', [FOpt.Tester, pJob.ShardName, pJob.ExitCode]));
    pJob.State:= 'FAIL';
    Exit;
  end;
  for var F: string in Failed do TDLBReport.Say(Format('[FAIL] %s  (shard %s; detail in %s)', [F, pJob.ShardName, pJob.LogFile]));
  for var S: string in Skipped do
  begin
    var Inp: string:= TDLBInputs.SkipInput(FInputRows, S);
    if Inp <> '' then FInputSkips:= FInputSkips + [Inp + ' :: ' + S];
    TDLBReport.Say('[SKIP] ' + S + (if Inp <> '' then '  <-- INPUT-MISSING: ' + Inp else ''));
  end;
  TDLBReport.Say(Line);
  TFile.AppendAllText(pJob.LogFile, Line + sLineBreak);
  if (pJob.ShardFail > 0) or (pJob.ExitCode <> '0') then pJob.State:= 'FAIL' else pJob.State:= 'PASS';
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
    else if pJob.Child.ExitCode = EXIT_SKIP then pJob.State:= 'SKIP'
    else pJob.State:= 'FAIL';
    pJob.Leftovers:= pJob.Child.ActiveProcesses;
  end;
  var Pid: Cardinal:= pJob.Child.Pid;
  FreeAndNil(pJob.Child); { job close: whatever the runner left running dies here }
  SweepRunnerTemp(Pid);
  if pJob.Kind = jkShard then ReapShard(pJob);
  Inc(FDone);
end;

function TDLBattery.Heartbeat(pCurrent: TDLBJob): Boolean;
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
  var Running: string:= '(none)';
  if (pCurrent <> nil) and (pCurrent.Child <> nil) then
    Running:= Format('%s  (%ss so far, budget %ds)', [pCurrent.Rel, FormatFloat('0', pCurrent.Child.ElapsedMs / MS_PER_SEC),
      pCurrent.Budget]);
  TDLBReport.Banner(Format('BATTERY STILL RUNNING -- heartbeat #%d', [FBeats]), [
    'elapsed   : ' + TDLBReport.N1(Elapsed / SEC_PER_MIN) + ' min',
    Format('progress  : %d of %d runners done, %d remaining', [FDone, FTotal, FTotal - FDone]),
    'running   : ' + Running,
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
      if Running.Count = 0 then Continue;
      SetLength(Handles, Running.Count);
      for var I: Integer:= 0 to Running.Count - 1 do Handles[I]:= Running[I].Child.ProcessHandle;
      WaitForMultipleObjects(Length(Handles), @Handles[0], False, SLICE_MS);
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
      if (Running.Count > 0) and Heartbeat(Running[0]) and (pStyle = STYLE_SERIAL) then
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
    TDLBReport.Say('DLBattery: no repo (tests\run_battery.ps1) above the exe; pass --repo <dir>');
    Exit(EXIT_REFUSED);
  end;
  FRepo:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(FRepo));
  FPwsh:= TDLBChild.FindOnPath(if FOpt.Pwsh <> '' then FOpt.Pwsh else 'pwsh.exe');
  if FPwsh = '' then
  begin
    TDLBReport.Say('DLBattery: pwsh.exe (PowerShell 7) not found -- the not-yet-twinned runners need it; pass --pwsh <path>');
    Exit(EXIT_REFUSED);
  end;
  { 1.67 INT: hand the dev Graphviz to the engine and its children when the caller set none (run_battery.ps1 does
    the same with the same dev folder; the engine itself looks under %ProgramFiles%) }
  if GetEnvironmentVariable('DRAGLINT_DOT') = '' then
  begin
    var Dots: TArray<string>:= [TPath.Combine(DEV_GRAPHVIZ, 'dot.exe')];
    if TDirectory.Exists(DEV_GRAPHVIZ) then
      for var D: string in TDirectory.GetDirectories(DEV_GRAPHVIZ) do Dots:= Dots + [TPath.Combine(D, 'bin\dot.exe')];
    for var D: string in Dots do
      if TFile.Exists(D) then
      begin
        SetEnv('DRAGLINT_DOT', D);
        TDLBReport.Say('NOTE: DRAGLINT_DOT unset -- using the dev Graphviz ' + D);
        Break;
      end;
  end;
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
  end;
  if (not FOpt.List) and (not FOpt.SkipPrepare) and (GetEnvironmentVariable('DRAGLINT_BATTERY_PREPARED') = '') then
  begin
    SetEnv('DRAGLINT_BATTERY_PREPARED', '1');
    var PrepText: string;
    if RunPwshEcho(TPath.Combine(FRepo, 'tests\autotest\prepare_battery.ps1'), [], True, PrepText) <> 0 then
      TDLBReport.Say('prepare_battery: some prerequisites are missing; guards that need them will fail.');
  end;
end;

procedure TDLBattery.Enumerate;
begin
  FAll:= TDLBDiscover.AllRunners(FRepo);
  var ExcludePats: TArray<string>:= ['tests/run_battery.ps1', 'tests/autotest/run_pipemod_conformance.ps1'] + FOpt.Exclude;
  FKept:= nil;
  FExcluded:= 0;
  for var F: string in FAll do
  begin
    var Rel: string:= TDLBDiscover.RelPath(FRepo, F);
    if MatchesAny(Rel, ExcludePats) then Inc(FExcluded)
    else if (Length(FOpt.Include) = 0) or MatchesAny(Rel, FOpt.Include) then FKept:= FKept + [F];
  end;
  FGit:= TDLBTree.Git(FRepo, TPath.GetTempPath);
  FUntracked:= nil;
  if Length(FGit.Tracked) = 0 then Exit;
  var Tracked: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var T: string in FGit.Tracked do Tracked.AddOrSetValue(T, True);
    for var F: string in FAll do
      if not Tracked.ContainsKey(TDLBDiscover.RelPath(FRepo, F).ToLowerInvariant) then FUntracked:= FUntracked + [F];
  finally
    Tracked.Free;
  end;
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
  Say(Format('  runners found under tests\ (run_*.ps1, recursive) : %d', [Length(FAll)]));
  Say(Format('  ... of which UNTRACKED in this tree              : %d', [Length(FUntracked)]));
  for var U: string in FUntracked do
    Say(Format('      %s  -- exists only in THIS tree; a clean checkout does not enumerate it', [TDLBDiscover.RelPath(FRepo, U)]));
  var Bats: Integer:= TDLBTree.LegacyBat(FRepo, Dark);
  Say(Format('  legacy .bat tests                                : %d (%d now driven by run_*.ps1)', [Bats, Bats - Dark]));
  Say(Format('  ... still reached by NOTHING (status unknown)    : %d', [Dark]));
  if Dark > 0 then Say('      see docs\INBOX-68-bat-tests-are-invisible-to-the-battery.md');
  Say(Format('  excluded by policy                               : %d', [FExcluded]));
  Say('      tests/run_battery.ps1  -- this driver itself -- it is named run_*.ps1 and would recurse into itself forever');
  Say('      tests/autotest/run_pipemod_conformance.ps1  -- parametrised per-kind suite: -Kind is mandatory (fake|csv|firebird|paradox|excel), run by hand or from the DLTester pipemod twin, never bare');
  for var K: string in FOpt.Exclude do Say(Format('      %s  -- (caller-supplied -Exclude)', [K]));
  if Length(FOpt.Exclude) > 0 then
  begin
    Say('  -Exclude filter                                  : ' + string.Join(', ', FOpt.Exclude));
    Say('  EXCLUSIONS APPLIED -- this is NOT the full battery.');
    Say('  Every -Exclude entry needs a stated reason in the report that quotes this run.');
  end;
  if Length(FOpt.Include) > 0 then
  begin
    Say('  -Include filter                                  : ' + string.Join(', ', FOpt.Include));
    Say('  SUBSET RUN -- this is NOT the full battery.');
  end;
  Say(Format('  runners to execute                               : %d', [Length(FKept)]));
  Say(Format('  per-runner timeout                               : %ds', [FOpt.TimeoutSec]));
  Result:= Length(FKept) > 0;
  if Result then Exit;
  Say('');
  Say('  ERROR: the filters selected ZERO runners. Refusing to report a green empty battery.');
  if Length(FOpt.Include) > 0 then Say('         -Include: ' + string.Join(' | ', FOpt.Include));
  if Length(FOpt.Exclude) > 0 then Say('         -Exclude: ' + string.Join(' | ', FOpt.Exclude));
  Say('         Patterns match the repo-relative path, e.g. tests/autodoc/run_doc_cap.ps1');
  Say('');
end;

procedure TDLBattery.PrintSuites;
begin
  var Suites: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var F: string in FKept do
    begin
      var S: string:= TDLBDiscover.SuiteOf(TDLBDiscover.RelPath(FRepo, F));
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
  var CapsFile: string:= TPath.Combine(Dir, 'shard-caps.tsv');
  if TFile.Exists(CapsFile) then FCapsText:= TFile.ReadAllText(CapsFile);
  var InFile: string:= TPath.Combine(Dir, 'battery-inputs.tsv');
  if not TFile.Exists(InFile) then
  begin
    Say('  WARNING: ' + InFile + ' not found -- prerequisites and inputs are not checked');
    Exit;
  end;
  FInputRows:= TDLBInputs.Parse(TFile.ReadAllText(InFile));
  var Runners: TArray<string>:= nil;
  for var F: string in FKept do Runners:= Runners + [TDLBDiscover.RelPath(FRepo, F)];
  TDLBInputs.ExportEnv(FInputRows, FRepo);
  FMissingInputs:= TDLBInputs.Missing(FInputRows, ikInput, FRepo, Runners);
  var Pre: TArray<TDLBInputRow>:= TDLBInputs.Missing(FInputRows, ikPrereq, FRepo, Runners);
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
  Say('      Fix: pwsh -File tests\autotest\prepare_battery.ps1   (or run without --skip-prepare), then re-run.');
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
procedure TDLBattery.AddShardJobs;
begin
  var Names: TArray<string>:= FOpt.Categories;
  var Plan: TArray<string>:= nil;
  if Length(Names) = 0 then
  begin
    var Cats: TArray<string>:= TDLBDiscover.Categories(TPath.Combine(FRepo, 'tests\dltester\areas'));
    for var C: string in Cats do Plan:= Plan + ['--include:' + C];
    Names:= Cats + ['uncategorised'];
    Plan:= Plan + ['--exclude:' + string.Join(',', Cats)];
  end
  else
    for var C: string in Names do Plan:= Plan + ['--include:' + C];
  for var I: Integer:= 0 to High(Plan) do
  begin
    var J: TDLBJob:= TDLBJob.Create;
    FJobs.Add(J);
    Inc(FShardCount);
    J.Kind:= jkShard;
    J.FullPath:= FTesterExe;
    J.ShardName:= Names[I];
    J.ShardArgs:= [Plan[I]];
    J.Rel:= Format('tests/dltester/%s.exe#%s', [FOpt.Tester, J.ShardName]);
    J.Name:= FOpt.Tester + '.exe';
    J.Budget:= TDLBInputs.ShardCapMin(FCapsText, J.ShardName, FOpt.ShardTimeoutMin) * SEC_PER_MIN;
    J.WorkDir:= TPath.Combine(FLogDir, Format('dltester\s%.2d', [I + 1]));
    J.XmlPath:= TPath.Combine(J.WorkDir, 'results.xml');
    J.LogFile:= TPath.Combine(FLogDir, TDLBReport.LogName(J.Rel));
  end;
end;

procedure TDLBattery.BuildJobs;
begin
  FEffective:= if FOpt.Jobs > 1 then FOpt.TimeoutSec * JOBS_BUDGET_FACTOR else FOpt.TimeoutSec;
  FTesterExe:= TPath.Combine(FRepo, 'tests\dltester\Win64\Debug\' + FOpt.Tester + '.exe');
  for var F: string in FKept do
  begin
    var Rel: string:= TDLBDiscover.RelPath(FRepo, F);
    if FOpt.NativeDLTester and SameText(Rel, DLTESTER_RUNNER) then
    begin
      AddShardJobs;
      Continue;
    end;
    var J: TDLBJob:= TDLBJob.Create;
    FJobs.Add(J);
    J.Kind:= jkRunner;
    J.FullPath:= F;
    J.Rel:= Rel;
    J.Name:= ExtractFileName(F);
    J.NeedsExe:= TDLBDiscover.NeedsExe(F);
    J.Budget:= Max(FEffective, TDLBDiscover.BudgetFloor(J.Name));
    J.LogFile:= TPath.Combine(FLogDir, TDLBReport.LogName(Rel));
  end;
  FTotal:= FJobs.Count;
end;

procedure TDLBattery.RunJobs;
begin
  var Shards: TList<TDLBJob>:= TList<TDLBJob>.Create;
  var Par: TList<TDLBJob>:= TList<TDLBJob>.Create;
  var Ser: TList<TDLBJob>:= TList<TDLBJob>.Create;
  try
    for var J: TDLBJob in FJobs do
      if J.Kind = jkShard then Shards.Add(J)
      else if FOpt.Jobs > 1 then
      begin
        J.SerialWhy:= TDLBDiscover.SerialReason(J.FullPath);
        if J.SerialWhy <> '' then Ser.Add(J) else Par.Add(J);
      end
      else Par.Add(J);
    if Shards.Count > 0 then
    begin
      Say('');
      Say(Format('=== %s native: %d shard(s), %d in flight, cap %d min each (replaces %s) ===',
        [FOpt.Tester, Shards.Count, FOpt.ShardJobs, FOpt.ShardTimeoutMin, DLTESTER_RUNNER]));
      if FCapsText <> '' then Say('  named slow shards run under their own cap from shard-caps.tsv (parity, t5as5, ...), never lower than the cap above');
      if not TFile.Exists(FTesterExe) then
        Say('  WARNING: ' + FTesterExe + ' not found -- every shard FAILs (run tests\dltester\build_dltester.ps1 or the prepare step)');
      RunPhase(Shards, FOpt.ShardJobs, STYLE_SHARD);
    end;
    if FOpt.Jobs <= 1 then
    begin
      RunPhase(Par, 1, STYLE_SERIAL);
      Exit;
    end;
    Say('');
    Say(Format('=== -Jobs %d: %d concurrent, %d quarantined serial ===', [FOpt.Jobs, Par.Count, Ser.Count]));
    for var J: TDLBJob in Ser do Say(Format('      serial: %s %s', [Pad(J.Rel, SERIAL_WIDTH), J.SerialWhy]));
    Say('');
    RunPhase(Par, FOpt.Jobs, STYLE_PARALLEL);
    RunPhase(Ser, 1, STYLE_QUARANTINE);
  finally
    Ser.Free;
    Par.Free;
    Shards.Free;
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
  if pCounts.Skip > 0 then
  begin
    Say('');
    Say('  SKIP (exit 77 -- the reason is the runner''s last SKIP: line):');
    for var J: TDLBJob in FJobs do
      if J.State = 'SKIP' then
      begin
        var Why: string:= '';
        if TFile.Exists(J.LogFile) then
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

function TDLBattery.Summarize: Integer;
begin
  var N: TDLBCounts:= Count;
  if N.Dropped > 0 then
  begin
    Say(Format('  !! %d runner(s) produced NO result. This is a', [N.Dropped]));
    Say('  !! driver defect, not a test failure. Re-run with --jobs 1.');
  end;
  var Narrowed: Boolean:= (Length(FOpt.Exclude) > 0) or (Length(FOpt.Include) > 0);
  Say('');
  Say('=== battery summary ===');
  Say(Format('  %d pass / %d skip / %d fail / %d timeout out of %d executed  (of %d found)',
    [N.Pass, N.Skip, N.Fail, N.TimeOut, FJobs.Count, Length(FAll)]));
  Say(Format('  counted in: %s  @ %s (%s)%s', [FRepo, if FGit.Head <> '' then FGit.Head else '(git unavailable)', FGit.Dirty,
    if Length(FUntracked) > 0 then Format('  -- INCLUDING %d UNTRACKED runner(s)', [Length(FUntracked)]) else '']));
  Say('  wall clock: ' + TDLBReport.N1(FSw.Elapsed.TotalMinutes) + ' min');
  Say(Format('  external (pwsh) processes: %d (runners + prepare + growth guard); native shards: %d', [FExternal, FShardCount]));
  if Narrowed then
  begin
    Say('');
    Say('  *** NARROWED RUN -- this is NOT the full battery. Do not report it as one. ***');
    if Length(FOpt.Exclude) > 0 then Say('      -Exclude: ' + string.Join(', ', FOpt.Exclude));
    if Length(FOpt.Include) > 0 then Say('      -Include: ' + string.Join(', ', FOpt.Include));
  end;
  PrintLists(N);
  PrintInputCategory;
  var Csv: string:= TPath.Combine(FLogDir, 'results.csv');
  TDLBReport.WriteCsv(Csv, FJobs);
  Say('');
  Say('  results: ' + Csv);
  var GrowthText: string;
  var GrowthOk: Boolean:= RunPwshEcho(FGrowthGuard, ['-Compare', FGrowthSnap], False, GrowthText) = 0;
  Say(TrimRight(GrowthText));
  System.SysUtils.DeleteFile(FGrowthSnap);
  var Incomplete: Boolean:= (Length(FMissingInputs) > 0) or (Length(FInputSkips) > 0);
  var Green: Boolean:= (N.Fail = 0) and (N.TimeOut = 0) and GrowthOk and not (FOpt.StrictInputs and Incomplete);
  Result:= if Green then EXIT_GREEN else EXIT_RED;
  TDLBReport.WriteTsv(FJobs, IncMilliSecond(Now, -FSw.ElapsedMilliseconds), FSw.ElapsedMilliseconds, Result,
    [N.Pass, N.Fail + N.TimeOut, N.Skip]);
  var Title: string:= 'BATTERY FINISHED -- ALL GREEN';
  if not Green then Title:= 'BATTERY FINISHED -- RED'
  else if Incomplete then Title:= Format('BATTERY FINISHED -- GREEN BUT INCOMPLETE: %d INPUT(S) MISSING, %d CHECK(S) SKIPPED FOR IT', [Length(FMissingInputs), Length(FInputSkips)])
  else if N.Skip > 0 then Title:= Format('BATTERY FINISHED -- GREEN, %d SKIPPED', [N.Skip]);
  TDLBReport.Banner(Title, [
    'finished  : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now),
    Format('result    : %d pass / %d skip / %d fail / %d timeout of %d executed', [N.Pass, N.Skip, N.Fail, N.TimeOut, FJobs.Count]),
    Format('inputs    : %d missing, %d check(s) skipped for a missing input', [Length(FMissingInputs), Length(FInputSkips)]),
    'wall clock: ' + TDLBReport.N1(FSw.Elapsed.TotalMinutes) + ' min',
    'results   : ' + Csv,
    if Narrowed then 'NARROWED RUN -- this is NOT the full battery.' else 'Full battery -- no -Include/-Exclude narrowing.',
    'The run is over. It is safe to type the next command.']);
end;

function TDLBattery.Run: Integer;
begin
  FSw:= TStopwatch.StartNew;
  Result:= SetUpEnvironment;
  if Result >= 0 then Exit;
  Enumerate;
  if not PrintHeader then Exit(EXIT_REFUSED);
  PrintSuites;
  PrintPreconditions;
  if (not FOpt.List) and not CheckInputs then Exit(EXIT_REFUSED);
  if FOpt.List then
  begin
    for var F: string in FKept do Say(TDLBDiscover.RelPath(FRepo, F));
    Exit(EXIT_GREEN);
  end;
  FLogDir:= FOpt.LogDir;
  if FLogDir = '' then FLogDir:= TPath.Combine(TPath.GetTempPath, 'draglint_battery_' + FormatDateTime('yyyymmdd-hhnnss', Now));
  FLogDir:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(FLogDir));
  TDirectory.CreateDirectory(FLogDir);
  Say('  logs: ' + FLogDir);
  Say('');
  BuildJobs;
  { H01 growth guard: snapshot now, compare at the end }
  FGrowthSnap:= TPath.Combine(TPath.GetTempPath, Format('battery-growth-%d.txt', [GetCurrentProcessId]));
  FGrowthGuard:= TPath.Combine(FRepo, 'tests\autotest\run_battery_temp_growth_guard.ps1');
  var GrowthText: string;
  RunPwshEcho(FGrowthGuard, ['-Snapshot', FGrowthSnap], False, GrowthText);
  FBeatEvery:= Max(0.0, FOpt.HeartbeatMin);
  FLastBeat:= TStopwatch.StartNew;
  TDLBReport.Banner('BATTERY STARTED', [
    'started   : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now),
    Format('runners   : %d to execute (of %d found)', [Length(FKept), Length(FAll)]),
    'mode      : ' + (if FOpt.Jobs > 1 then Format('-Jobs %d (parallel + serial quarantine)', [FOpt.Jobs]) else 'serial (-Jobs 1)'),
    Format('budget    : %ds per runner', [FEffective]),
    'logs      : ' + FLogDir,
    'heartbeat : ' + (if FBeatEvery > 0 then Format('every %s min while a runner blocks', [FloatToStr(FOpt.HeartbeatMin,
      TFormatSettings.Invariant)]) else 'DISABLED (-HeartbeatMin 0)'),
    'A full battery takes roughly half an hour. Long silences are NORMAL.']);
  RunJobs;
  FSw.Stop;
  Result:= Summarize;
end;

end.
