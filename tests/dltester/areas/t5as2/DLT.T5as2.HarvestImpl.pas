unit DLT.T5as2.HarvestImpl;

/// <summary>Auto-Document phase 3: harvest from the implementation side. Prose above an implementation becomes the summary when the interface has none, the interface comment wins when both exist, a hand-written summary is untouched, no /// is written into the implementation section, and a second apply is a no-op.</summary>
/// <remarks>Twin of tests\autodoc$RUNNER (16 checks -> 16 tests, one scenario recorded once in SetupFixture through TD2Rec). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.Doc2.Util;

type
  /// <summary>run_doc_p3_harvest_impl.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as2')]
  TDLT5as2HarvestImplTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
    procedure Expect(const pKey: string);
  public
    /// <summary>Stages the fixture and runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>PRECONDITION: exactly one /// line before the apply (HandWins' hand-written summary)</summary>
    [Test] procedure PreconditionOneTripleSlash;
    /// <summary>PRECONDITION: ImplOnly has no comment above its interface declaration</summary>
    [Test] procedure PreconditionImplOnlyNoComment;
    /// <summary>PRECONDITION: all three implementation-side // comments are present</summary>
    [Test] procedure PreconditionThreeImplComments;
    /// <summary>1. ImplOnly's interface declaration was located</summary>
    [Test] procedure ImplOnlyLocated;
    /// <summary>1. ImplOnly's summary is the implementation-side prose, promoted onto the declaration</summary>
    [Test] procedure ImplOnlySummary;
    /// <summary>1. the summary is marked engine-owned</summary>
    [Test] procedure ImplOnlyMarked;
    /// <summary>2. BothSides takes the interface-side comment</summary>
    [Test] procedure BothSidesInterfaceWins;
    /// <summary>2. BothSides did not take the implementation-side comment</summary>
    [Test] procedure BothSidesNotImpl;
    /// <summary>3. HandWins keeps its hand-written summary</summary>
    [Test] procedure HandWinsSummary;
    /// <summary>3. the summary is not marked</summary>
    [Test] procedure HandWinsUnmarked;
    /// <summary>3. the implementation-side comment did not leak in</summary>
    [Test] procedure HandWinsNoLeak;
    /// <summary>4. all three implementation-side // comments survive verbatim</summary>
    [Test] procedure ImplCommentsSurvive;
    /// <summary>4. the interface-side // comment survives too</summary>
    [Test] procedure InterfaceCommentSurvives;
    /// <summary>5. the implementation section was located</summary>
    [Test] procedure ImplSectionLocated;
    /// <summary>5. no /// line anywhere in the implementation section</summary>
    [Test] procedure NoTripleSlashInImpl;
    /// <summary>6. a second apply is byte-identical</summary>
    [Test] procedure SecondApplyIdentical;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.T5as2.Common,
  DLT.WorkDir;

