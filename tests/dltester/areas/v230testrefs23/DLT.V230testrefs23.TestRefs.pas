unit DLT.V230testrefs23.TestRefs;

/// <summary>2.3 TESTREFS23: two false positives on code that only a test project uses. (1) unused-public-symbol
/// counts the references of the lint-all --counterpart-db index, so an exported routine only the test project calls
/// is not reported. (2) unused-unit-in-uses is silent on a used unit whose initialization section calls
/// RegisterTestFixture (a DUnitX fixture unit linked by an area manifest for its registration).</summary>
/// <remarks>
/// <para>Fixture tests\fixtures\v230\testrefs23: app\ (uLib exports UsedInApp, UsedOnlyByTests, UsedByNobody;
/// uArea uses uFixt, uPlain and uInitOther and references nothing from them) and tests\ (uLibTests calls
/// UsedOnlyByTests). Positive controls: UsedByNobody is reported with the counterpart index given; uPlain (no
/// initialization) stays a warning and uInitOther (initialization calls its own SetupOther) is a possible warning (2.4).
/// Without --counterpart-db UsedOnlyByTests is still reported (the rule reads no second index unless told to).
/// Category v230testrefs23. Spawned engine (TT3), so the CLI path is tested.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>unused-public-symbol with a test-project counterpart index; unused-unit-in-uses on fixture units.</summary>
  [TestFixture]
  [Category('v230testrefs23')]
  TDLTV230TestRefsTest = class
  strict private
    FFx: TC4Fx;
    FWith: TArray<TTwinFind>;
    FWithout: TArray<TTwinFind>;
  public
    /// <summary>Copies the fixture, indexes app\ and tests\ and runs lint-all with and without --counterpart-db.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>With the test index as --counterpart-db, UsedOnlyByTests is not reported.</summary>
    [Test] procedure P1_TestOnlyCallerCounts;
    /// <summary>Positive control: UsedByNobody is still reported with the counterpart index given.</summary>
    [Test] procedure P2_UnusedEverywhereStillFires;
    /// <summary>Without --counterpart-db, UsedOnlyByTests is reported as before.</summary>
    [Test] procedure P3_NoCounterpartUnchanged;
    /// <summary>uFixt (initialization calls TDUnitX.RegisterTestFixture) gets no unused-unit-in-uses finding.</summary>
    [Test] procedure U1_FixtureUnitSilent;
    /// <summary>Positive controls: uPlain stays a warning, uInitOther is a possible warning (2.4).</summary>
    [Test] procedure U2_OtherUnusedUnitsStillFire;
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

// positive-control: unused-public-symbol
// positive-control: unused-unit-in-uses
const
  RULE_PUB = 'unused-public-symbol';
  RULE_UIU = 'unused-unit-in-uses';

/// <summary>The findings of pRule whose message names pWord.</summary>
function Naming(const pAll: TArray<TTwinFind>; const pRule, pWord: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and F.Msg.Contains(pWord) then
      Result:= Result + [F];
end;

procedure TDLTV230TestRefsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v230testrefs23');
  TT4s.CopyTop(FFx, 'tests\fixtures\v230\testrefs23\app', 'app');
  TT4s.CopyTop(FFx, 'tests\fixtures\v230\testrefs23\tests', 'tests');
  TT3.Go(FFx, ['index', FFx.P('app'), '--db', FFx.P('app.sqlite')]);
  TT3.Go(FFx, ['index', FFx.P('tests'), '--db', FFx.P('tests.sqlite')]);
  FWith:= TT3.Finds(FFx, ['lint-all', '--db', FFx.P('app.sqlite'), '--counterpart-db', FFx.P('tests.sqlite'), '--quiet']);
  FWithout:= TT3.Finds(FFx, ['lint-all', '--db', FFx.P('app.sqlite'), '--quiet']);
end;

procedure TDLTV230TestRefsTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV230TestRefsTest.P1_TestOnlyCallerCounts;
begin
  Assert.AreEqual(0, Integer(Length(Naming(FWith, RULE_PUB, 'UsedOnlyByTests'))), 'UsedOnlyByTests with --counterpart-db');
end;

procedure TDLTV230TestRefsTest.P2_UnusedEverywhereStillFires;
begin
  Assert.AreEqual(1, Integer(Length(Naming(FWith, RULE_PUB, 'UsedByNobody'))), 'UsedByNobody with --counterpart-db');
end;

procedure TDLTV230TestRefsTest.P3_NoCounterpartUnchanged;
begin
  Assert.AreEqual(1, Integer(Length(Naming(FWithout, RULE_PUB, 'UsedOnlyByTests'))), 'UsedOnlyByTests without --counterpart-db');
end;

procedure TDLTV230TestRefsTest.U1_FixtureUnitSilent;
begin
  Assert.AreEqual(0, Integer(Length(Naming(FWithout, RULE_UIU, '''uFixt'''))), 'uFixt');
end;

procedure TDLTV230TestRefsTest.U2_OtherUnusedUnitsStillFire;
begin
  var P: TArray<TTwinFind>:= Naming(FWithout, RULE_UIU, '''uPlain''');
  Assert.AreEqual(1, Integer(Length(P)), 'uPlain');
  Assert.AreEqual('warning', P[0].Severity, 'uPlain severity');
  var O: TArray<TTwinFind>:= Naming(FWithout, RULE_UIU, '''uInitOther''');
  Assert.AreEqual(1, Integer(Length(O)), 'uInitOther');
  Assert.AreEqual('warning', O[0].Severity, 'uInitOther severity'); { 2.4 UNUSEDUNIT24: a possible WARNING now, never info }
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV230TestRefsTest);

end.