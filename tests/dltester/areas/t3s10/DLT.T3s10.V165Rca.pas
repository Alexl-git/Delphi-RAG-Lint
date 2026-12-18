unit DLT.T3s10.V165Rca;

/// <summary>Twin of run_v165_RCA.ps1 (1.65 lane RC-A, PLAN-RULES-166 section 2): the coded rules sql-add-without-clear (OFF by default) and memory-op-count-exceeds-buffer (ON) on tests\fixtures\v165\rca: each rule fires on every "// FIRE rule" line and nowhere else, follows its default in a plain lint-all, and is listed by `rules --json` as a bug-patterns warning with that default.</summary>
/// <remarks>Runner Check lines -> tests, 1:1 (ids = the runner Check names, the FIRE line id is "fires file.pas:line rule"). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3 / DLT.T3s9.Common TT9); findings are read from stdout only. The FIRE ids come from the fixture folder (a new FIRE line is a new test), the per-rule block is DLT.T3s10.Common TT10.RuleBlock. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_RCA.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165RcaTest = class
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
    procedure T1RcaCheck(const pId: string);
  end;

implementation
uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s9.Common,
  DLT.T3s10.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\rca';
  RULE_SQL = 'sql-add-without-clear';
  RULE_MEM = 'memory-op-count-exceeds-buffer';
  FMT_SILENT = '%s is silent elsewhere (the near-miss and good control cases included)';
  ID_MEM_DEFAULT = RULE_MEM + ' fires in a plain lint-all (ON by default)';
  ID_SQL_DEFAULT = RULE_SQL + ' is silent in a plain lint-all (OFF by default)';
  ID_CAT_SQL = 'rules lists ' + RULE_SQL + ' as a bug-patterns warning, default_enabled=False';
  ID_CAT_MEM = 'rules lists ' + RULE_MEM + ' as a bug-patterns warning, default_enabled=True';

procedure TDLT3s10V165RcaTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10rca');
  try
    var Src, Db, Cfg: string;
    TT9.PrepareSrc(Fx, FIXTURE_REL, Src, Db, Cfg);
    TT10.RuleBlock(Fx, FRec, Src, Db, Cfg, RULE_SQL, False, False, FMT_SILENT, 1);
    TT10.RuleBlock(Fx, FRec, Src, Db, Cfg, RULE_MEM, False, False, FMT_SILENT, 1);
    var All: TArray<string>:= TT10.PlainKeys(Fx, Db, Cfg);
    FRec.Add(ID_MEM_DEFAULT, TT10.CountRule(All, RULE_MEM) >= 1);
    FRec.Add(ID_SQL_DEFAULT, TT10.CountRule(All, RULE_SQL) = 0, '(' + IntToStr(TT10.CountRule(All, RULE_SQL)) + ' findings)');
    TT10.CatalogCheck(Fx, FRec, ID_CAT_SQL, RULE_SQL, 'bug-patterns', False);
    TT10.CatalogCheck(Fx, FRec, ID_CAT_MEM, RULE_MEM, 'bug-patterns', True);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165RcaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165RcaTest.T1RcaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  var Dir: string:= TDLPaths.Repo(FIXTURE_REL);
  Result:= TT10.RuleIds(Dir, RULE_SQL, False, FMT_SILENT) + TT10.RuleIds(Dir, RULE_MEM, False, FMT_SILENT) + [ID_MEM_DEFAULT, ID_SQL_DEFAULT, ID_CAT_SQL, ID_CAT_MEM];
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v165_RCA.ps1 was retired (1.70 TESTCONVCD).
// positive-control: memory-op-count-exceeds-buffer
// positive-control: sql-add-without-clear

initialization
  TC4Registry.Add('T1RcaCheck', Ids);  // dl:ok heavy-initialization@9ac2 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as t3s9
  TDUnitX.RegisterTestFixture(TDLT3s10V165RcaTest);

end.