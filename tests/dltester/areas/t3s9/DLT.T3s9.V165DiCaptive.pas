unit DLT.T3s9.V165DiCaptive;

/// <summary>Twin of run_v165_di_captive.ps1 (1.65 lane D3a, PLAN-RULES-165 B8): the project-wide Spring4D rule di-captive-dependency on tests\fixtures\v165\di-captive\main: a singleton registration whose implementation receives a transient or per-thread interface is reported on its "// FIRE di-captive-dependency" lines, nowhere else; it reports in a plain lint-all (ON by default); no 1.64 DI rule reports on a FIRE line; `rules --json` lists it as a dependency-injection warning, ON.</summary>
/// <remarks>The runner's Check lines -> tests, 1:1 (ids = the runner's Check names, a "main " prefix on the per-line "fires" ids); the FIRE ids come from the fixture folder. The per-case block is DLT.T3s9.Common TT9.FireCase (this runner has no "FAILED to index" check). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go); findings are read from stdout only. Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_di_captive.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165DiCaptiveTest = class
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
    procedure T1DiCaptiveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s9.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\di-captive';
  CASE_NAME = 'main';
  RULE_ID = 'di-captive-dependency';
  MIN_FIRE = 5;
  ID_CONTROLS = RULE_ID + ' has firing controls (positive control)';
  ID_CATALOG = 'rules lists ' + RULE_ID + ' (dependency-injection, warning, ON)';

function Cfg: TFireCfg;
begin
  Result.FmtSilent:= '%0:s %1:s silent elsewhere (%2:d FIRE line(s))';
  Result.FmtPlain:= '%0:s plain lint-all (ON by default) reports exactly the FIRE lines';
  Result.FmtOverlap:= '%0:s no 1.64 DI rule reports on a FIRE line (overlap)';
  Result.FailedIndexCheck:= False;
  Result.Older:= ['di-resolve-unregistered', 'di-duplicate-registration', 'di-registration-unreachable', 'di-impl-not-implementing',
    'di-resolve-in-loop', 'di-service-locator', 'di-registration-error-swallowed'];
end;

procedure TDLT3s9V165DiCaptiveTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9dicap');
  try
    Fx.Put('cfg.json', '{}');
    Fx.CopyFixture(FIXTURE_REL + '\' + CASE_NAME, CASE_NAME);
    TT9.FireCase(Fx, FRec, CASE_NAME, Fx.P(CASE_NAME), Fx.P(CASE_NAME + '.sqlite'), Fx.P('cfg.json'), [RULE_ID], Cfg);
    var N: Integer:= Length(TT9.Fire(TDLPaths.Repo(FIXTURE_REL), RULE_ID, True, True));
    FRec.Add(ID_CONTROLS, N >= MIN_FIRE, Format('(%d)', [N]));
    var Cnt: Integer;
    var Cat, Sev, Raw: string;
    var En: Boolean;
    TT9.RuleRow(Fx, RULE_ID, Cnt, Cat, Sev, En, Raw);
    FRec.Add(ID_CATALOG, (Cnt = 1) and (Cat = 'dependency-injection') and (Sev = 'warning') and En, Raw);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165DiCaptiveTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165DiCaptiveTest.T1DiCaptiveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  Result:= TT9.FireIds(CASE_NAME, TDLPaths.Repo(FIXTURE_REL + '\' + CASE_NAME), [RULE_ID], Cfg) + [ID_CONTROLS, ID_CATALOG];
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v165_di_captive.ps1 was retired (1.70 TESTCONVCD).
// positive-control: di-captive-dependency

initialization
  TC4Registry.Add('T1DiCaptiveCheck', Ids);  // dl:ok heavy-initialization@2022 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan or one text file, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as StoreTests in t3s8
  TDUnitX.RegisterTestFixture(TDLT3s9V165DiCaptiveTest);

end.