function CountMatching(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

procedure TDLT5as2HarvestImplTest.Expect(const pKey: string);
begin
  Assert.IsTrue(FRec.Passed(pKey), FRec.Detail(pKey));
end;

procedure TDLT5as2HarvestImplTest.SetupFixture;
begin
  FRec:= TD2Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5as2harvestimpl', ['tests\autodoc\fixtures\docp3\harvest_impl.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'harvest_impl.pas');
  var Db: string:= TPath.Combine(FWork, 'h.sqlite');
  TFX.Index(Src, Db, FWork);
  var Pre: TArray<string>:= TFile.ReadAllLines(Target);
  FRec.Check('PreconditionOneTripleSlash', CountMatching(Pre, '^\s*///') = 1);
  var EarlyImplOnly: Boolean:= False;
  for var I: Integer:= 0 to High(Pre) do
    if (I + 1 < 14) and TRegEx.IsMatch(Pre[I], '^// .*ImplOnly') then  // dl:ok magic-literal@fdc0 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
      EarlyImplOnly:= True;
  FRec.Check('PreconditionImplOnlyNoComment', not EarlyImplOnly);
  FRec.Check('PreconditionThreeImplComments', CountMatching(Pre, '^// Implementation-side') = 3);  // dl:ok magic-literal@04c2 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  TD2.Apply(Target, Db, FWork);
  var Md5One: string:= TD2.Md5(Target);
  TFX.Index(Src, Db, FWork);
  var Post: TArray<string>:= TFile.ReadAllLines(Target);
  var LnImplOnly: Integer:= TD2.DeclLine(Db, 'ImplOnly', FWork);
  FRec.Check('ImplOnlyLocated', LnImplOnly > 0, 'line=' + IntToStr(LnImplOnly));
  var BlkImplOnly: string:= TD2.BlockAtLine(Post, LnImplOnly);
  FRec.Check('ImplOnlySummary', T5S2.SummaryOf(BlkImplOnly) = 'Implementation-side prose for ImplOnly.', 'summary=''' + T5S2.SummaryOf(BlkImplOnly) + '''');
  FRec.Check('ImplOnlyMarked', T5S2.SummaryMarked(BlkImplOnly), BlkImplOnly);
  var BlkBoth: string:= TD2.BlockAtLine(Post, TD2.DeclLine(Db, 'BothSides', FWork));
  FRec.Check('BothSidesInterfaceWins', T5S2.SummaryOf(BlkBoth) = 'Interface-side prose wins.', 'summary=''' + T5S2.SummaryOf(BlkBoth) + '''');
  FRec.Check('BothSidesNotImpl', not TRegEx.IsMatch(BlkBoth, 'must LOSE', [roIgnoreCase]), BlkBoth);
  var BlkHand: string:= TD2.BlockAtLine(Post, TD2.DeclLine(Db, 'HandWins', FWork));
  FRec.Check('HandWinsSummary', T5S2.SummaryOf(BlkHand) = 'Hand-written and authoritative.', 'summary=''' + T5S2.SummaryOf(BlkHand) + '''');
  FRec.Check('HandWinsUnmarked', not T5S2.SummaryMarked(BlkHand), BlkHand);
  FRec.Check('HandWinsNoLeak', not TRegEx.IsMatch(BlkHand, 'must lose', [roIgnoreCase]), BlkHand);
  FRec.Check('ImplCommentsSurvive', CountMatching(Post, '^// Implementation-side') = 3, 'found=' + IntToStr(CountMatching(Post, '^// Implementation-side')));  // dl:ok magic-literal@ead9 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  FRec.Check('InterfaceCommentSurvives', CountMatching(Post, '^// Interface-side prose wins\.') = 1);
  var ImplIdx: Integer:= 0;
  for var I: Integer:= 0 to High(Post) do
    if TRegEx.IsMatch(Post[I], '^implementation') then
    begin
      ImplIdx:= I + 1;
      Break;
    end;
  FRec.Check('ImplSectionLocated', ImplIdx > 0, 'line=' + IntToStr(ImplIdx));
  var ImplTriple: Integer:= 0;
  for var I: Integer:= ImplIdx to High(Post) do
    if TRegEx.IsMatch(Post[I], '^\s*///') then
      Inc(ImplTriple);
  FRec.Check('NoTripleSlashInImpl', ImplTriple = 0, 'found=' + IntToStr(ImplTriple));
  TD2.Apply(Target, Db, FWork);
  FRec.Check('SecondApplyIdentical', Md5One = TD2.Md5(Target));
end;

procedure TDLT5as2HarvestImplTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as2HarvestImplTest.PreconditionOneTripleSlash;
begin
  Expect('PreconditionOneTripleSlash');
end;

procedure TDLT5as2HarvestImplTest.PreconditionImplOnlyNoComment;
begin
  Expect('PreconditionImplOnlyNoComment');
end;

procedure TDLT5as2HarvestImplTest.PreconditionThreeImplComments;
begin
  Expect('PreconditionThreeImplComments');
end;

procedure TDLT5as2HarvestImplTest.ImplOnlyLocated;
begin
  Expect('ImplOnlyLocated');
end;

procedure TDLT5as2HarvestImplTest.ImplOnlySummary;
begin
  Expect('ImplOnlySummary');
end;

procedure TDLT5as2HarvestImplTest.ImplOnlyMarked;
begin
  Expect('ImplOnlyMarked');
end;

procedure TDLT5as2HarvestImplTest.BothSidesInterfaceWins;
begin
  Expect('BothSidesInterfaceWins');
end;

procedure TDLT5as2HarvestImplTest.BothSidesNotImpl;
begin
  Expect('BothSidesNotImpl');
end;

procedure TDLT5as2HarvestImplTest.HandWinsSummary;
begin
  Expect('HandWinsSummary');
end;

procedure TDLT5as2HarvestImplTest.HandWinsUnmarked;
begin
  Expect('HandWinsUnmarked');
end;

procedure TDLT5as2HarvestImplTest.HandWinsNoLeak;
begin
  Expect('HandWinsNoLeak');
end;

procedure TDLT5as2HarvestImplTest.ImplCommentsSurvive;
begin
  Expect('ImplCommentsSurvive');
end;

procedure TDLT5as2HarvestImplTest.InterfaceCommentSurvives;
begin
  Expect('InterfaceCommentSurvives');
end;

procedure TDLT5as2HarvestImplTest.ImplSectionLocated;
begin
  Expect('ImplSectionLocated');
end;

procedure TDLT5as2HarvestImplTest.NoTripleSlashInImpl;
begin
  Expect('NoTripleSlashInImpl');
end;

procedure TDLT5as2HarvestImplTest.SecondApplyIdentical;
begin
  Expect('SecondApplyIdentical');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2HarvestImplTest);

end.
