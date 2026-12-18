unit DLT.T3s10.V165S2bDivzflow;

/// <summary>Twin of run_v165_S2b_divzflow.ps1 (1.65 lane S2b): rule C4 division-by-zero-flow (OFF by default) on tests\fixtures\v165\divzflow: it fires on every "// FIRE division-by-zero-flow" line of DivZeroPos.pas (at least 6), stays silent elsewhere and on every DivZeroNeg control, `lint <file> --rule` reports the same lines, a plain lint-all is silent, and `rules --json` lists it as a bug-patterns warning, default disabled.</summary>
/// <remarks>Runner Check lines -> tests, 1:1 (ids = the runner Check names; the "reports the same N lines" id carries the FIRE line count read from the fixture folder). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3 / DLT.T3s9.Common TT9); findings are read from stdout only. The FIRE ids come from the fixture folder (a new FIRE line is a new test), the per-rule block is DLT.T3s10.Common TT10.RuleBlock. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_S2b_divzflow.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165S2bDivzflowTest = class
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
    procedure T1S2bCheck(const pId: string);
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
  FIXTURE_REL = 'tests\fixtures\v165\divzflow';
  RULE_ID = 'division-by-zero-flow';
  MIN_FIRE = 6;
  FMT_SILENT = '%s is silent elsewhere (DivZeroNeg control cases included)';
  ID_NEG = RULE_ID + ' is silent on every DivZeroNeg control';
  ID_DEFAULT = RULE_ID + ' is silent in a plain lint-all (OFF by default)';
  ID_CATALOG = 'rules lists ' + RULE_ID + ' as a bug-patterns warning, default enabled = False';

function IdSame(pCount: Integer): string;
begin
  Result:= Format('lint <file> --rule %s reports the same %d lines', [RULE_ID, pCount]);
end;

procedure TDLT3s10V165S2bDivzflowTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10s2b');
  try
    var Src, Db, Cfg: string;
    TT9.PrepareSrc(Fx, FIXTURE_REL, Src, Db, Cfg);
    var Want: TArray<string>:= TT9.Fire(Src, RULE_ID, False, False);
    TT10.RuleBlock(Fx, FRec, Src, Db, Cfg, RULE_ID, False, False, FMT_SILENT, MIN_FIRE);
    var Got: TArray<string>:= TT9.Keys(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--rule', RULE_ID]));
    var NegHits: TArray<string>:= nil;
    for var K: string in Got do
      if K.StartsWith('DivZeroNeg.pas:', True) then
        NegHits:= NegHits + [K];
    FRec.Add(ID_NEG, Length(NegHits) = 0, string.Join(', ', NegHits));
    var One: TArray<string>:= TT9.Keys(TT3.Finds(Fx, ['lint', TPath.Combine(Src, 'DivZeroPos.pas'), '--db', Db, '--config', Cfg, '--rule', RULE_ID]));
    var OneN: Integer:= TT10.CountRule(One, RULE_ID);
    FRec.Add(IdSame(Length(Want)), OneN = Length(Want), '(' + IntToStr(OneN) + ': ' + string.Join(', ', One) + ')');
    var AllN: Integer:= TT10.CountRule(TT10.PlainKeys(Fx, Db, Cfg), RULE_ID);
    FRec.Add(ID_DEFAULT, AllN = 0, '(' + IntToStr(AllN) + ' findings)');
    TT10.CatalogCheck(Fx, FRec, ID_CATALOG, RULE_ID, 'bug-patterns', False);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165S2bDivzflowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165S2bDivzflowTest.T1S2bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  var Dir: string:= TDLPaths.Repo(FIXTURE_REL);
  Result:= TT10.RuleIds(Dir, RULE_ID, False, FMT_SILENT) + [ID_NEG, IdSame(Length(TT9.Fire(Dir, RULE_ID, False, False))), ID_DEFAULT, ID_CATALOG];
end;

// positive-control: division-by-zero-flow

initialization
  TC4Registry.Add('T1S2bCheck', Ids);  // dl:ok heavy-initialization@a319 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as t3s9
  TDUnitX.RegisterTestFixture(TDLT3s10V165S2bDivzflowTest);

end.