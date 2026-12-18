unit DLT.T3s10.V165Rcb;

/// <summary>Twin of run_v165_RCB.ps1 (1.65 lane RC-B, PLAN-RULES-166 section 3): the thread rules thread-configured-after-start (ON), thread-start-in-constructor (ON) and waitfor-synchronize-deadlock (OFF, lint-all only) on tests\fixtures\v165\rcb (Thr.dpr and Deadlock\DlApp.dpr): each rule fires on every "// FIRE rule" line (named with --rule and --enable), stays silent elsewhere, follows its default in a plain lint-all, stays silent against an index that does not know the units, and is listed by `rules --json` as a bug-patterns warning with its default.</summary>
/// <remarks>Runner Check lines -> tests, 1:1 (ids = the runner Check names, the FIRE line id is "fires file.pas:line rule"); the FIRE scan recurses into Deadlock. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3 / DLT.T3s9.Common TT9); findings are read from stdout only. The FIRE ids come from the fixture folder (a new FIRE line is a new test), the per-rule block is DLT.T3s10.Common TT10.RuleBlock. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_RCB.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165RcbTest = class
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
    procedure T1RcbCheck(const pId: string);
  end;

implementation
uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s9.Common,
  DLT.T3s10.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\rcb';
  RULES: array[0..2] of string = ('thread-configured-after-start', 'thread-start-in-constructor', 'waitfor-synchronize-deadlock');
  ON_BY_DEFAULT: array[0..2] of Boolean = (True, True, False);
  NO_ANCESTRY_UNITS: array[0..1] of string = ('ThrCfg.pas', 'ThrCtor.pas');
  FMT_SILENT = '%s is silent elsewhere (the near-miss and good control cases included)';

function IdDefault(pIndex: Integer): string;
begin
  Result:= (if ON_BY_DEFAULT[pIndex] then RULES[pIndex] + ' fires in a plain lint-all (ON by default)' else RULES[pIndex] + ' is silent in a plain lint-all (OFF by default)');
end;

function IdCatalog(pIndex: Integer): string;
begin
  Result:= 'rules lists ' + RULES[pIndex] + ' as a bug-patterns warning, default_enabled=' + (if ON_BY_DEFAULT[pIndex] then 'True' else 'False');
end;

function IdNoAncestry(pIndex: Integer): string;
begin
  Result:= RULES[pIndex] + ' is silent when the index does not know the classes';
end;

procedure TDLT3s10V165RcbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10rcb');
  try
    var Src, Db, Cfg: string;
    TT9.PrepareSrc(Fx, FIXTURE_REL, Src, Db, Cfg);
    TDirectory.CreateDirectory(Fx.P('empty'));
    var EmptyDb: string:= Fx.P('e.sqlite');
    TT3.Go(Fx, ['index', Fx.P('empty'), '--db', EmptyDb]);
    for var I: Integer:= 0 to High(RULES) do
      TT10.RuleBlock(Fx, FRec, Src, Db, Cfg, RULES[I], True, True, FMT_SILENT, 1);
    var All: TArray<string>:= TT10.PlainKeys(Fx, Db, Cfg);
    for var I: Integer:= 0 to High(RULES) do
    begin
      var N: Integer:= TT10.CountRule(All, RULES[I]);
      if ON_BY_DEFAULT[I] then
        FRec.Add(IdDefault(I), N >= 1)
      else
        FRec.Add(IdDefault(I), N = 0, '(' + IntToStr(N) + ' findings)');
    end;
    for var I: Integer:= 0 to 1 do
    begin
      var Got: TArray<string>:= nil;
      for var U: string in NO_ANCESTRY_UNITS do
        Got:= Got + TT9.Keys(TT3.Finds(Fx, ['lint', TPath.Combine(Src, U), '--db', EmptyDb, '--config', Cfg, '--rule', RULES[I], '--enable', RULES[I]]));
      FRec.Add(IdNoAncestry(I), TT10.CountRule(Got, RULES[I]) = 0, string.Join(', ', Got));
    end;
    for var I: Integer:= 0 to High(RULES) do
      TT10.CatalogCheck(Fx, FRec, IdCatalog(I), RULES[I], 'bug-patterns', ON_BY_DEFAULT[I]);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165RcbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165RcbTest.T1RcbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  var Dir: string:= TDLPaths.Repo(FIXTURE_REL);
  Result:= nil;
  for var R: string in RULES do
    Result:= Result + TT10.RuleIds(Dir, R, True, FMT_SILENT);
  for var I: Integer:= 0 to High(RULES) do
    Result:= Result + [IdDefault(I)];
  for var I: Integer:= 0 to 1 do
    Result:= Result + [IdNoAncestry(I)];
  for var I: Integer:= 0 to High(RULES) do
    Result:= Result + [IdCatalog(I)];
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v165_RCB.ps1 was retired (1.70 TESTCONVCD).
// positive-control: thread-configured-after-start
// positive-control: thread-start-in-constructor
// positive-control: waitfor-synchronize-deadlock

initialization
  TC4Registry.Add('T1RcbCheck', Ids);  // dl:ok heavy-initialization@c4ec -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as t3s9
  TDUnitX.RegisterTestFixture(TDLT3s10V165RcbTest);

end.