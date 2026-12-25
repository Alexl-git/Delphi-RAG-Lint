unit DLT.V270rulefix27.Textbook;

/// <summary>2.7 RULEFIX27: six shipped rules on the textbook shapes they were silent on, and on the look-alikes they must
/// leave alone. One fixture unit per rule in tests\fixtures\v270\rulefix27; a line that ends in "// HIT" must be reported
/// exactly once, every other line not at all.</summary>
/// <remarks>Spawned engine: one index of the folder, one lint-all with the six rules. Category v270rulefix27.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>The findings of one rule equal the marked lines of its fixture unit.</summary>
  [TestFixture]
  [Category('v270rulefix27')]
  TDLTV270rulefix27TextbookTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function LinesOf(const pUnit, pRule: string): string;
    function MarkedLines(const pUnit: string; out pCount: Integer): string;
  public
    /// <summary>Copies the fixtures, indexes them and runs the rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every marked line is reported once, no other line is.</summary>
    /// <param name="pUnit">Fixture unit without extension.</param>
    /// <param name="pRule">The rule.</param>
    /// <param name="pMarked">How many lines the fixture marks: a lost marker must not make the test pass.</param>
    [Test]
    [TestCase('UseAfterFree', 'RfxUaf,use-after-free,16')]
    [TestCase('OverwriteBeforeRead', 'RfxObr,overwrite-before-read,7')]
    [TestCase('ContradictoryCondition', 'RfxCond,contradictory-condition,25')]
    [TestCase('WithHidesOuterSymbol', 'RfxWith,with-hides-outer-symbol,8')]
    [TestCase('ComparisonSameOperands', 'RfxSame,comparison-same-operands,15')]
    [TestCase('CodeAfterExit', 'RfxExit,code-after-exit,6')]
    procedure MarkedLinesOnly(const pUnit, pRule: string; pMarked: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

const
  MARK = '// HIT';
  RULES = 'use-after-free,overwrite-before-read,contradictory-condition,with-hides-outer-symbol,comparison-same-operands,code-after-exit';

procedure TDLTV270rulefix27TextbookTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v270rulefix27');
  FFx.CopyFixture('tests\fixtures\v270\rulefix27', 'src');
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--rule', RULES, '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('skip '), R.StdErr);   { a unit that fails to lint would leave every negative line silent }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLTV270rulefix27TextbookTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLTV270rulefix27TextbookTest.LinesOf(const pUnit, pRule: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TTwinFind in FAll do
      if SameText(F.Rule, pRule) and SameText(F.FileName, pUnit + '.pas') then Lines.Add(F.Line);
    Lines.Sort;
    Result:= '';
    for var Ln: Integer in Lines do Result:= Result + IntToStr(Ln) + ' ';
  finally
    Lines.Free;
  end;
end;

function TDLTV270rulefix27TextbookTest.MarkedLines(const pUnit: string; out pCount: Integer): string;
begin
  Result:= '';
  pCount:= 0;
  var Lines: TArray<string>:= FFx.Text('src\' + pUnit + '.pas').Replace(#13, '').Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].EndsWith(MARK) then
    begin
      Result:= Result + IntToStr(I + 1) + ' ';
      Inc(pCount);
    end;
end;

procedure TDLTV270rulefix27TextbookTest.MarkedLinesOnly(const pUnit, pRule: string; pMarked: Integer);
begin
  var Count: Integer;
  var Wanted: string:= MarkedLines(pUnit, Count);
  Assert.AreEqual(pMarked, Count, 'marked lines in the fixture');
  Assert.AreEqual(Wanted, LinesOf(pUnit, pRule), pRule);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270rulefix27TextbookTest);

end.
