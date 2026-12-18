unit DLT.T3s9.V165D3bDiExt;

/// <summary>Twin of run_v165_D3b_di_ext.ps1 (1.65 lane D3b, PLAN-RULES-165 B9, B10, B11): the Spring4D rules di-resolve-in-hot-handler, di-register-after-build and di-build-missing on the five fixture folders of tests\fixtures\v165\di-ext (hot, build, nobuild, buildunit, noreg). A line that must report carries "// FIRE rule"; every other line, of every rule, must stay silent; each rule reports exactly its FIRE lines in a plain lint-all (ON by default); no earlier DI rule reports on a FIRE line; the catalogue lists the three rules.</summary>
/// <remarks>The runner's Check lines -> tests, 1:1 (ids = the runner's Check names, a "case " prefix on the per-line "fires" ids so equal file names of two cases cannot collide); the FIRE ids come from the fixture folders, so a new FIRE line is a new test. The per-case block is DLT.T3s9.Common TT9.FireCase. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go); findings are read from stdout only. Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_D3b_di_ext.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165D3bDiExtTest = class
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
    procedure T1DiExtCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s9.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\di-ext';
  CASES: array[0..4] of string = ('hot', 'build', 'nobuild', 'buildunit', 'noreg');
  RULES: array[0..2] of string = ('di-resolve-in-hot-handler', 'di-register-after-build', 'di-build-missing');
  SEVERITY: array[0..2] of string = ('hint', 'warning', 'warning');
  MIN_FIRE: array[0..2] of Integer = (8, 4, 1);

function Cfg: TFireCfg;
begin
  Result.FmtSilent:= '%0:s %1:s silent elsewhere (%2:d FIRE line(s))';
  Result.FmtPlain:= '%0:s plain lint-all (ON by default) reports exactly the %1:s FIRE lines';
  Result.FmtOverlap:= '%0:s no earlier DI rule reports on a FIRE line (overlap)';
  Result.FailedIndexCheck:= True;
  Result.Older:= ['di-resolve-unregistered', 'di-duplicate-registration', 'di-registration-unreachable', 'di-impl-not-implementing',
    'di-resolve-in-loop', 'di-service-locator', 'di-registration-error-swallowed', 'di-captive-dependency'];
end;

function RuleList: TArray<string>;
begin
  Result:= [RULES[0], RULES[1], RULES[2]];
end;

function IdControls(const pRule: string): string;
begin
  Result:= pRule + ' has firing controls (positive control)';
end;

function IdCatalog(const pRule, pSev: string): string;
begin
  Result:= 'rules lists ' + pRule + ' (dependency-injection, ' + pSev + ', ON)';
end;

procedure TDLT3s9V165D3bDiExtTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9d3b');
  try
    Fx.Put('cfg.json', '{}');
    for var C: string in CASES do
    begin
      Fx.CopyFixture(FIXTURE_REL + '\' + C, C);
      TT9.FireCase(Fx, FRec, C, Fx.P(C), Fx.P(C + '.sqlite'), Fx.P('cfg.json'), RuleList, Cfg);
    end;
    for var I: Integer:= 0 to High(RULES) do
    begin
      var N: Integer:= Length(TT9.Fire(TDLPaths.Repo(FIXTURE_REL), RULES[I], True, True));
      FRec.Add(IdControls(RULES[I]), N >= MIN_FIRE[I], Format('(%d, need %d)', [N, MIN_FIRE[I]]));
    end;
    for var I: Integer:= 0 to High(RULES) do
    begin
      var Cnt: Integer;
      var Cat, Sev, Raw: string;
      var En: Boolean;
      TT9.RuleRow(Fx, RULES[I], Cnt, Cat, Sev, En, Raw);
      FRec.Add(IdCatalog(RULES[I], SEVERITY[I]), (Cnt = 1) and (Cat = 'dependency-injection') and (Sev = SEVERITY[I]) and En, Raw);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165D3bDiExtTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165D3bDiExtTest.T1DiExtCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folders.</summary>
function Ids: TArray<string>;
begin
  Result:= nil;
  for var C: string in CASES do
    Result:= Result + TT9.FireIds(C, TDLPaths.Repo(FIXTURE_REL + '\' + C), RuleList, Cfg);
  for var R: string in RULES do
    Result:= Result + [IdControls(R)];
  for var I: Integer:= 0 to High(RULES) do
    Result:= Result + [IdCatalog(RULES[I], SEVERITY[I])];
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v165_D3b_di_ext.ps1 was retired (1.70 TESTCONVCD).
// positive-control: di-build-missing
// positive-control: di-register-after-build
// positive-control: di-resolve-in-hot-handler

initialization
  TC4Registry.Add('T1DiExtCheck', Ids);  // dl:ok heavy-initialization@339a -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan or one text file, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as StoreTests in t3s8
  TDUnitX.RegisterTestFixture(TDLT3s9V165D3bDiExtTest);

end.
