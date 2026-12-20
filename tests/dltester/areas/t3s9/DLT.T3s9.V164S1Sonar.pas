unit DLT.T3s9.V164S1Sonar;

/// <summary>Twin of run_v164_S1_sonar.ps1 (1.64 lane S1): the Sonar parity rules sql-injection-format and weak-tls-version on tests\fixtures\v164\sonar. A fixture line that must report carries "// FIRE rule"; every other line must stay silent; both rules fire in a plain lint-all (ON by default) and `rules --json` lists them as a security warning.</summary>
/// <remarks>The runner's Check lines -> tests, 1:1: per rule one "has firing controls", one "fires FILE:LINE rule" per FIRE line (the ids come from the fixture folder, so a new FIRE line is a new test), one "silent elsewhere"; then the plain lint-all check and the catalogue check per rule. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go); the findings are read from stdout only (the runner's 2&gt;$null). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_S1_sonar.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V164S1SonarTest = class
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
    procedure T1SonarCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s9.Common;

const
  FIXTURE_REL = 'tests\fixtures\v164\sonar';
  RULE_IDS: array[0..1] of string = ('sql-injection-format', 'weak-tls-version');

function IdFirers(const pRule: string): string;
begin
  Result:= pRule + ' has firing controls';
end;

function IdSilent(const pRule: string): string;
begin
  Result:= pRule + ' is silent elsewhere (SonarNeg control cases included)';
end;

function IdDefault(const pRule: string): string;
begin
  Result:= pRule + ' fires in a plain lint-all (ON by default)';
end;

function IdCatalog(const pRule: string): string;
begin
  Result:= 'rules lists ' + pRule + ' as a security warning, ON by default';
end;

procedure TDLT3s9V164S1SonarTest.SetupFixture;
begin
  // positive-control: sql-injection-format
  // positive-control: weak-tls-version
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9sonar');
  try
    var Src, Db, Cfg: string;
    TT9.PrepareSrc(Fx, FIXTURE_REL, Src, Db, Cfg);
    for var Rule: string in RULE_IDS do
    begin
      var Want: TArray<string>:= TT9.Fire(Src, Rule, False, False);
      var Got: TArray<string>:= TT9.Keys(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--rule', Rule]));
      FRec.Add(IdFirers(Rule), Length(Want) > 0);
      for var W: string in Want do
        FRec.Add('fires ' + W, TT9.Has(Got, W));
      var Extra: TArray<string>:= TT9.Extra(Got, Want);
      FRec.Add(IdSilent(Rule), Length(Extra) = 0, string.Join(', ', Extra));
    end;
    var All: TArray<string>:= TT9.Keys(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg]));
    for var Rule: string in RULE_IDS do
    begin
      var N: Integer:= 0;
      for var K: string in All do
        if K.EndsWith(' ' + Rule, True) then
          Inc(N);
      FRec.Add(IdDefault(Rule), N >= 1, 'count=' + IntToStr(N));
    end;
    for var Rule: string in RULE_IDS do
    begin
      var Cnt: Integer;
      var Cat, Sev, Raw: string;
      var En: Boolean;
      TT9.RuleRow(Fx, Rule, Cnt, Cat, Sev, En, Raw);
      FRec.Add(IdCatalog(Rule), (Cnt = 1) and (Cat = 'security') and (Sev = 'warning') and En, Raw);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V164S1SonarTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V164S1SonarTest.T1SonarCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  Result:= nil;
  for var Rule: string in RULE_IDS do
  begin
    Result:= Result + [IdFirers(Rule)];
    for var W: string in TT9.Fire(TDLPaths.Repo(FIXTURE_REL), Rule, False, False) do
      Result:= Result + ['fires ' + W];
    Result:= Result + [IdSilent(Rule)];
  end;
  for var Rule: string in RULE_IDS do
    Result:= Result + [IdDefault(Rule)];
  for var Rule: string in RULE_IDS do
    Result:= Result + [IdCatalog(Rule)];
end;

// positive-control: sql-injection-format
// positive-control: weak-tls-version

initialization
  TC4Registry.Add('T1SonarCheck', Ids);  // dl:ok heavy-initialization@9812 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan or one text file, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as StoreTests in t3s8
  TDUnitX.RegisterTestFixture(TDLT3s9V164S1SonarTest);

end.
