unit DLT.T5as2.EmptyTags;

/// <summary>Auto-Document phase 3: empty tags. A fresh managed comment gets structure (param, returns) but no empty summary; a hand-written empty summary is removed and its param regenerated, marked.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_emptytags.ps1 (14 checks -> 14 tests). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework;  // dl:ok used-unit-not-resolvable@104a -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit

type
  /// <summary>run_doc_p3_emptytags.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as2')]
  TDLT5as2EmptyTagsTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FNoDocs: string;
    FHuman: string;
    FReturnsLine: string;
    FBytes1: TArray<Byte>;
    FBytes2: TArray<Byte>;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply #1 exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>NoDocs declaration found with a block.</summary>
    [Test] procedure NoDocsDeclFound;
    /// <summary>1. NoDocs has no summary tag.</summary>
    [Test] procedure NoDocsNoSummary;
    /// <summary>1. NoDocs has an engine-marked param with the type body.</summary>
    [Test] procedure NoDocsMarkedParam;
    /// <summary>2. NoDocs returns line found.</summary>
    [Test] procedure NoDocsReturnsFound;
    /// <summary>2. NoDocs returns carries the auto mark right after the opening tag.</summary>
    [Test] procedure NoDocsReturnsMarked;
    /// <summary>2. NoDocs returns carries the mined Observed case.</summary>
    [Test] procedure NoDocsReturnsObserved;
    /// <summary>3. NoDocs still gets a facts block with Called from.</summary>
    [Test] procedure NoDocsFactsBlock;
    /// <summary>HumanBlanks declaration found with a block.</summary>
    [Test] procedure HumanDeclFound;
    /// <summary>4. HumanBlanks empty summary is removed.</summary>
    [Test] procedure HumanEmptySummaryRemoved;
    /// <summary>4. HumanBlanks param stays.</summary>
    [Test] procedure HumanParamStays;
    /// <summary>4. HumanBlanks param is now engine-marked.</summary>
    [Test] procedure HumanParamMarked;
    /// <summary>5. file byte-identical after reindex and second apply.</summary>
    [Test] procedure IdempotentSecondApply;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.T5as2.Common,
  DLT.WorkDir;

const
  MARK_PARAM = '<param name="AValue"><!-- drag-lint:auto type -->Integer</param>';
  MARK_RETURNS = '<returns><!-- drag-lint:auto -->';

procedure TDLT5as2EmptyTagsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('t5as2emptytags', ['tests\autodoc\fixtures\docp3\emptytags.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'emptytags.pas');
  var Db: string:= TPath.Combine(FWork, 'docp3emptytags.sqlite');
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FApplyRc:= TD2.Apply(Target, Db, FWork).ExitCode;
  var Lines: TArray<string>:= TFile.ReadAllLines(Target);
  FNoDocs:= TD2.BlockAbove(Lines, '^function NoDocs\(AValue: Integer\): Integer;');
  FHuman:= TD2.BlockAbove(Lines, '^function HumanBlanks\(AValue: Integer\): Integer;');
  FReturnsLine:= '';
  for var L: string in FNoDocs.Split([#10]) do
    if L.Contains('<returns>') then
    begin
      FReturnsLine:= L;
      Break;
    end;
  FBytes1:= TFile.ReadAllBytes(Target);
  TFX.Index(Src, Db, FWork);
  TD2.Apply(Target, Db, FWork);
  FBytes2:= TFile.ReadAllBytes(Target);
end;

procedure TDLT5as2EmptyTagsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5as2EmptyTagsTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLT5as2EmptyTagsTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLT5as2EmptyTagsTest.NoDocsDeclFound;
begin
  Assert.AreNotEqual('', FNoDocs, 'NoDocs decl or its block not found');
end;

procedure TDLT5as2EmptyTagsTest.NoDocsNoSummary;
begin
  Assert.IsFalse(FNoDocs.Contains('<summary>'), TD2.Flat(FNoDocs));
end;

procedure TDLT5as2EmptyTagsTest.NoDocsMarkedParam;
begin
  Assert.IsTrue(FNoDocs.Contains(MARK_PARAM), TD2.Flat(FNoDocs));
end;

procedure TDLT5as2EmptyTagsTest.NoDocsReturnsFound;
begin
  Assert.AreNotEqual('', FReturnsLine, TD2.Flat(FNoDocs));
end;

procedure TDLT5as2EmptyTagsTest.NoDocsReturnsMarked;
begin
  Assert.IsTrue(FReturnsLine.Contains(MARK_RETURNS), FReturnsLine);
end;

procedure TDLT5as2EmptyTagsTest.NoDocsReturnsObserved;
begin
  Assert.IsTrue(TRegEx.IsMatch(FReturnsLine, 'Observed:\s*AValue\.'), FReturnsLine);
end;

procedure TDLT5as2EmptyTagsTest.NoDocsFactsBlock;
begin
  Assert.IsTrue(FNoDocs.Contains('<!-- drag-lint:auto BEGIN -->') and TRegEx.IsMatch(FNoDocs, 'Called from:.*emptytags\.HumanBlanks'), TD2.Flat(FNoDocs));
end;

procedure TDLT5as2EmptyTagsTest.HumanDeclFound;
begin
  Assert.AreNotEqual('', FHuman, 'HumanBlanks decl or its block not found');
end;

procedure TDLT5as2EmptyTagsTest.HumanEmptySummaryRemoved;
begin
  Assert.IsFalse(TRegEx.IsMatch(FHuman, '<summary>\s*</summary>'), TD2.Flat(FHuman));
end;

procedure TDLT5as2EmptyTagsTest.HumanParamStays;
begin
  Assert.IsTrue(FHuman.Contains('<param name="AValue">'), TD2.Flat(FHuman));
end;

procedure TDLT5as2EmptyTagsTest.HumanParamMarked;
begin
  Assert.IsTrue(FHuman.Contains(MARK_PARAM), TD2.Flat(FHuman));
end;

procedure TDLT5as2EmptyTagsTest.IdempotentSecondApply;
begin
  Assert.IsTrue(T5S2.SameBytes(FBytes1, FBytes2), 'file changed by the second apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2EmptyTagsTest);

end.
