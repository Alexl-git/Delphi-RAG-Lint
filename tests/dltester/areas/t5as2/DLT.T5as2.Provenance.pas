unit DLT.T5as2.Provenance;

/// <summary>Auto-Document phase 3: provenance. The auto mark sits right after an engine-written returns tag, hand-written tags carry none and are never adopted, context markdown never leaks the mark, and a second apply is a no-op.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_provenance.ps1 (20 checks -> 20 tests). Category t5as2. The context verb runs as a spawned engine.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_provenance.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@af28 -- REVIEWED 2026-12-07 DTEST5A: one fixture class twins one runner; its checks are the class surface
  [Category('t5as2')]
  TDLT5as2ProvenanceTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FLines: TArray<string>;
    FMarked: string;
    FHand: string;
    FReturnsLine: string;
    FCtxMarkedRc: Integer;
    FCtxMarked: string;
    FCtxHandRc: Integer;
    FCtxHand: string;
    FBytes1: TArray<Byte>;
    FBytes2: TArray<Byte>;
    FNonAscii: Integer;
    function CountLine(const pText: string): Integer;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply #1 exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>Marked declaration found with a block.</summary>
    [Test] procedure MarkedDeclFound;
    /// <summary>A3 D-3: Marked has a param tag carrying its type.</summary>
    [Test] procedure MarkedParamCarriesType;
    /// <summary>Marked returns line found.</summary>
    [Test] procedure MarkedReturnsFound;
    /// <summary>Marked returns carries exactly one marker.</summary>
    [Test] procedure MarkedReturnsOneMarker;
    /// <summary>Marked returns marker sits right after the opening tag.</summary>
    [Test] procedure MarkedReturnsMarkerAfterTag;
    /// <summary>HandWritten declaration found with a block.</summary>
    [Test] procedure HandDeclFound;
    /// <summary>HandWritten summary byte-identical, no marker added.</summary>
    [Test] procedure HandSummaryVerbatim;
    /// <summary>HandWritten returns byte-identical, not adopted by the deleted sniff.</summary>
    [Test] procedure HandReturnsVerbatim;
    /// <summary>HandWritten block carries no marker anywhere.</summary>
    [Test] procedure HandNoMarker;
    /// <summary>HandWritten prose is not duplicated into a Returns fact line.</summary>
    [Test] procedure HandNotDuplicated;
    /// <summary>context (Marked) exits 0.</summary>
    [Test] procedure ContextMarkedExitsZero;
    /// <summary>T1: context markdown never leaks the auto mark.</summary>
    [Test] procedure ContextNoMarkLeak;
    /// <summary>T1: context markdown shows the cleaned Returns line.</summary>
    [Test] procedure ContextCleanReturns;
    /// <summary>T1 (1b): context Remarks keeps the facts text with fence markers stripped.</summary>
    [Test] procedure ContextRemarksFacts;
    /// <summary>context (HandWritten) exits 0.</summary>
    [Test] procedure ContextHandExitsZero;
    /// <summary>T1: no mark leak for hand-written content either.</summary>
    [Test] procedure ContextHandNoMarkLeak;
    /// <summary>idempotent: byte-identical after reindex and second apply.</summary>
    [Test] procedure IdempotentSecondApply;
    /// <summary>every /// line is 7-bit ASCII.</summary>
    [Test] procedure DocLinesAscii;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Process,
  DLT.Doc2.Util,
  DLT.T5as2.Common,
  DLT.WorkDir;

const
  MARK = '<!-- drag-lint:auto -->';
  HAND_RETURNS = '/// <returns>Observed: this is hand-written prose that merely starts with the word.</returns>';

function ParaFree(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '</?para>', '');
end;

function TDLT5as2ProvenanceTest.CountLine(const pText: string): Integer;
begin
  Result:= 0;
  for var L: string in FLines do
    if L = pText then
      Inc(Result);
end;

