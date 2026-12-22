unit DLT.V230ptrwalk23.Rules;

/// <summary>2.3 PTRWALK23: pointer-walk idioms. value-param-assigned is silent for Inc / Dec on a by-value POINTER
/// parameter (ALGLIB APVDotProduct style); unused-loop-variable is silent for a counted loop whose body advances a
/// pointer-typed name each pass (Inc(P) or P:= P + 1).</summary>
/// <remarks>One fixture project, one lint-all. Controls: assigning a by-value Integer parameter and Inc of it still
/// fire value-param-assigned; assigning a by-value pointer parameter still fires; an unused counter whose body
/// advances nothing (or only an Integer) still fires unused-loop-variable. Category v230ptrwalk23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of one unit, one lint-all.</summary>
  [TestFixture]
  [Category('v230ptrwalk23')]
  TDLV230PtrWalk23RulesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Hits(const pRule, pText: string): Integer;
  public
    /// <summary>Writes the unit, indexes it and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Inc / Dec of a by-value PDouble parameter is silent.</summary>
    [Test] procedure PointerParamIncDec_Silent;
    /// <summary>Control: Inc of a by-value Integer parameter is reported.</summary>
    [Test] procedure IntegerParamInc_Reported;
    /// <summary>Control: assigning a by-value Integer parameter is reported.</summary>
    [Test] procedure IntegerParamAssigned_Reported;
    /// <summary>Control: assigning a by-value pointer parameter is still reported.</summary>
    [Test] procedure PointerParamAssigned_Reported;
    /// <summary>A counted loop that does Inc(P) on a pointer is silent.</summary>
    [Test] procedure CountedLoopIncPointer_Silent;
    /// <summary>A counted loop that does P:= P + 1 on a pointer is silent.</summary>
    [Test] procedure CountedLoopAssignPointer_Silent;
    /// <summary>Control: an unused counter whose body advances nothing is reported.</summary>
    [Test] procedure CounterNothingAdvances_Reported;
    /// <summary>Control: an unused counter whose body only Incs an Integer is reported.</summary>
    [Test] procedure CounterIncInteger_Reported;
  end;

implementation

uses
  System.SysUtils;

const
  CR = #13#10;
  FIX_UNIT =
    'unit uFix;' + CR + 'interface' + CR +
    'type' + CR + '  PDouble = ^Double;' + CR +
    '  TFix = class' + CR + '  public' + CR +
    '    function Dot(V1: PDouble; N: Integer): Double;' + CR +
    '    function Dot2(V1: PDouble; N: Integer): Double;' + CR +
    '    function IntInc(N: Integer): Integer;' + CR +
    '    function IntSet(N: Integer): Integer;' + CR +
    '    function PtrSet(V1: PDouble; Other: PDouble): Double;' + CR +
    '    function Idle(N: Integer): Integer;' + CR +
    '    function IdleInt(N: Integer): Integer;' + CR +
    '  end;' + CR +
    'implementation' + CR +
    'function TFix.Dot(V1: PDouble; N: Integer): Double;' + CR + 'var' + CR + '  I: Integer;' + CR + '  P: PDouble;' + CR + 'begin' + CR +
    '  Result:= 0;' + CR + '  Inc(V1, 2);' + CR + '  Dec(V1);' + CR +
    '  P:= V1;' + CR +
    '  for I:= 0 to N do begin Result:= Result + P^; Inc(P); end;' + CR +
    'end;' + CR +
    'function TFix.Dot2(V1: PDouble; N: Integer): Double;' + CR + 'var' + CR + '  I: Integer;' + CR + '  P: PDouble;' + CR + 'begin' + CR +
    '  Result:= 0;' + CR + '  P:= V1;' + CR +
    '  for I:= 1 to N do begin Result:= Result + P^; P:= P + 1; end;' + CR +
    'end;' + CR +
    'function TFix.IntInc(N: Integer): Integer;' + CR + 'begin' + CR + '  Inc(N);' + CR + '  Result:= 0;' + CR + 'end;' + CR +
    'function TFix.IntSet(N: Integer): Integer;' + CR + 'begin' + CR + '  N:= N + 1;' + CR + '  Result:= 0;' + CR + 'end;' + CR +
    'function TFix.PtrSet(V1: PDouble; Other: PDouble): Double;' + CR + 'begin' + CR + '  V1:= Other;' + CR + '  Result:= V1^;' + CR + 'end;' + CR +
    'function TFix.Idle(N: Integer): Integer;' + CR + 'var' + CR + '  K: Integer;' + CR + 'begin' + CR + '  Result:= 0;' + CR +
    '  for K:= 1 to N do Result:= 7;' + CR + 'end;' + CR +
    'function TFix.IdleInt(N: Integer): Integer;' + CR + 'var' + CR + '  M: Integer;' + CR + 'begin' + CR + '  Result:= 0;' + CR +
    '  for M:= 1 to N do Inc(Result);' + CR + 'end;' + CR +
    'end.' + CR;

{ TDLV230PtrWalk23RulesTest }

procedure TDLV230PtrWalk23RulesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v230ptrwalk23');
  FFx.Put('src\uFix.pas', FIX_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--enable', 'value-param-assigned,unused-loop-variable', '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLV230PtrWalk23RulesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV230PtrWalk23RulesTest.Hits(const pRule, pText: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in FAll do
    if (F.Rule = pRule) and F.Msg.Contains(pText) then Inc(Result);
end;

procedure TDLV230PtrWalk23RulesTest.PointerParamIncDec_Silent;
begin
  Assert.AreEqual(1, Hits('value-param-assigned', '"V1"'), 'only the PtrSet assignment may report V1 (Dot Inc / Dec are silent)');
end;

procedure TDLV230PtrWalk23RulesTest.IntegerParamInc_Reported;
begin
  Assert.AreEqual(2, Hits('value-param-assigned', '"N"'), 'IntInc and IntSet');
end;

procedure TDLV230PtrWalk23RulesTest.IntegerParamAssigned_Reported;
begin
  Assert.AreEqual(2, Hits('value-param-assigned', '"N"'), 'IntInc and IntSet');
end;

procedure TDLV230PtrWalk23RulesTest.PointerParamAssigned_Reported;
begin
  Assert.AreEqual(1, Hits('value-param-assigned', '"V1"'));
end;

procedure TDLV230PtrWalk23RulesTest.CountedLoopIncPointer_Silent;
begin
  Assert.AreEqual(0, Hits('unused-loop-variable', '"I"'));
end;

procedure TDLV230PtrWalk23RulesTest.CountedLoopAssignPointer_Silent;
begin
  Assert.AreEqual(0, Hits('unused-loop-variable', '"I"'));
end;

procedure TDLV230PtrWalk23RulesTest.CounterNothingAdvances_Reported;
begin
  Assert.AreEqual(1, Hits('unused-loop-variable', '"K"'));
end;

procedure TDLV230PtrWalk23RulesTest.CounterIncInteger_Reported;
begin
  Assert.AreEqual(1, Hits('unused-loop-variable', '"M"'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230PtrWalk23RulesTest);

end.
