unit DLT.T5as2.MarkedProseSurvives;

/// <summary>Auto-Document phase 3: authored prose under a bare auto mark survives apply (ownership moves to the human), a refillable marked summary is refreshed and migrates to the sum mark, and a second apply is a no-op.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_marked_prose_survives.ps1 (16 checks -> 16 tests). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework;  // dl:ok used-unit-not-resolvable@104a -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit

type
  /// <summary>run_doc_p3_marked_prose_survives.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as2')]
  TDLT5as2MarkedProseSurvivesTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FWhole: string;
    FNth: string;
    FRef: string;
    FRefFlat: string;
    FBytes1: TArray<Byte>;
    FBytes2: TArray<Byte>;
    FWholeAfter: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --unit --stubs --apply #1 exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>NothingToHarvest declaration found with a block.</summary>
    [Test] procedure NthDeclFound;
    /// <summary>1. authored prose survives apply.</summary>
    [Test] procedure ProseSurvives;
    /// <summary>1. the whole authored sentence survives, not a fragment.</summary>
    [Test] procedure WholeSentenceSurvives;
    /// <summary>1. it survives as the declaration's own summary.</summary>
    [Test] procedure SurvivesAsOwnSummary;
    /// <summary>2. summary present and its auto mark dropped.</summary>
    [Test] procedure SummaryMarkDropped;
    /// <summary>3. POSITIVE CONTROL: engine facts written for the same declaration.</summary>
    [Test] procedure ControlFactsWritten;
    /// <summary>3. POSITIVE CONTROL: the facts are real (Calls names Helper).</summary>
    [Test] procedure ControlFactsReal;
    /// <summary>Refreshable declaration found with a block.</summary>
    [Test] procedure RefDeclFound;
    /// <summary>4. a refillable marked summary is refreshed from the harvest.</summary>
    [Test] procedure RefRefreshed;
    /// <summary>4. it comes back marked sum: the legacy bare marker migrates.</summary>
    [Test] procedure RefMigratesToSumMark;
    /// <summary>4. it is no longer under the bare auto mark.</summary>
    [Test] procedure RefNotBareMark;
    /// <summary>4. the stale engine text is gone.</summary>
    [Test] procedure RefStaleTextGone;
    /// <summary>5. byte-identical after reindex and second apply.</summary>
    [Test] procedure IdempotentSecondApply;
    /// <summary>5. the authored prose is still there after the second apply.</summary>
    [Test] procedure ProseSurvivesSecondApply;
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
  MARK = '<!-- drag-lint:auto -->';
  SUM_MARK = '<!-- drag-lint:auto sum -->';
  PROSE_END = 'Ruling 2 is still open and gates stage 3, not this.';

procedure TDLT5as2MarkedProseSurvivesTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('t5as2markedprose', ['tests\autodoc\fixtures\docp3\markedprose.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'markedprose.pas');
  var Db: string:= TPath.Combine(FWork, 'docp3markedprose.sqlite');
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FApplyRc:= TFX.Document(['document', '--unit', Target, '--db', Db, '--stubs', '--apply'], FWork).ExitCode;
  var Lines: TArray<string>:= TFile.ReadAllLines(Target);
  FWhole:= string.Join(#10, Lines);
  FNth:= TD2.BlockAbove(Lines, '^function NothingToHarvest\(const AName: string\): Boolean;');
  FRef:= TD2.BlockAbove(Lines, '^function Refreshable\(const AName: string\): Boolean;');
  FRefFlat:= '';
  for var L: string in FRef.Split([#10]) do
    FRefFlat:= FRefFlat + TRegEx.Replace(L, '^\s*///\s?', '') + ' ';
  FRefFlat:= TRegEx.Replace(FRefFlat, '\s+', ' ');
  FBytes1:= TFile.ReadAllBytes(Target);
  TFX.Index(Src, Db, FWork);
  TFX.Document(['document', '--unit', Target, '--db', Db, '--stubs', '--apply'], FWork);
  FBytes2:= TFile.ReadAllBytes(Target);
  FWholeAfter:= string.Join(#10, TFile.ReadAllLines(Target));
end;

procedure TDLT5as2MarkedProseSurvivesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5as2MarkedProseSurvivesTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLT5as2MarkedProseSurvivesTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLT5as2MarkedProseSurvivesTest.NthDeclFound;
begin
  Assert.AreNotEqual('', FNth, 'NothingToHarvest decl or its block not found');
end;

procedure TDLT5as2MarkedProseSurvivesTest.ProseSurvives;
begin
  Assert.IsTrue(FWhole.Contains('that is the STATIC PREFIX, which is what a class name can'), 'authored prose deleted');
end;

procedure TDLT5as2MarkedProseSurvivesTest.WholeSentenceSurvives;
begin
  Assert.IsTrue(FWhole.Contains(PROSE_END), 'sentence tail missing');
end;

procedure TDLT5as2MarkedProseSurvivesTest.SurvivesAsOwnSummary;
begin
  Assert.IsTrue(FNth.Contains('<summary>') and FNth.Contains('STATIC PREFIX'), TD2.Flat(FNth));
end;

procedure TDLT5as2MarkedProseSurvivesTest.SummaryMarkDropped;
begin
  Assert.IsTrue(FNth.Contains('<summary>') and not FNth.Contains('<summary>' + MARK), TD2.Flat(FNth));
end;

procedure TDLT5as2MarkedProseSurvivesTest.ControlFactsWritten;
begin
  Assert.IsTrue(FNth.Contains('<!-- drag-lint:auto BEGIN -->'), TD2.Flat(FNth));
end;

procedure TDLT5as2MarkedProseSurvivesTest.ControlFactsReal;
begin
  Assert.IsTrue(TRegEx.IsMatch(FNth, 'Calls:[^<]*Helper'), TD2.Flat(FNth));
end;

procedure TDLT5as2MarkedProseSurvivesTest.RefDeclFound;
begin
  Assert.AreNotEqual('', FRef, 'Refreshable decl or its block not found');
end;

procedure TDLT5as2MarkedProseSurvivesTest.RefRefreshed;
begin
  Assert.IsTrue(FRefFlat.Contains('Real prose that the engine harvests into the summary'), FRefFlat);
end;

procedure TDLT5as2MarkedProseSurvivesTest.RefMigratesToSumMark;
begin
  Assert.IsTrue(FRef.Contains('<summary>' + SUM_MARK), TD2.Flat(FRef));
end;

procedure TDLT5as2MarkedProseSurvivesTest.RefNotBareMark;
begin
  Assert.IsTrue((FRef <> '') and not FRef.Contains('<summary>' + MARK), TD2.Flat(FRef));
end;

procedure TDLT5as2MarkedProseSurvivesTest.RefStaleTextGone;
begin
  Assert.IsFalse(FWhole.Contains('Stale engine text from an earlier run.'), 'stale text still there');
end;

procedure TDLT5as2MarkedProseSurvivesTest.IdempotentSecondApply;
begin
  Assert.IsTrue(T5S2.SameBytes(FBytes1, FBytes2), 'file changed by the second apply');
end;

procedure TDLT5as2MarkedProseSurvivesTest.ProseSurvivesSecondApply;
begin
  Assert.IsTrue(FWholeAfter.Contains(PROSE_END), 'sentence tail missing after the second apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2MarkedProseSurvivesTest);

end.
