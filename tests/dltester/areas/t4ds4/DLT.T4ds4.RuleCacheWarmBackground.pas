unit DLT.T4ds4.RuleCacheWarmBackground;

/// <summary>Twin of run_rule_cache_warm_background.ps1: PARTIAL: the SYNCHRONOUS arms of the rule-cache warm modes of `index`: default warms in the run (nothing in the background), --rule-cache-warm off says so and starts nothing, wait warms in the run, a value that is not a mode exits 2 naming the modes, `warm-rule-cache --db` by hand warms (exit 0) and without --db exits 2, DRAGLINT_RULE_CACHE_WARM=Background still loses to --rule-cache-warm off, DRAGLINT_RULE_CACHE_WARM=later exits 2 naming the variable.</summary>
/// <remarks>11 of the runner 21 checks -> 11 tests, 1:1 (ids = the runner Check names). NOT twinned (PARTIAL, listed in TWINNED.txt): B1-B3, B11 first half, B13 (a detached background warm outlives the spawned call and the test job), B9 / B10 / B14 (stand-in watcher processes killed by the warm). DRAGLINT_RULE_CACHE_DIR is set in the process for the spawned calls and restored in a finally; the cache folder is inside the scratch folder. Category t4ds4. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rule_cache_warm_background.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4RuleCacheWarmBackgroundTest = class
  strict private
    FRec: TC4Rec;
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
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..10] of string = (
    'SANITY: library fixture indexed',
    'SANITY: project fixture indexed',
    'B0 default: warmed in the run, nothing in the background',
    'B4 --rule-cache-warm off: says it did not warm, starts nothing',
    'B4 ... and no cache entry appears',
    'B5 --rule-cache-warm wait: warmed in the run',
    'B6 --rule-cache-warm later: exit 2, naming the modes',
    'B7 warm-rule-cache --db: exit 0, warmed',
    'B8 warm-rule-cache without --db: exit 2',
    'B11 ... and --rule-cache-warm off still wins over it',
    'B12 DRAGLINT_RULE_CACHE_WARM=later: exit 2, naming the variable');
  ENV_DIR = 'DRAGLINT_RULE_CACHE_DIR';
  ENV_CACHE = 'DRAGLINT_RULE_CACHE';
  ENV_WARM = 'DRAGLINT_RULE_CACHE_WARM';
  UNIT_A = 'unit uCycA;'#10'interface'#10'uses'#10'  uCycB;'#10'function FromA: Integer;'#10'implementation'#10'function FromA: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10'end.'#10;
  UNIT_B = 'unit uCycB;'#10'interface'#10'uses'#10'  uCycA;'#10'function FromB: Integer;'#10'implementation'#10'function FromB: Integer;'#10'begin'#10'  Result:= FromA;'#10'end;'#10'end.'#10;
  PROG = 'program Proj;'#10'uses'#10'  uCycA, uCycB;'#10'begin'#10'end.'#10;
  UNIT_LIB = 'unit uLibOnly;'#10'interface'#10'function LibFn: Integer;'#10'implementation'#10'function LibFn: Integer;'#10'begin'#10'  Result:= 7;'#10'end;'#10'end.'#10;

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

procedure TDLT4ds4RuleCacheWarmBackgroundTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4cachewarm');
  var OldDir: string:= EnvGet(ENV_DIR);
  var OldCache: string:= EnvGet(ENV_CACHE);
  var OldWarm: string:= EnvGet(ENV_WARM);
  try
    var Cache: string:= Fx.P('cache');
    TDirectory.CreateDirectory(Cache);
    EnvSet(ENV_DIR, Cache);
    EnvSet(ENV_CACHE, '');
    EnvSet(ENV_WARM, '');
    TT4s4.Put(Fx.P('proj\uCycA.pas'), UNIT_A);
    TT4s4.Put(Fx.P('proj\uCycB.pas'), UNIT_B);
    TT4s4.Put(Fx.P('proj\Proj.dpr'), PROG);
    TT4s4.Put(Fx.P('lib\uLibOnly.pas'), UNIT_LIB);
    var Lib: string:= Fx.P('lib.sqlite');
    var IdxL: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    FRec.Add(IDS[0], IdxL.ExitCode = 0, IdxL.Both);
    var Db: string:= Fx.P('proj.sqlite');
    var Dpr: string:= Fx.P('proj\Proj.dpr');
    // B0: the default warms in the run
    var R0: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib]);
    FRec.Add(IDS[1], R0.ExitCode = 0, R0.Both);
    FRec.Add(IDS[2], TT4s4.Rx(R0.Both, 'rule-cache: warmed \d+ finding') and not TT4s4.Rx(R0.Both, 'warming in the background') and (CacheCount(Cache) = 1), CacheLines(R0.Both));
    // B4: off
    for var F: string in TDirectory.GetFiles(Cache) do
      TFile.Delete(F);
    var R4: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib, '--rule-cache-warm', 'off']);
    FRec.Add(IDS[3], (R4.ExitCode = 0) and TT4s4.Rx(R4.Both, 'rule-cache: not warmed \(--rule-cache-warm off\)') and not TT4s4.Rx(R4.Both, 'warming in the background'), CacheLines(R4.Both));
    FRec.Add(IDS[4], CacheCount(Cache) = 0, 'cache files: ' + IntToStr(CacheCount(Cache)));
    // B5: wait
    var R5: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib, '--rule-cache-warm', 'wait']);
    FRec.Add(IDS[5], (R5.ExitCode = 0) and TT4s4.Rx(R5.Both, 'rule-cache: warmed \d+ finding') and (CacheCount(Cache) = 1), CacheLines(R5.Both));
    // B6: a value that is not a mode
    var R6: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib, '--rule-cache-warm', 'later']);
    FRec.Add(IDS[6], (R6.ExitCode = 2) and TT4s4.Rx(R6.Both, 'background, wait or off'), R6.Both);
    // B7 / B8: the verb by hand
    for var F: string in TDirectory.GetFiles(Cache) do
      TFile.Delete(F);
    var R7: TDLProcResult:= TT3.Go(Fx, ['warm-rule-cache', '--db', Db, '--library-db', Lib]);
    FRec.Add(IDS[7], (R7.ExitCode = 0) and TT4s4.Rx(R7.Both, 'rule-cache: warmed \d+ finding') and (CacheCount(Cache) = 1), R7.Both);
    var R8: TDLProcResult:= TT3.Go(Fx, ['warm-rule-cache']);
    FRec.Add(IDS[8], R8.ExitCode = 2, R8.Both);
    // B11 second half: the variable sets the default, the flag still wins
    EnvSet(ENV_WARM, 'Background');
    var R11: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib, '--rule-cache-warm', 'off']);
    FRec.Add(IDS[9], (R11.ExitCode = 0) and TT4s4.Rx(R11.Both, 'rule-cache: not warmed') and not TT4s4.Rx(R11.Both, 'warming in the background'), CacheLines(R11.Both));
    // B12: the variable with another value
    EnvSet(ENV_WARM, 'later');
    var R12: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib]);
    FRec.Add(IDS[10], (R12.ExitCode = 2) and TT4s4.Rx(R12.Both, 'DRAGLINT_RULE_CACHE_WARM takes background, wait or off'), R12.Both);
  finally
    EnvSet(ENV_DIR, OldDir);
    EnvSet(ENV_CACHE, OldCache);
    EnvSet(ENV_WARM, OldWarm);
    Fx.Free;
  end;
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
