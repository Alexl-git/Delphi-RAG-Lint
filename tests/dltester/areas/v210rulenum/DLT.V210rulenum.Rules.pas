unit DLT.V210rulenum.Rules;

/// <summary>The arithmetic rules of 2.1 (overflow-test-after-arithmetic, float-loop-counter, math-argument-out-of-domain,
/// nan-comparison, abs-of-smallest-integer, xor-used-as-power, random-constant-range, randomize-in-loop) and the wider
/// fillchar-args-swapped, each over a fixture of marked lines.</summary>
/// <remarks>Fixture tests\fixtures\v210\rulenum\Num. A marked line must carry exactly one finding of the rule and every other
/// line of the unit none, so a new false alarm fails the same test as a lost finding. Category v210rulenum.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Marked-line checks of the rules, with and without a project index.</summary>
  [TestFixture]
  [Category('v210rulenum')]
  TDLV210RulenumTest = class
  strict private
    FFx: TC4Fx;
    FAll: TArray<TTwinFind>;
    procedure CheckMarks(const pFinds: TArray<TTwinFind>; const pUnit, pRule, pMark: string; pExpected: Integer);
  public
    /// <summary>Indexes the fixture once (no library index) and runs lint-all with the default rules.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every marked line of the unit carries exactly one finding of the rule, every other line none.</summary>
    /// <param name="pUnit">Fixture unit file name.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pMark">Text that marks a line to report.</param>
    /// <param name="pExpected">Number of marked lines in the unit (guards against an empty run).</param>
    [Test]
    [TestCase('Overflow', 'uNumOver.pas,overflow-test-after-arithmetic,-bad },11')]
    [TestCase('FloatLoop', 'uNumLoop.pas,float-loop-counter,-bad },4')]
    [TestCase('Domain', 'uNumDomain.pas,math-argument-out-of-domain,-bad },11')]
    [TestCase('DomainSqrt', 'uNumSqrt.pas,math-argument-out-of-domain,-bad },1')]
    [TestCase('NaN', 'uNumNan.pas,nan-comparison,-bad },5')]
    [TestCase('NaNOwnName', 'uNumNanOwn.pas,nan-comparison,-bad },0')]
    [TestCase('Abs', 'uNumAbs.pas,abs-of-smallest-integer,-bad },6')]
    [TestCase('Xor', 'uNumXor.pas,xor-used-as-power,-bad },3')]
    [TestCase('RandomRange', 'uNumRandom.pas,random-constant-range,-bad },5')]
    [TestCase('RandomizeLoop', 'uNumRandom.pas,randomize-in-loop,-seed },3')]
    [TestCase('FillChar', 'uNumFill.pas,fillchar-args-swapped,-bad },6')]
    procedure MarkedLines(const pUnit, pRule, pMark: string; pExpected: Integer);
    /// <summary>A lint of the single file without an index reports the same lines.</summary>
    /// <param name="pUnit">Fixture unit file name.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pExpected">Number of marked lines in the unit.</param>
    [Test]
    [TestCase('FloatLoop', 'uNumLoop.pas,float-loop-counter,4')]
    [TestCase('Domain', 'uNumDomain.pas,math-argument-out-of-domain,11')]
    [TestCase('Abs', 'uNumAbs.pas,abs-of-smallest-integer,6')]
    procedure NoIndex(const pUnit, pRule: string; pExpected: Integer);
    /// <summary>The message says what happens: the state of the overflow check, the constant answer, the xor value.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pUnit">Fixture unit file name.</param>
    /// <param name="pMark">Marker of the line.</param>
    /// <param name="pText">Text the message must contain.</param>
    [Test]
    [TestCase('Domain', 'math-argument-out-of-domain,uNumDomain.pas,ln-bad,EInvalidOp')]
    [TestCase('Narrow', 'overflow-test-after-arithmetic,uNumOver.pas,narrow-bad,never true')]
    [TestCase('Checked', 'overflow-test-after-arithmetic,uNumOver.pas,checked-bad,EIntOverflow')]
    [TestCase('Equal', 'nan-comparison,uNumNan.pas,equal-bad,always False')]
    [TestCase('Unequal', 'nan-comparison,uNumNan.pas,unequal-bad,always True')]
    [TestCase('Xor', 'xor-used-as-power,uNumXor.pas,two-bad,is 10')]
    procedure MessageSays(const pRule, pUnit, pMark, pText: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

// positive-control: overflow-test-after-arithmetic
// positive-control: float-loop-counter
// positive-control: math-argument-out-of-domain
// positive-control: nan-comparison
// positive-control: abs-of-smallest-integer
// positive-control: xor-used-as-power
// positive-control: random-constant-range
// positive-control: randomize-in-loop
const
  BAD_MARK = '-bad }';

procedure TDLV210RulenumTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v210rulenum');
  TT4s.CopyTop(FFx, 'tests\fixtures\v210\rulenum\Num', 'fx');
  var LDb: string:= FFx.P('fx.sqlite');
  TT3.Go(FFx, ['index', FFx.P('fx'), '--db', LDb, '--library-db', 'none']);
  FAll:= TT3.Finds(FFx, ['lint-all', '--db', LDb, '--quiet', '--library-db', 'none']);
end;

procedure TDLV210RulenumTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV210RulenumTest.CheckMarks(const pFinds: TArray<TTwinFind>; const pUnit, pRule, pMark: string; pExpected: Integer);
begin
  var LLines: TArray<string>:= TFile.ReadAllLines(FFx.P('fx\' + pUnit));
  var LMarked: Integer:= 0;
  var LWrong: string:= '';
  for var I: Integer:= 0 to High(LLines) do
  begin
    var LWant: Integer:= if LLines[I].Contains(pMark) then 1 else 0;
    Inc(LMarked, LWant);
    var LGot: Integer:= 0;
    for var F: TTwinFind in pFinds do
      if (F.Rule = pRule) and (F.Line = I + 1) and SameText(F.FileName, pUnit) then Inc(LGot);
    if LGot <> LWant then
      LWrong:= LWrong + sLineBreak + Format('want %d got %d: %s', [LWant, LGot, Trim(LLines[I])]);
  end;
  Assert.AreEqual(pExpected, LMarked, 'marked lines in ' + pUnit);
  Assert.AreEqual('', LWrong, pRule);
end;

procedure TDLV210RulenumTest.MarkedLines(const pUnit, pRule, pMark: string; pExpected: Integer);
begin
  CheckMarks(FAll, pUnit, pRule, pMark, pExpected);
end;

procedure TDLV210RulenumTest.NoIndex(const pUnit, pRule: string; pExpected: Integer);
begin
  CheckMarks(TT3.Finds(FFx, ['lint', FFx.P('fx\' + pUnit), '--rule', pRule]), pUnit, pRule, BAD_MARK, pExpected);
end;

procedure TDLV210RulenumTest.MessageSays(const pRule, pUnit, pMark, pText: string);
begin
  var LLines: TArray<string>:= TFile.ReadAllLines(FFx.P('fx\' + pUnit));
  var LSeen: Boolean:= False;
  for var F: TTwinFind in FAll do
    if (F.Rule = pRule) and SameText(F.FileName, pUnit) and LLines[F.Line - 1].Contains('{ ' + pMark + ' }') then
    begin
      LSeen:= True;
      Assert.IsTrue(F.Msg.Contains(pText), F.Msg);
    end;
  Assert.IsTrue(LSeen, 'no finding on ' + pMark);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RulenumTest);

end.