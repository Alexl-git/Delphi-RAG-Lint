unit DLT.T5as2.HarvestBoundary;

/// <summary>Auto-Document phase 3: harvest boundaries. A harvested summary comes from the comment block adjacent to the declaration, a note naming a symbol of another unit goes to remarks while a local or single-cased word does not demote, source comments are copied not moved, and ownership handover of a harvested paragraph keeps exactly one human copy.</summary>
/// <remarks>Twin of tests\autodoc$RUNNER (34 checks -> 34 tests, one scenario recorded once in SetupFixture through TD2Rec). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.Doc2.Util;

type
  /// <summary>run_doc_p3_harvest_boundary.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@485e -- REVIEWED 2026-12-07 DTEST5A: one fixture class twins one runner; its checks are the class surface
  [Category('t5as2')]
  TDLT5as2HarvestBoundaryTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
    procedure Expect(const pKey: string);
  public
    /// <summary>Stages the fixture and runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>PRECONDITION: the fixture carries no /// line before the apply</summary>
    [Test] procedure PreNoTripleSlash;
    /// <summary>PRECONDITION: both comment blocks are present</summary>
    [Test] procedure PreBothBlocks;
    /// <summary>PRECONDITION: exactly one blank source line separates the two blocks</summary>
    [Test] procedure PreOneBlankSeparates;
    /// <summary>CONTROL: SourceStampString is declared in the other unit</summary>
    [Test] procedure ControlForeignDeclared;
    /// <summary>CONTROL: LocalHelper is declared in this unit</summary>
    [Test] procedure ControlLocalDeclared;
    /// <summary>CONTROL: Backup resolves in the other unit</summary>
    [Test] procedure ControlBackupOther;
    /// <summary>BlockBoundary resolved to an interface declaration line</summary>
    [Test] procedure BlockBoundaryLocated;
    /// <summary>BlockBoundary rendered a doc block at all</summary>
    [Test] procedure BlockBoundaryRendered;
    /// <summary>ForeignNote resolved to an interface declaration line</summary>
    [Test] procedure ForeignNoteLocated;
    /// <summary>ForeignNote rendered a doc block at all</summary>
    [Test] procedure ForeignNoteRendered;
    /// <summary>LocalMention resolved to an interface declaration line</summary>
    [Test] procedure LocalMentionLocated;
    /// <summary>LocalMention rendered a doc block at all</summary>
    [Test] procedure LocalMentionRendered;
    /// <summary>PlainProse resolved to an interface declaration line</summary>
    [Test] procedure PlainProseLocated;
    /// <summary>PlainProse rendered a doc block at all</summary>
    [Test] procedure PlainProseRendered;
    /// <summary>OwnershipHandover resolved to an interface declaration line</summary>
    [Test] procedure OwnershipHandoverLocated;
    /// <summary>OwnershipHandover rendered a doc block at all</summary>
    [Test] procedure OwnershipHandoverRendered;
    /// <summary>BOUNDARY: the summary is the lower block's prose</summary>
    [Test] procedure BoundarySummaryLower;
    /// <summary>BOUNDARY: the upper block appears nowhere in the emitted doc block</summary>
    [Test] procedure BoundaryUpperAbsent;
    /// <summary>D-5: the foreign-symbol note is not the summary</summary>
    [Test] procedure ForeignNotSummary;
    /// <summary>D-5: it is not discarded, it is in remarks</summary>
    [Test] procedure ForeignInRemarks;
    /// <summary>D-5 conservatism: a summary naming a symbol in its own unit keeps its summary</summary>
    [Test] procedure LocalKeepsSummary;
    /// <summary>D-5 conservatism: a single-cased English word that is also a foreign symbol does not demote</summary>
    [Test] procedure PlainWordNotDemoted;
    /// <summary>COPY: the upper original // line is still present</summary>
    [Test] procedure CopyUpper;
    /// <summary>COPY: the lower original // line is still present</summary>
    [Test] procedure CopyLower;
    /// <summary>COPY: the foreign-note original // line is still present</summary>
    [Test] procedure CopyForeign;
    /// <summary>COPY: the Backup original // line is still present</summary>
    [Test] procedure CopyBackup;
    /// <summary>IDEMPOTENT: a second apply is byte-identical</summary>
    [Test] procedure SecondApplyIdentical;
    /// <summary>D-1 (setup): the harvested paragraph is present once and carries its marker</summary>
    [Test] procedure HandoverSetup;
    /// <summary>D-1: after the ownership handover the paragraph appears exactly once</summary>
    [Test] procedure HandoverOnce;
    /// <summary>D-1 (de-vacuator): the human's copy survives</summary>
    [Test] procedure HandoverNotDeleted;
    /// <summary>D-1: the surviving copy is unmarked</summary>
    [Test] procedure HandoverUnmarked;
    /// <summary>ENCODING: the applied file is strict 7-bit ASCII</summary>
    [Test] procedure EncodingAscii;
    /// <summary>ENCODING: the applied file has no bare LF</summary>
    [Test] procedure EncodingCrlf;
    /// <summary>PREFIX: every line of every emitted doc region begins with ///</summary>
    [Test] procedure PrefixEveryLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.T5as2.Common,
  DLT.WorkDir;

