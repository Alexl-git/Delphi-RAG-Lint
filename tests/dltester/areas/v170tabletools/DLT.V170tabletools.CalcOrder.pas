unit DLT.V170tabletools.CalcOrder;

/// <summary>Rule calc-field-read-before-calculated (1.70 lane TABLETOOLS, INBOX tabletools-dfm R2 "calc field read before it is calculated") on tests\fixtures\v170\calcorder: in the OnCalcFields handler named in the .dfm beside the unit, a field with FieldKind = fkCalculated that is read before the handler's first assignment to it is reported on the read. A fixture line that must report carries "// FIRE rule": the rule fires on every FIRE line when named, stays silent elsewhere (a read after the first write, a calc field the handler never assigns, a lookup field, a data field, a read in a comment, a read in another handler), is silent in a plain lint-all (OFF by default) and is listed by `rules --json` as firedac warning, default_enabled=false.</summary>
/// <remarks>Shared run: TT4cs6.RceRun (index the copied fixture, lint-all --rule/--enable per rule, rules --json). The engine is spawned. Category v170tabletools.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>calc-field-read-before-calculated on the calcorder fixture.</summary>
  [TestFixture]
  [Category('v170tabletools')]
  TDLV170CalcOrderTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check (firing controls, one per FIRE line, silent elsewhere, default run, catalog row).</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V170CalcOrder_Check(const pId: string);
  end;

implementation

uses
  DLT.T4cs6.Common;

const
  FIXTURE = 'tests\fixtures\v170\calcorder';

function Rules: TArray<TRceRule>;
begin
  Result:= [TRceRule.Make('calc-field-read-before-calculated', 'firedac', 'warning', False)];
  // positive-control: calc-field-read-before-calculated
end;

procedure TDLV170CalcOrderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT4cs6.RceRun(FRec, 'v170calcorder', FIXTURE, Rules, False);
end;

procedure TDLV170CalcOrderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170CalcOrderTest.V170CalcOrder_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V170CalcOrder_Check', TT4cs6.RceIds(FIXTURE, Rules, False));  // dl:ok heavy-initialization@e38d -- REVIEWED 2026-12-18 v170b TABLETOOLS: DUnitX fixture registration reads the fixture once to build the expected-result registry (same shape as the t4cs6 RCE twins); test code linked only by DLTester1
  TDUnitX.RegisterTestFixture(TDLV170CalcOrderTest);

end.