procedure TDLT5as2ProvenanceTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('t5as2provenance', ['tests\autodoc\fixtures\docp3\provenance.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'provenance.pas');
  var Db: string:= TPath.Combine(FWork, 'docp3provenance.sqlite');
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FApplyRc:= TD2.Apply(Target, Db, FWork).ExitCode;
  var Raw: TArray<string>:= TFile.ReadAllLines(Target);
  SetLength(FLines, Length(Raw));
  for var I: Integer:= 0 to High(Raw) do
    FLines[I]:= ParaFree(Raw[I]);
  FMarked:= TD2.BlockAbove(FLines, '^function Marked\(const AText: string\): Integer;');
  FHand:= TD2.BlockAbove(FLines, '^function HandWritten: Integer;');
  FReturnsLine:= '';
  for var L: string in FMarked.Split([#10]) do
    if L.Contains('<returns>') then
    begin
      FReturnsLine:= L;
      Break;
    end;
  TFX.Index(Src, Db, FWork);
  var R: TDLProcResult:= T5S2.Spawn(['context', '--task', 'modify provenance.Marked', '--db', Db, '--format', 'md'], FWork);
  FCtxMarkedRc:= R.ExitCode;
  FCtxMarked:= ParaFree(R.Both);
  R:= T5S2.Spawn(['context', '--task', 'modify provenance.HandWritten', '--db', Db, '--format', 'md'], FWork);
  FCtxHandRc:= R.ExitCode;
  FCtxHand:= ParaFree(R.Both);
  FBytes1:= TFile.ReadAllBytes(Target);
  TFX.Index(Src, Db, FWork);
  TD2.Apply(Target, Db, FWork);
  FBytes2:= TFile.ReadAllBytes(Target);
  FNonAscii:= 0;
  for var L: string in TFile.ReadAllLines(Target) do
    if L.TrimLeft.StartsWith('///') and TRegEx.IsMatch(L, '[^\x00-\x7F]') then
      Inc(FNonAscii);
end;

procedure TDLT5as2ProvenanceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5as2ProvenanceTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLT5as2ProvenanceTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLT5as2ProvenanceTest.MarkedDeclFound;
begin
  Assert.AreNotEqual('', FMarked, 'Marked decl or its block not found');
end;

procedure TDLT5as2ProvenanceTest.MarkedParamCarriesType;
begin
  var ParamLine: string:= '';
  for var L: string in FLines do
    if L.Contains('<param name="AText">') then
    begin
      ParamLine:= L;
      Break;
    end;
  Assert.IsTrue(ParamLine.Contains('<param name="AText"><!-- drag-lint:auto type -->const string</param>'), ParamLine);
end;

procedure TDLT5as2ProvenanceTest.MarkedReturnsFound;
begin
  Assert.AreNotEqual('', FReturnsLine, TD2.Flat(FMarked));
end;

procedure TDLT5as2ProvenanceTest.MarkedReturnsOneMarker;
begin
  Assert.AreEqual(1, TRegEx.Matches(FReturnsLine, TRegEx.Escape(MARK)).Count, FReturnsLine);
end;

procedure TDLT5as2ProvenanceTest.MarkedReturnsMarkerAfterTag;
begin
  Assert.IsTrue(FReturnsLine.Contains('<returns>' + MARK), FReturnsLine);
end;

procedure TDLT5as2ProvenanceTest.HandDeclFound;
begin
  Assert.AreNotEqual('', FHand, 'HandWritten decl or its block not found');
end;

procedure TDLT5as2ProvenanceTest.HandSummaryVerbatim;
begin
  Assert.AreEqual(1, CountLine('/// <summary>Hand-written and must survive verbatim.</summary>'), 'summary line count');
end;

procedure TDLT5as2ProvenanceTest.HandReturnsVerbatim;
begin
  Assert.AreEqual(1, CountLine(HAND_RETURNS), 'returns line count');
end;

procedure TDLT5as2ProvenanceTest.HandNoMarker;
begin
  Assert.IsFalse(FHand.Contains(MARK), TD2.Flat(FHand));
end;

procedure TDLT5as2ProvenanceTest.HandNotDuplicated;
begin
  Assert.IsFalse(TRegEx.IsMatch(FHand, 'Returns:\s*Observed: this is hand-written'), TD2.Flat(FHand));
end;

procedure TDLT5as2ProvenanceTest.ContextMarkedExitsZero;
begin
  Assert.AreEqual(0, FCtxMarkedRc, 'context exit');
end;

procedure TDLT5as2ProvenanceTest.ContextNoMarkLeak;
begin
  Assert.IsTrue(FCtxMarked.Contains('**Returns:**'), 'control: the context bundle carries the Returns line: ' + FCtxMarked);
  Assert.IsFalse(FCtxMarked.Contains('drag-lint:auto'), FCtxMarked);
end;

procedure TDLT5as2ProvenanceTest.ContextCleanReturns;
begin
  Assert.IsTrue(TRegEx.IsMatch(FCtxMarked, '\*\*Returns:\*\* (?:[^'#10']*-- )?Observed: Length\(AText\)\.'), FCtxMarked);
end;

procedure TDLT5as2ProvenanceTest.ContextRemarksFacts;
begin
  Assert.IsTrue(TRegEx.IsMatch(FCtxMarked, '\*\*Remarks:\*\* Calls: provenance\.Touch'), FCtxMarked);
end;

procedure TDLT5as2ProvenanceTest.ContextHandExitsZero;
begin
  Assert.AreEqual(0, FCtxHandRc, 'context exit');
end;

procedure TDLT5as2ProvenanceTest.ContextHandNoMarkLeak;
begin
  Assert.IsTrue(FCtxHand.Contains('**Returns:**') or FCtxHand.Contains('HandWritten'), 'control: the context bundle is not empty: ' + FCtxHand);
  Assert.IsFalse(FCtxHand.Contains('drag-lint:auto'), FCtxHand);
end;

procedure TDLT5as2ProvenanceTest.IdempotentSecondApply;
begin
  Assert.IsTrue(T5S2.SameBytes(FBytes1, FBytes2), 'file changed by the second apply');
end;

procedure TDLT5as2ProvenanceTest.DocLinesAscii;
begin
  Assert.AreEqual(0, FNonAscii, 'non-ASCII /// lines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2ProvenanceTest);

end.