const
  ORIG_UPPER = '^// This note belongs to the section ABOVE and is not BlockBoundary''s comment\.$';
  ORIG_LOWER = '^// Real prose that must become the summary\.$';
  ORIG_FOREIGN = '^// SourceStampString used to live here\. It MOVED to harvest_boundary_other so$';
  ORIG_BACKUP = '^// Backup happens before the copy step\. The first word is an ordinary English$';
  ADOPT_PHRASE = 'A second paragraph that a human adopts';

function CountMatching(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

function Flat(const pBlock: string): string;
begin
  Result:= pBlock.Replace(#10, ' | ');
end;

procedure TDLT5as2HarvestBoundaryTest.Expect(const pKey: string);
begin
  Assert.IsTrue(FRec.Passed(pKey), FRec.Detail(pKey));
end;

procedure TDLT5as2HarvestBoundaryTest.SetupFixture;
begin
  FRec:= TD2Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5as2harvestbnd', ['tests\autodoc\fixtures\docp3\harvest_boundary.pas', 'tests\autodoc\fixtures\docp3\harvest_boundary_other.pas'], Src);
  var Tgt: string:= TPath.Combine(Src, 'harvest_boundary.pas');
  var Db: string:= TPath.Combine(FWork, 'h.sqlite');
  TFX.Index(Src, Db, FWork);
  var Pre: TArray<string>:= TFile.ReadAllLines(Tgt);
  FRec.Check('PreNoTripleSlash', CountMatching(Pre, '^\s*///') = 0);
  var IUpper: Integer:= -1;
  var ILower: Integer:= -1;
  for var I: Integer:= 0 to High(Pre) do
  begin
    if TRegEx.IsMatch(Pre[I], '^// This note belongs to the section ABOVE') then
      IUpper:= I;
    if TRegEx.IsMatch(Pre[I], '^// Real prose that must become the summary\.$') then
      ILower:= I;
  end;
  FRec.Check('PreBothBlocks', (IUpper >= 0) and (ILower > IUpper), 'upper=' + IntToStr(IUpper) + ' lower=' + IntToStr(ILower));
  FRec.Check('PreOneBlankSeparates', (ILower > 1) and (Pre[ILower - 1].Trim = '') and (Pre[ILower - 2].Trim <> ''));
  FRec.Check('ControlForeignDeclared', T5S2.DeclFile(Db, 'SourceStampString', FWork) = 'harvest_boundary_other.pas', 'file=' + T5S2.DeclFile(Db, 'SourceStampString', FWork));
  FRec.Check('ControlLocalDeclared', T5S2.DeclFile(Db, 'LocalHelper', FWork) = 'harvest_boundary.pas', 'file=' + T5S2.DeclFile(Db, 'LocalHelper', FWork));
  FRec.Check('ControlBackupOther', T5S2.DeclFile(Db, 'Backup', FWork) = 'harvest_boundary_other.pas', 'file=' + T5S2.DeclFile(Db, 'Backup', FWork));
  TD2.Apply(Tgt, Db, FWork);
  var Md5One: string:= TD2.Md5(Tgt);
  TFX.Index(Src, Db, FWork);
  var Lines: TArray<string>:= TFile.ReadAllLines(Tgt);
  var Names: TArray<string>:= ['BlockBoundary', 'ForeignNote', 'LocalMention', 'PlainProse', 'OwnershipHandover'];
  var Blk: array[0..4] of string;
  for var I: Integer:= 0 to 4 do  // dl:ok magic-literal@c2b9 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  begin
    var Ln: Integer:= TD2.DeclLine(Db, Names[I], FWork);
    FRec.Check(Names[I] + 'Located', Ln > 0, 'line=' + IntToStr(Ln));
    Blk[I]:= TD2.BlockAtLine(Lines, Ln);
    FRec.Check(Names[I] + 'Rendered', Blk[I].Contains('///'), Flat(Blk[I]));
  end;
  FRec.Check('BoundarySummaryLower', T5S2.SummaryOf(Blk[0]) = 'Real prose that must become the summary.', 'got=[' + T5S2.SummaryOf(Blk[0]) + ']');
  FRec.Check('BoundaryUpperAbsent', T5S2.CountPhrase(Blk[0], 'This note belongs to the section ABOVE') = 0, Flat(Blk[0]));
  FRec.Check('ForeignNotSummary', T5S2.SummaryOf(Blk[1]) = '', 'got=[' + T5S2.SummaryOf(Blk[1]) + ']');
  FRec.Check('ForeignInRemarks', Blk[1].Contains('<remarks>') and (T5S2.CountPhrase(Blk[1], 'SourceStampString used to live here.') = 1), Flat(Blk[1]));
  FRec.Check('LocalKeepsSummary', TRegEx.IsMatch(T5S2.SummaryOf(Blk[2]), '^LocalHelper does the actual work'), 'got=[' + T5S2.SummaryOf(Blk[2]) + ']');
  FRec.Check('PlainWordNotDemoted', TRegEx.IsMatch(T5S2.SummaryOf(Blk[3]), '^Backup happens before the copy step'), 'got=[' + T5S2.SummaryOf(Blk[3]) + ']');
  FRec.Check('CopyUpper', CountMatching(Lines, ORIG_UPPER) = 1);
  FRec.Check('CopyLower', CountMatching(Lines, ORIG_LOWER) = 1);
  FRec.Check('CopyForeign', CountMatching(Lines, ORIG_FOREIGN) = 1);
  FRec.Check('CopyBackup', CountMatching(Lines, ORIG_BACKUP) = 1);
  TD2.Apply(Tgt, Db, FWork);
  FRec.Check('SecondApplyIdentical', Md5One = TD2.Md5(Tgt), 'md5_1=' + Md5One + ' md5_2=' + TD2.Md5(Tgt));

  var Before: TArray<string>:= TFile.ReadAllLines(Tgt);
  FRec.Check('HandoverSetup', CountMatching(Before, 'drag-lint:auto -->' + ADOPT_PHRASE) = 1, 'hits=' + IntToStr(CountMatching(Before, 'drag-lint:auto -->' + ADOPT_PHRASE)));
  var Edited: TArray<string>:= Copy(Before);
  for var I: Integer:= 0 to High(Edited) do
    Edited[I]:= TRegEx.Replace(Edited[I], '<!-- drag-lint:auto -->(' + ADOPT_PHRASE + ')', '$1');
  TFile.WriteAllText(Tgt, string.Join(#13#10, Edited) + #13#10, TEncoding.ASCII);
  TFX.Index(Src, Db, FWork);
  TD2.Apply(Tgt, Db, FWork);
  TFX.Index(Src, Db, FWork);
  var Lines3: TArray<string>:= TFile.ReadAllLines(Tgt);
  var Blk3: string:= TD2.BlockAtLine(Lines3, TD2.DeclLine(Db, 'OwnershipHandover', FWork));
  FRec.Check('HandoverOnce', T5S2.CountPhrase(Blk3, ADOPT_PHRASE) = 1, 'count=' + IntToStr(T5S2.CountPhrase(Blk3, ADOPT_PHRASE)) + ' blk=[' + Flat(Blk3) + ']');
  FRec.Check('HandoverNotDeleted', T5S2.CountPhrase(Blk3, ADOPT_PHRASE) >= 1, Flat(Blk3));
  FRec.Check('HandoverUnmarked', not Blk3.Contains('<!-- drag-lint:auto -->A second paragraph'), Flat(Blk3));
  FRec.Check('EncodingAscii', TD2.IsAscii(Tgt));
  FRec.Check('EncodingCrlf', TD2.IsCrlf(Tgt));
  var Bad: string:= '';
  for var L: string in Lines3 do
    if TRegEx.IsMatch(L, 'drag-lint:auto|</summary>|</remarks>') and not TRegEx.IsMatch(L, '^\s*///') then
      Bad:= Bad + L + ' | ';
  FRec.Check('PrefixEveryLine', Bad = '', Bad);
end;

procedure TDLT5as2HarvestBoundaryTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as2HarvestBoundaryTest.PreNoTripleSlash;
begin
  Expect('PreNoTripleSlash');
end;

procedure TDLT5as2HarvestBoundaryTest.PreBothBlocks;
begin
  Expect('PreBothBlocks');
end;

procedure TDLT5as2HarvestBoundaryTest.PreOneBlankSeparates;
begin
  Expect('PreOneBlankSeparates');
end;

procedure TDLT5as2HarvestBoundaryTest.ControlForeignDeclared;
begin
  Expect('ControlForeignDeclared');
end;

procedure TDLT5as2HarvestBoundaryTest.ControlLocalDeclared;
begin
  Expect('ControlLocalDeclared');
end;

procedure TDLT5as2HarvestBoundaryTest.ControlBackupOther;
begin
  Expect('ControlBackupOther');
end;

procedure TDLT5as2HarvestBoundaryTest.BlockBoundaryLocated;
begin
  Expect('BlockBoundaryLocated');
end;

procedure TDLT5as2HarvestBoundaryTest.BlockBoundaryRendered;
begin
  Expect('BlockBoundaryRendered');
end;

procedure TDLT5as2HarvestBoundaryTest.ForeignNoteLocated;
begin
  Expect('ForeignNoteLocated');
end;

procedure TDLT5as2HarvestBoundaryTest.ForeignNoteRendered;
begin
  Expect('ForeignNoteRendered');
end;

procedure TDLT5as2HarvestBoundaryTest.LocalMentionLocated;
begin
  Expect('LocalMentionLocated');
end;

procedure TDLT5as2HarvestBoundaryTest.LocalMentionRendered;
begin
  Expect('LocalMentionRendered');
end;

procedure TDLT5as2HarvestBoundaryTest.PlainProseLocated;
begin
  Expect('PlainProseLocated');
end;

procedure TDLT5as2HarvestBoundaryTest.PlainProseRendered;
begin
  Expect('PlainProseRendered');
end;

procedure TDLT5as2HarvestBoundaryTest.OwnershipHandoverLocated;
begin
  Expect('OwnershipHandoverLocated');
end;

procedure TDLT5as2HarvestBoundaryTest.OwnershipHandoverRendered;
begin
  Expect('OwnershipHandoverRendered');
end;

procedure TDLT5as2HarvestBoundaryTest.BoundarySummaryLower;
begin
  Expect('BoundarySummaryLower');
end;

procedure TDLT5as2HarvestBoundaryTest.BoundaryUpperAbsent;
begin
  Expect('BoundaryUpperAbsent');
end;

procedure TDLT5as2HarvestBoundaryTest.ForeignNotSummary;
begin
  Expect('ForeignNotSummary');
end;

procedure TDLT5as2HarvestBoundaryTest.ForeignInRemarks;
begin
  Expect('ForeignInRemarks');
end;

procedure TDLT5as2HarvestBoundaryTest.LocalKeepsSummary;
begin
  Expect('LocalKeepsSummary');
end;

procedure TDLT5as2HarvestBoundaryTest.PlainWordNotDemoted;
begin
  Expect('PlainWordNotDemoted');
end;

procedure TDLT5as2HarvestBoundaryTest.CopyUpper;
begin
  Expect('CopyUpper');
end;

procedure TDLT5as2HarvestBoundaryTest.CopyLower;
begin
  Expect('CopyLower');
end;

procedure TDLT5as2HarvestBoundaryTest.CopyForeign;
begin
  Expect('CopyForeign');
end;

procedure TDLT5as2HarvestBoundaryTest.CopyBackup;
begin
  Expect('CopyBackup');
end;

procedure TDLT5as2HarvestBoundaryTest.SecondApplyIdentical;
begin
  Expect('SecondApplyIdentical');
end;

procedure TDLT5as2HarvestBoundaryTest.HandoverSetup;
begin
  Expect('HandoverSetup');
end;

procedure TDLT5as2HarvestBoundaryTest.HandoverOnce;
begin
  Expect('HandoverOnce');
end;

procedure TDLT5as2HarvestBoundaryTest.HandoverNotDeleted;
begin
  Expect('HandoverNotDeleted');
end;

procedure TDLT5as2HarvestBoundaryTest.HandoverUnmarked;
begin
  Expect('HandoverUnmarked');
end;

procedure TDLT5as2HarvestBoundaryTest.EncodingAscii;
begin
  Expect('EncodingAscii');
end;

procedure TDLT5as2HarvestBoundaryTest.EncodingCrlf;
begin
  Expect('EncodingCrlf');
end;

procedure TDLT5as2HarvestBoundaryTest.PrefixEveryLine;
begin
  Expect('PrefixEveryLine');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2HarvestBoundaryTest);

end.
