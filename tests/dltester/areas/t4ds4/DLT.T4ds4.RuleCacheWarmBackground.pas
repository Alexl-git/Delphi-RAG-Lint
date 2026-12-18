unit DLT.T4ds4.RuleCacheWarmBackground;

/// <summary>Twin of run_rule_cache_warm_background.ps1: the rule-cache warm modes of `index`: default warms in the run (nothing in the background), --rule-cache-warm off says so and starts nothing, wait warms in the run, a value that is not a mode exits 2 naming the modes, `warm-rule-cache --db` by hand warms (exit 0) and without --db exits 2, DRAGLINT_RULE_CACHE_WARM=Background still loses to --rule-cache-warm off, DRAGLINT_RULE_CACHE_WARM=later exits 2 naming the variable; the DETACHED background warm (--rule-cache-warm background, the variable) writes the cache entry after the call returned and the next lint is a HIT; a new warm stops the previous warm of the same database (also started by the 8.3 short path) and never another program under the recorded pid; index --all --jobs 2 hands the mode to the section child.</summary>
/// <remarks>21 of 21 runner checks -> 21 tests, 1:1 (ids = the runner Check names; B14 records a pass with a SKIP detail when the volume has no 8.3 name, the runner prints [SKIP] there). The detached warms outlive the spawned call, so those calls go through DLT.Detached (no kill-on-close job); every detached pid and every stand-in process is tracked and KillAll ends it by PID and verifies it is gone in a finally. DRAGLINT_RULE_CACHE_DIR is set in the process for the spawned calls and restored in a finally; the cache folder is inside the scratch folder. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>The scratch paths and the engine of one run.</summary>
  TWarmCtx = record
    Fx   : TC4Fx;
    Exe  : string;
    Cache: string;
    Lib  : string;
    Db   : string;
    Dpr  : string;
    /// <summary>Runs the engine in the scratch folder WITHOUT a kill-on-close job, so a detached warm it starts outlives the call.</summary>
    /// <param name="pArgs">The engine arguments.</param>
    /// <returns>Exit code and output.</returns>
    function Spawned(const pArgs: array of string): TDLProcResult;
    /// <summary>The pid marker a warm leaves beside the database.</summary>
    /// <returns>The marker path.</returns>
    function Marker: string;
  end;

  /// <summary>run_rule_cache_warm_background.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4RuleCacheWarmBackgroundTest = class
  strict private
    FRec: TC4Rec;
    procedure RunBackground(const pCtx: TWarmCtx);
    procedure RunWatchers(const pCtx: TWarmCtx);
    procedure RunShortPath(const pCtx: TWarmCtx);
    procedure RunEnvAndManifest(const pCtx: TWarmCtx);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1WarmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Diagnostics,
  Winapi.Windows,
  DLT.Paths,
  DLT.Detached,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..20] of string = (
    'SANITY: library fixture indexed',
    'SANITY: project fixture indexed',
    'B0 default: warmed in the run, nothing in the background',
    'B1 --rule-cache-warm background: says it is warming in the background, with a pid',
    'B2 the background warm wrote the cache entry and exited',
    'B3 the next lint is a HIT',
    'B4 --rule-cache-warm off: says it did not warm, starts nothing',
    'B4 ... and no cache entry appears',
    'B5 --rule-cache-warm wait: warmed in the run',
    'B6 --rule-cache-warm later: exit 2, naming the modes',
    'B7 warm-rule-cache --db: exit 0, warmed',
    'B8 warm-rule-cache without --db: exit 2',
    'B9 the previous warm of the same database (same engine image) is stopped',
    'B9 ... and the marker is gone once the warm finished',
    'B10 a process of another program under the recorded pid is left running',
    'B11 DRAGLINT_RULE_CACHE_WARM=Background: the run warms in the background',
    'B11 ... and --rule-cache-warm off still wins over it',
    'B12 DRAGLINT_RULE_CACHE_WARM=later: exit 2, naming the variable',
    'B13 control: index --all --jobs 1 --rule-cache-warm background warms in the background',
    'B13 index --all --jobs 2 --rule-cache-warm background: the section child warms in the background too',
    'B14 a warm started by the 8.3 short path stops the previous warm (long-path image)');
  ENV_DIR = 'DRAGLINT_RULE_CACHE_DIR';
  ENV_CACHE = 'DRAGLINT_RULE_CACHE';
  ENV_WARM = 'DRAGLINT_RULE_CACHE_WARM';
  ENV_PROFILE = 'DRAGLINT_PROFILE';
  WARM_WAIT_MS = 120000;  { the runner's 120 s deadline for a background warm to end }
  WARM_POLL_MS = 250;  { the runner's poll while it waits for the cache entry }
  FOREIGN_SETTLE_MS = 1000;  { the runner's Start-Sleep 1: the foreign process is up }
  WATCHER_SETTLE_MS = 2000;  { the runner's Start-Sleep 2: the stand-in watcher is up }
  UNIT_A = 'unit uCycA;'#10'interface'#10'uses'#10'  uCycB;'#10'function FromA: Integer;'#10'implementation'#10'function FromA: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10'end.'#10;
  UNIT_B = 'unit uCycB;'#10'interface'#10'uses'#10'  uCycA;'#10'function FromB: Integer;'#10'implementation'#10'function FromB: Integer;'#10'begin'#10'  Result:= FromA;'#10'end;'#10'end.'#10;
  PROG = 'program Proj;'#10'uses'#10'  uCycA, uCycB;'#10'begin'#10'end.'#10;
  UNIT_LIB = 'unit uLibOnly;'#10'interface'#10'function LibFn: Integer;'#10'implementation'#10'function LibFn: Integer;'#10'begin'#10'  Result:= 7;'#10'end;'#10'end.'#10;
  MANIFEST = '{'#10'  "indexes": {'#10'    "outDir": "out",'#10'    "sections": ['#10'      { "name": "WarmSection", "db": "warm.sqlite", "include": ["proj\\Proj.dpr"] }'#10'    ]'#10'  }'#10'}'#10;

/// <summary>Reads an environment variable; the empty text when unset.</summary>
function EnvGet(const pName: string): string;
begin
  Result:= GetEnvironmentVariable(pName);
end;

/// <summary>Sets (or, for the empty text, removes) an environment variable of this process.</summary>
procedure EnvSet(const pName, pValue: string);
begin
  SetEnvironmentVariable(PChar(pName), (if pValue = '' then nil else PChar(pValue)));
end;

/// <summary>The lines of a text holding "rule-cache", joined, for a failure message.</summary>
function CacheLines(const pText: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if L.Contains('rule-cache') then
      Result:= Result + L.TrimRight + ' | ';
end;

/// <summary>Number of rules-*.json files in the cache folder.</summary>
function CacheCount(const pDir: string): Integer;
begin
  Result:= (if TDirectory.Exists(pDir) then Length(TDirectory.GetFiles(pDir, 'rules-*.json')) else 0);
end;

/// <summary>Deletes every file in the cache folder.</summary>
procedure CacheClear(const pDir: string);
begin
  for var F: string in TDirectory.GetFiles(pDir) do
    TFile.Delete(F);
end;

/// <summary>The pid a run reported with "rule-cache: warming in the background (pid N)", tracked for cleanup.</summary>
/// <returns>The pid; 0 when the output has no such line.</returns>
function BackgroundPid(const pText: string): Cardinal;
begin
  var M: TMatch:= TRegEx.Match(pText, 'rule-cache: warming in the background \(pid (\d+)\)');
  Result:= (if M.Success then Cardinal(StrToIntDef(M.Groups[1].Value, 0)) else 0);
  TDLDetached.Track(Result);
end;

/// <summary>Waits for a background warm named in a run's output to end (the runner's WaitWarm).</summary>
procedure WaitWarm(const pText: string);
begin
  var P: Cardinal:= BackgroundPid(pText);
  if P > 0 then TDLDetached.WaitGone(P, WARM_WAIT_MS);
end;

function TWarmCtx.Spawned(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLDetached.RunOutliving(Exe, pArgs, Fx.Work);
end;

function TWarmCtx.Marker: string;
begin
  Result:= Db + '.rule-cache-warm.pid';
end;

/// <summary>The cache state a `lint` reports with DRAGLINT_PROFILE=1 (the runner's CacheState).</summary>
function LintHits(const pCtx: TWarmCtx): Boolean;
begin
  EnvSet(ENV_PROFILE, '1');
  try
    var R: TDLProcResult:= TDLProcess.Run(pCtx.Exe, ['lint', pCtx.Fx.P('proj\uCycA.pas'), '--db', pCtx.Db, '--library-db', pCtx.Lib,
      '--rules-dir', TDLPaths.Repo('rules'), '--json'], pCtx.Fx.Work);
    Result:= TT4s4.Rx(R.Both, 'rule-cache: hit');
  finally
    EnvSet(ENV_PROFILE, '');
  end;
end;

/// <summary>Starts a stand-in for a running warm: the same engine image, alive until stopped (`index --watch` loops).</summary>
function StartWatcher(const pCtx: TWarmCtx): Cardinal;
begin
  Result:= TDLDetached.Spawn(pCtx.Exe, ['index', pCtx.Fx.P('lib'), '--db', pCtx.Fx.P('watch.sqlite'), '--watch', '--interval', '60']);
  Sleep(WATCHER_SETTLE_MS);
  TFile.WriteAllText(pCtx.Marker, IntToStr(Result), TEncoding.ASCII);
end;

procedure TDLT4ds4RuleCacheWarmBackgroundTest.RunBackground(const pCtx: TWarmCtx);
begin
  // B1..B3: background on request
  CacheClear(pCtx.Cache);
  var R1: TDLProcResult:= pCtx.Spawned(['index', '--project', pCtx.Dpr, '--db', pCtx.Db, '--library-db', pCtx.Lib, '--rule-cache-warm', 'background']);
  var WarmPid: Cardinal:= BackgroundPid(R1.Both);
  FRec.Add(IDS[3], WarmPid > 0, CacheLines(R1.Both));
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while (Sw.ElapsedMilliseconds < WARM_WAIT_MS) and ((CacheCount(pCtx.Cache) = 0) or ((WarmPid > 0) and TDLDetached.IsAlive(WarmPid))) do
    Sleep(WARM_POLL_MS);
  FRec.Add(IDS[4], (CacheCount(pCtx.Cache) = 1) and not ((WarmPid > 0) and TDLDetached.IsAlive(WarmPid)), 'cache files: ' + IntToStr(CacheCount(pCtx.Cache)));
  FRec.Add(IDS[5], LintHits(pCtx), 'the lint after the background warm is not a rule-cache hit');
end;

procedure TDLT4ds4RuleCacheWarmBackgroundTest.RunWatchers(const pCtx: TWarmCtx);
begin
  // B9: the previous warm of the same database (same engine image) is stopped
  var Stale: Cardinal:= StartWatcher(pCtx);
  pCtx.Spawned(['warm-rule-cache', '--detached', '--db', pCtx.Db, '--library-db', pCtx.Lib]);
  FRec.Add(IDS[12], not TDLDetached.IsAlive(Stale), 'pid ' + IntToStr(Stale) + ' still running');
  FRec.Add(IDS[13], not TFile.Exists(pCtx.Marker), 'marker ' + pCtx.Marker);
  // B10: a process of another program under the recorded pid is left running
  var Foreign: Cardinal:= TDLDetached.Spawn('ping.exe', ['-n', '60', 'localhost']);
  Sleep(FOREIGN_SETTLE_MS);
  TFile.WriteAllText(pCtx.Marker, IntToStr(Foreign), TEncoding.ASCII);
  pCtx.Spawned(['warm-rule-cache', '--detached', '--db', pCtx.Db, '--library-db', pCtx.Lib]);
  FRec.Add(IDS[14], TDLDetached.IsAlive(Foreign), 'pid ' + IntToStr(Foreign) + ' was stopped');
end;

procedure TDLT4ds4RuleCacheWarmBackgroundTest.RunShortPath(const pCtx: TWarmCtx);
begin
  // B14: the same engine started under another SPELLING is still the same image
  var Short: string:= StringOfChar(' ', MAX_PATH);
  SetLength(Short, GetShortPathName(PChar(pCtx.Exe), PChar(Short), MAX_PATH));
  if (Short = '') or SameText(Short, pCtx.Exe) then
  begin
    FRec.Add(IDS[20], True, 'SKIP: no 8.3 short name for the engine path on this volume');
    Exit;
  end;
  var Stale: Cardinal:= StartWatcher(pCtx);
  TDLDetached.RunOutliving(Short, ['warm-rule-cache', '--detached', '--db', pCtx.Db, '--library-db', pCtx.Lib], pCtx.Fx.Work);
  FRec.Add(IDS[20], not TDLDetached.IsAlive(Stale), 'pid ' + IntToStr(Stale) + ' still running; short=' + Short);
end;

procedure TDLT4ds4RuleCacheWarmBackgroundTest.RunEnvAndManifest(const pCtx: TWarmCtx);
begin
  // B11: the variable sets the default, the flag still wins
  EnvSet(ENV_WARM, 'Background');
  var R11: TDLProcResult:= pCtx.Spawned(['index', '--project', pCtx.Dpr, '--db', pCtx.Db, '--library-db', pCtx.Lib]);
  FRec.Add(IDS[15], (R11.ExitCode = 0) and (BackgroundPid(R11.Both) > 0), CacheLines(R11.Both));
  WaitWarm(R11.Both);
  var R11b: TDLProcResult:= pCtx.Spawned(['index', '--project', pCtx.Dpr, '--db', pCtx.Db, '--library-db', pCtx.Lib, '--rule-cache-warm', 'off']);
  FRec.Add(IDS[16], (R11b.ExitCode = 0) and TT4s4.Rx(R11b.Both, 'rule-cache: not warmed') and not TT4s4.Rx(R11b.Both, 'warming in the background'), CacheLines(R11b.Both));
  // B12: the variable with another value
  EnvSet(ENV_WARM, 'later');
  var R12: TDLProcResult:= pCtx.Spawned(['index', '--project', pCtx.Dpr, '--db', pCtx.Db, '--library-db', pCtx.Lib]);
  FRec.Add(IDS[17], (R12.ExitCode = 2) and TT4s4.Rx(R12.Both, 'DRAGLINT_RULE_CACHE_WARM takes background, wait or off'), R12.Both);
  EnvSet(ENV_WARM, '');
  // B13: index --all --jobs N hands the mode to each section's child; --jobs 1 is the positive control
  var Cfg: string:= pCtx.Fx.P('manifest.drag-lint.json');
  TT4s4.Put(Cfg, MANIFEST);
  var R13a: TDLProcResult:= pCtx.Spawned(['index', '--all', '--config', Cfg, '--only', 'WarmSection', '--jobs', '1', '--rule-cache-warm', 'background']);
  FRec.Add(IDS[18], (R13a.ExitCode = 0) and TT4s4.Rx(R13a.Both, 'warming in the background \(pid \d+\)') and not TT4s4.Rx(R13a.Both, 'rule-cache: warmed \d+ finding'), CacheLines(R13a.Both));
  WaitWarm(R13a.Both);
  var R13: TDLProcResult:= pCtx.Spawned(['index', '--all', '--config', Cfg, '--only', 'WarmSection', '--jobs', '2', '--rule-cache-warm', 'background']);
  FRec.Add(IDS[19], (R13.ExitCode = 0) and TT4s4.Rx(R13.Both, 'warming in the background \(pid \d+\)') and not TT4s4.Rx(R13.Both, 'rule-cache: warmed \d+ finding'), CacheLines(R13.Both));
  WaitWarm(R13.Both);
end;

procedure TDLT4ds4RuleCacheWarmBackgroundTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4cachewarm');
  var OldDir: string:= EnvGet(ENV_DIR);
  var OldCache: string:= EnvGet(ENV_CACHE);
  var OldWarm: string:= EnvGet(ENV_WARM);
  var Survivors: Integer:= 0;
  try
    var Ctx: TWarmCtx;
    Ctx.Fx:= Fx;
    Ctx.Exe:= TT3.Exe;
    Ctx.Cache:= Fx.P('cache');
    Ctx.Lib:= Fx.P('lib.sqlite');
    Ctx.Db:= Fx.P('proj.sqlite');
    Ctx.Dpr:= Fx.P('proj\Proj.dpr');
    TDirectory.CreateDirectory(Ctx.Cache);
    EnvSet(ENV_DIR, Ctx.Cache);
    EnvSet(ENV_CACHE, '');
    EnvSet(ENV_WARM, '');
    TT4s4.Put(Fx.P('proj\uCycA.pas'), UNIT_A);
    TT4s4.Put(Fx.P('proj\uCycB.pas'), UNIT_B);
    TT4s4.Put(Ctx.Dpr, PROG);
    TT4s4.Put(Fx.P('lib\uLibOnly.pas'), UNIT_LIB);
    var IdxL: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Ctx.Lib]);
    FRec.Add(IDS[0], IdxL.ExitCode = 0, IdxL.Both);
    // B0: the default warms in the run
    var R0: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Ctx.Dpr, '--db', Ctx.Db, '--library-db', Ctx.Lib]);
    FRec.Add(IDS[1], R0.ExitCode = 0, R0.Both);
    FRec.Add(IDS[2], TT4s4.Rx(R0.Both, 'rule-cache: warmed \d+ finding') and not TT4s4.Rx(R0.Both, 'warming in the background') and (CacheCount(Ctx.Cache) = 1), CacheLines(R0.Both));
    RunBackground(Ctx);
    // B4: off
    CacheClear(Ctx.Cache);
    var R4: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Ctx.Dpr, '--db', Ctx.Db, '--library-db', Ctx.Lib, '--rule-cache-warm', 'off']);
    FRec.Add(IDS[6], (R4.ExitCode = 0) and TT4s4.Rx(R4.Both, 'rule-cache: not warmed \(--rule-cache-warm off\)') and not TT4s4.Rx(R4.Both, 'warming in the background'), CacheLines(R4.Both));
    Sleep(WATCHER_SETTLE_MS);  // the runner waits 2 s before it asserts that nothing appears
    FRec.Add(IDS[7], CacheCount(Ctx.Cache) = 0, 'cache files: ' + IntToStr(CacheCount(Ctx.Cache)));
    // B5: wait
    var R5: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Ctx.Dpr, '--db', Ctx.Db, '--library-db', Ctx.Lib, '--rule-cache-warm', 'wait']);
    FRec.Add(IDS[8], (R5.ExitCode = 0) and TT4s4.Rx(R5.Both, 'rule-cache: warmed \d+ finding') and (CacheCount(Ctx.Cache) = 1), CacheLines(R5.Both));
    // B6: a value that is not a mode
    var R6: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Ctx.Dpr, '--db', Ctx.Db, '--library-db', Ctx.Lib, '--rule-cache-warm', 'later']);
    FRec.Add(IDS[9], (R6.ExitCode = 2) and TT4s4.Rx(R6.Both, 'background, wait or off'), R6.Both);
    // B7 / B8: the verb by hand
    CacheClear(Ctx.Cache);
    var R7: TDLProcResult:= TT3.Go(Fx, ['warm-rule-cache', '--db', Ctx.Db, '--library-db', Ctx.Lib]);
    FRec.Add(IDS[10], (R7.ExitCode = 0) and TT4s4.Rx(R7.Both, 'rule-cache: warmed \d+ finding') and (CacheCount(Ctx.Cache) = 1), R7.Both);
    var R8: TDLProcResult:= TT3.Go(Fx, ['warm-rule-cache']);
    FRec.Add(IDS[11], R8.ExitCode = 2, R8.Both);
    RunWatchers(Ctx);
    RunEnvAndManifest(Ctx);
    RunShortPath(Ctx);
  finally
    EnvSet(ENV_DIR, OldDir);
    EnvSet(ENV_CACHE, OldCache);
    EnvSet(ENV_WARM, OldWarm);
    Survivors:= TDLDetached.KillAll;
    Fx.Free;
  end;
  if Survivors > 0 then
    raise EInvalidOpException.CreateFmt('%d detached process(es) of the rule-cache warm twin survived KillAll', [Survivors]);
end;
procedure TDLT4ds4RuleCacheWarmBackgroundTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4RuleCacheWarmBackgroundTest.T1WarmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WarmCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4RuleCacheWarmBackgroundTest);

end.
