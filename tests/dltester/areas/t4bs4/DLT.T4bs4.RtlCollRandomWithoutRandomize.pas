unit DLT.T4bs4.RtlCollRandomWithoutRandomize;

/// <summary>Twin of run_v151_RTL-COLL_random-without-randomize.ps1: random-without-randomize (RTL-COLL): one finding on the unseeded fixture (uDice.pas:11), silent when another unit calls Randomize, silent with the rule disabled.</summary>
/// <remarks>Same 4 checks as the runner (one test per Check line). The two cases are copied from tests\autotest\fixtures\v151-RTL-COLL\random-without-randomize (top-level files) and indexed in separate scratch folders. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_RTL-COLL_random-without-randomize.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4RtlCollRandomWithoutRandomizeTest = class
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
    procedure T1RtlCollRandomWithoutRandomizeCheck(const pId: string);
  end;

implementation

// Positive-control markers read by run_rule_fixture_positive_control.ps1 (P6): each id below has its hit + --disable control in this twin.
// positive-control: random-without-randomize

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4RtlCollRandomWithoutRandomizeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4rcr');
  try
    var Base: string:= 'tests\autotest\fixtures\v151-RTL-COLL\random-without-randomize\';
    var Rule: string:= 'random-without-randomize';
    var Findings: TFunc<string, TArray<string>, TArray<TS4Find>>:=
      function(pCase: string; pExtra: TArray<string>): TArray<TS4Find>
      begin
        TT4s.CopyTop(Fx, Base + pCase, pCase);
        var Db: string:= Fx.P(pCase + '.sqlite');
        TT3.Go(Fx, ['index', Fx.P(pCase), '--db', Db]);
        Result:= TT4s.LintAll(Fx, Db, Rule, True, pExtra);
      end;
    var U: TArray<TS4Find>:= Findings('unseeded', ['--enable', Rule]);
    FRec.Add('unseeded: exactly one finding', Length(U) = 1, 'count=' + IntToStr(Length(U)));
    FRec.Add('unseeded: at uDice.pas:11', (Length(U) = 1) and TT4s.Rx(U[0].FilePath, 'uDice\.pas$') and (U[0].Line = 11));  // dl:ok magic-literal@8de5 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var S: TArray<TS4Find>:= Findings('seeded', ['--enable', Rule]);
    FRec.Add('seeded (Randomize in another unit): silent', Length(S) = 0, 'count=' + IntToStr(Length(S)));
    var X: TArray<TS4Find>:= Findings('unseeded', ['--disable', Rule]);
    FRec.Add('positive control: disabled rule reports nothing', Length(X) = 0, 'count=' + IntToStr(Length(X)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4RtlCollRandomWithoutRandomizeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4RtlCollRandomWithoutRandomizeTest.T1RtlCollRandomWithoutRandomizeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: random-without-randomize

initialization
  TC4Registry.Add('T1RtlCollRandomWithoutRandomizeCheck', ['unseeded: exactly one finding',
    'unseeded: at uDice.pas:11',
    'seeded (Randomize in another unit): silent',
    'positive control: disabled rule reports nothing']);
  TDUnitX.RegisterTestFixture(TDLT4bs4RtlCollRandomWithoutRandomizeTest);

end.