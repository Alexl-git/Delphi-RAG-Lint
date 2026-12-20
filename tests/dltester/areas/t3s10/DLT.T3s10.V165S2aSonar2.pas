unit DLT.T3s10.V165S2aSonar2;

/// <summary>Twin of run_v165_S2a_sonar2.ps1 (1.65 lane S2a): the Sonar parity rules secret-literal-value (ON by default) and catch-all-not-handled (OFF by default) on tests\fixtures\v165\sonar2: each rule fires on every "// FIRE rule" line (Sonar2Pos.pas), stays silent elsewhere (Sonar2Neg.pas control cases included), follows its default in a plain lint-all and is listed by `rules --json` as a warning (secret-literal-value security, catch-all-not-handled bug-patterns).</summary>
/// <remarks>Runner Check lines -> tests, 1:1 (ids = the runner Check names, the FIRE line id is "fires file.pas:line rule"). The runner calls its own header run_v164_S1_sonar.ps1; the twin is of run_v165_S2a_sonar2.ps1. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3 / DLT.T3s9.Common TT9); findings are read from stdout only. The FIRE ids come from the fixture folder (a new FIRE line is a new test), the per-rule block is DLT.T3s10.Common TT10.RuleBlock. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_S2a_sonar2.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165S2aSonar2Test = class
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
    procedure T1S2aCheck(const pId: string);
  end;

implementation
uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s9.Common,
  DLT.T3s10.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\sonar2';
  RULE_SECRET = 'secret-literal-value';  // dl:ok hardcoded-credential@1352 -- REVIEWED 2026-12-06 DTEST3: the const is a rule id (secret-literal-value), not a credential
  RULE_CATCH = 'catch-all-not-handled';
  FMT_SILENT = '%s is silent elsewhere (Sonar2Neg control cases included)';
  ID_SECRET_DEFAULT = RULE_SECRET + ' fires in a plain lint-all (ON by default)';
  ID_CATCH_DEFAULT = RULE_CATCH + ' is silent in a plain lint-all (OFF by default)';
  ID_CAT_SECRET = 'rules lists ' + RULE_SECRET + ' as a security warning, default enabled = True';
  ID_CAT_CATCH = 'rules lists ' + RULE_CATCH + ' as a bug-patterns warning, default enabled = False';

procedure TDLT3s10V165S2aSonar2Test.SetupFixture;  // dl:ok duplicate-code@c5ee -- REVIEWED 2026-12-06 DTEST3: two runners of the same FIRE-rule family (RCA, S2a) with different rule ids, defaults and catalogue wording; one shared routine would need a dozen parameters and hide which runner check each line twins
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10s2a');
  try
    var Src, Db, Cfg: string;
    TT9.PrepareSrc(Fx, FIXTURE_REL, Src, Db, Cfg);
    TT10.RuleBlock(Fx, FRec, Src, Db, Cfg, RULE_SECRET, False, False, FMT_SILENT, 1);
    TT10.RuleBlock(Fx, FRec, Src, Db, Cfg, RULE_CATCH, False, False, FMT_SILENT, 1);
    var All: TArray<string>:= TT10.PlainKeys(Fx, Db, Cfg);
    FRec.Add(ID_SECRET_DEFAULT, TT10.CountRule(All, RULE_SECRET) >= 1);
    FRec.Add(ID_CATCH_DEFAULT, TT10.CountRule(All, RULE_CATCH) = 0, '(' + IntToStr(TT10.CountRule(All, RULE_CATCH)) + ' findings)');
    TT10.CatalogCheck(Fx, FRec, ID_CAT_SECRET, RULE_SECRET, 'security', True);
    TT10.CatalogCheck(Fx, FRec, ID_CAT_CATCH, RULE_CATCH, 'bug-patterns', False);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165S2aSonar2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165S2aSonar2Test.T1S2aCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  var Dir: string:= TDLPaths.Repo(FIXTURE_REL);
  Result:= TT10.RuleIds(Dir, RULE_SECRET, False, FMT_SILENT) + TT10.RuleIds(Dir, RULE_CATCH, False, FMT_SILENT) +
    [ID_SECRET_DEFAULT, ID_CATCH_DEFAULT, ID_CAT_SECRET, ID_CAT_CATCH];
end;

// positive-control: secret-literal-value
// positive-control: catch-all-not-handled

initialization
  TC4Registry.Add('T1S2aCheck', Ids);  // dl:ok heavy-initialization@d2b2 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as t3s9
  TDUnitX.RegisterTestFixture(TDLT3s10V165S2aSonar2Test);

end.