unit DLT.T3s10.V165Rcc;

/// <summary>Twin of run_v165_RCC.ps1 (1.65 lane RC-C, PLAN-RULES-166 section 4): the rule assign-override-unsafe-cast (ON by default) on tests\fixtures\v165\rcc: it fires on every "// FIRE rule" line (a FIRE on a method header is the (b) form), stays silent elsewhere, fires in a plain lint-all, and is listed by `rules --json` as a bug-patterns warning with default_enabled=true.</summary>
/// <remarks>Runner Check lines -> tests, 1:1 (ids = the runner Check names, the FIRE line id is "fires file.pas:line rule"). The runner header names screen-cursor-not-restored too; its $Rules list holds only assign-override-unsafe-cast. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3 / DLT.T3s9.Common TT9); findings are read from stdout only. The FIRE ids come from the fixture folder (a new FIRE line is a new test), the per-rule block is DLT.T3s10.Common TT10.RuleBlock. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_RCC.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165RccTest = class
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
    procedure T1RccCheck(const pId: string);
  end;

implementation
uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s9.Common,
  DLT.T3s10.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\rcc';
  RULE_ID = 'assign-override-unsafe-cast';
  FMT_SILENT = '%s is silent elsewhere (the near-miss and good control cases included)';
  ID_DEFAULT = RULE_ID + ' fires in a plain lint-all (ON by default)';
  ID_CATALOG = 'rules lists ' + RULE_ID + ' as a bug-patterns warning, default_enabled=True';

procedure TDLT3s10V165RccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10rcc');
  try
    var Src, Db, Cfg: string;
    TT9.PrepareSrc(Fx, FIXTURE_REL, Src, Db, Cfg);
    TT10.RuleBlock(Fx, FRec, Src, Db, Cfg, RULE_ID, False, False, FMT_SILENT, 1);
    FRec.Add(ID_DEFAULT, TT10.CountRule(TT10.PlainKeys(Fx, Db, Cfg), RULE_ID) >= 1);
    TT10.CatalogCheck(Fx, FRec, ID_CATALOG, RULE_ID, 'bug-patterns', True);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165RccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165RccTest.T1RccCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  Result:= TT10.RuleIds(TDLPaths.Repo(FIXTURE_REL), RULE_ID, False, FMT_SILENT) + [ID_DEFAULT, ID_CATALOG];
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v165_RCC.ps1 was retired (1.70 TESTCONVCD).
// positive-control: assign-override-unsafe-cast

initialization
  TC4Registry.Add('T1RccCheck', Ids);  // dl:ok heavy-initialization@2967 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as t3s9
  TDUnitX.RegisterTestFixture(TDLT3s10V165RccTest);

end.