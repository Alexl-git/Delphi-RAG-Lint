unit DLT.T5as2.HarvestDrift;

/// <summary>Auto-Document phase 3: harvest drift. A harvested marked summary is refreshed when its source comment changes, removed when the comment vanishes, never touched once a human owns it, and document --strip restores the pristine file byte for byte.</summary>
/// <remarks>Twin of tests\autodoc$RUNNER (37 checks -> 37 tests, one scenario recorded once in SetupFixture through TD2Rec). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.Doc2.Util;

type
  /// <summary>run_doc_p3_harvest_drift.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@93eb -- REVIEWED 2026-12-07 DTEST5A: one fixture class twins one runner; its checks are the class surface
  [Category('t5as2')]
  TDLT5as2HarvestDriftTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
    procedure Expect(const pKey: string);
  public
    /// <summary>Stages the fixture and runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>PRECONDITION: the fixture carries no /// line before the apply</summary>
    [Test] procedure PreNoTripleSlash;
    /// <summary>PRECONDITION: Drifting's source comment is the first-version prose</summary>
    [Test] procedure PreDriftingComment;
    /// <summary>PRECONDITION: Vanishing's source comment is present</summary>
    [Test] procedure PreVanishingComment;
    /// <summary>STEP 1: apply exits 0</summary>
    [Test] procedure Step1ApplyExitsZero;
    /// <summary>STEP 1: Drifting's summary is the harvested first-version prose</summary>
    [Test] procedure Step1DriftingSummary;
    /// <summary>STEP 1: Drifting's summary is marked</summary>
    [Test] procedure Step1DriftingMarked;
    /// <summary>STEP 1: Vanishing's summary is the harvested prose</summary>
    [Test] procedure Step1VanishingSummary;
    /// <summary>STEP 1: Vanishing's summary is marked</summary>
    [Test] procedure Step1VanishingMarked;
    /// <summary>STEP 1 (de-vacuator): Vanishing's block carries a facts fence</summary>
    [Test] procedure Step1VanishingFence;
    /// <summary>STEP 2: a second apply after a reindex is byte-identical</summary>
    [Test] procedure Step2SecondApplyIdentical;
    /// <summary>STEP 2: the harvested summary survived the second apply</summary>
    [Test] procedure Step2SummarySurvived;
    /// <summary>STEP 3: doc-drift reports ddHarvestDrift before the apply</summary>
    [Test] procedure Step3DriftReported;
    /// <summary>STEP 3: the finding names the text now in the doc</summary>
    [Test] procedure Step3NamesDocText;
    /// <summary>STEP 3: the finding names the text the source comment now yields</summary>
    [Test] procedure Step3NamesSourceText;
    /// <summary>STEP 3: the finding names the symbol</summary>
    [Test] procedure Step3NamesSymbol;
    /// <summary>STEP 3: the marked summary was refreshed to the new prose</summary>
    [Test] procedure Step3Refreshed;
    /// <summary>STEP 3: it is still marked after the refresh</summary>
    [Test] procedure Step3StillMarked;
    /// <summary>STEP 3: the drift clears once the refresh is applied</summary>
    [Test] procedure Step3DriftClears;
    /// <summary>STEP 3: the edited source // comment is still in the file</summary>
    [Test] procedure Step3SourceCommentKept;
    /// <summary>STEP 4: doc-drift reports ddHarvestDrift for the vanished source comment</summary>
    [Test] procedure Step4DriftReported;
    /// <summary>STEP 4: the finding names the summary about to be removed</summary>
    [Test] procedure Step4NamesSummary;
    /// <summary>STEP 4: Vanishing has no summary tag at all</summary>
    [Test] procedure Step4NoSummaryTag;
    /// <summary>STEP 4 (de-vacuator): the rest of Vanishing's block is still there</summary>
    [Test] procedure Step4RestOfBlock;
    /// <summary>STEP 4: the drift clears once the removal is applied</summary>
    [Test] procedure Step4DriftClears;
    /// <summary>STEP 4: Drifting is untouched by Vanishing's removal</summary>
    [Test] procedure Step4DriftingUntouched;
    /// <summary>STEP 5 (precondition): the summary is unmarked and reads the human text</summary>
    [Test] procedure Step5Precondition;
    /// <summary>STEP 5 (de-vacuator): the source // comment still yields a different harvest</summary>
    [Test] procedure Step5Devacuator;
    /// <summary>STEP 5: doc-drift does not report harvest drift on a hand-written summary</summary>
    [Test] procedure Step5NoDriftOnHand;
    /// <summary>STEP 5: the hand-written summary is untouched by the apply</summary>
    [Test] procedure Step5HandUntouched;
    /// <summary>STEP 5: and it is still unmarked</summary>
    [Test] procedure Step5StillUnmarked;
    /// <summary>STEP 6 (de-vacuator): the apply really changed the file</summary>
    [Test] procedure Step6ApplyChanged;
    /// <summary>STEP 6: --strip restores the file byte-for-byte</summary>
    [Test] procedure Step6StripRestores;
    /// <summary>STEP 6: the first original source comment survived the round trip</summary>
    [Test] procedure Step6FirstCommentKept;
    /// <summary>STEP 6: the second original source comment survived the round trip</summary>
    [Test] procedure Step6SecondCommentKept;
    /// <summary>ENCODING: the applied file is strict 7-bit ASCII</summary>
    [Test] procedure EncodingAscii;
    /// <summary>ENCODING: the applied file has no bare LF</summary>
    [Test] procedure EncodingCrlf;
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
  KIND_HARVEST = '"kind":"ddHarvestDrift"';

function CountEq(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if L = pText then
      Inc(Result);
end;

function Flat(const pBlock: string): string;
begin
  Result:= pBlock.Replace(#10, ' | ');
end;

function Drift(const pDb, pQname, pWork: string): string;
begin
  Result:= T5S2.Spawn(['doc-drift', '--qname', pQname, '--db', pDb, '--json'], pWork).StdOut;
end;

function BlockByName(const pDb, pPath, pName, pWork: string): string;
begin
  Result:= TD2.BlockAtLine(TFile.ReadAllLines(pPath), TD2.DeclLine(pDb, pName, pWork));
end;

procedure PutAscii(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

procedure TDLT5as2HarvestDriftTest.Expect(const pKey: string);
begin
  Assert.IsTrue(FRec.Passed(pKey), FRec.Detail(pKey));
end;

procedure TDLT5as2HarvestDriftTest.SetupFixture;
begin
  FRec:= TD2Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5as2harvestdrift', ['tests\autodoc\fixtures\docp3\harvest_drift.pas'], Src);
  var Tgt: string:= TPath.Combine(Src, 'harvest_drift.pas');
  var Db: string:= TPath.Combine(FWork, 'h.sqlite');
  var Pristine: TArray<Byte>:= TFile.ReadAllBytes(Tgt);
  FRec.Check('IndexExitsZero', TFX.Index(Src, Db, FWork).ExitCode = 0);
  var Pre: TArray<string>:= TFile.ReadAllLines(Tgt);
  var Slashes: Integer:= 0;
  for var L: string in Pre do
    if TRegEx.IsMatch(L, '^\s*///') then
      Inc(Slashes);
  FRec.Check('PreNoTripleSlash', Slashes = 0);
  FRec.Check('PreDriftingComment', CountEq(Pre, '// Original prose, first version.') = 1);
  FRec.Check('PreVanishingComment', CountEq(Pre, '// Prose that will be deleted.') = 1);

  FRec.Check('Step1ApplyExitsZero', TFX.Document(['document', '--unit', Tgt, '--db', Db, '--apply'], FWork).ExitCode = 0);
  TFX.Index(Src, Db, FWork);
  var BlkD: string:= BlockByName(Db, Tgt, 'Drifting', FWork);
  var BlkV: string:= BlockByName(Db, Tgt, 'Vanishing', FWork);
  FRec.Check('Step1DriftingSummary', T5S2.SummaryOf(BlkD) = 'Original prose, first version.', 'got=[' + T5S2.SummaryOf(BlkD) + ']');
  FRec.Check('Step1DriftingMarked', BlkD.Contains('<summary><!-- drag-lint:auto sum -->'), Flat(BlkD));
  FRec.Check('Step1VanishingSummary', T5S2.SummaryOf(BlkV) = 'Prose that will be deleted.', 'got=[' + T5S2.SummaryOf(BlkV) + ']');
  FRec.Check('Step1VanishingMarked', BlkV.Contains('<summary><!-- drag-lint:auto sum -->'), Flat(BlkV));
  FRec.Check('Step1VanishingFence', BlkV.Contains('drag-lint:auto BEGIN'), Flat(BlkV));
  var Md5Step1: string:= TD2.Md5(Tgt);
  TD2.Apply(Tgt, Db, FWork);
  TFX.Index(Src, Db, FWork);
  FRec.Check('Step2SecondApplyIdentical', TD2.Md5(Tgt) = Md5Step1, 'c1=' + Md5Step1 + ' c2=' + TD2.Md5(Tgt));
  FRec.Check('Step2SummarySurvived', T5S2.SummaryOf(BlockByName(Db, Tgt, 'Drifting', FWork)) = 'Original prose, first version.');

  PutAscii(Tgt, TRegEx.Replace(TFile.ReadAllText(Tgt), '(?m)^// Original prose, first version\.\r?$', '// Original prose, SECOND version.'));
  TFX.Index(Src, Db, FWork);
  var Drift3: string:= Drift(Db, 'harvest_drift.Drifting', FWork);
  FRec.Check('Step3DriftReported', Drift3.Contains(KIND_HARVEST), Drift3);
  FRec.Check('Step3NamesDocText', Drift3.Contains('Original prose, first version.'), Drift3);
  FRec.Check('Step3NamesSourceText', Drift3.Contains('Original prose, SECOND version.'), Drift3);
  FRec.Check('Step3NamesSymbol', Drift3.Contains('Drifting'), Drift3);
  TD2.Apply(Tgt, Db, FWork);
  TFX.Index(Src, Db, FWork);
  var BlkD3: string:= BlockByName(Db, Tgt, 'Drifting', FWork);
  FRec.Check('Step3Refreshed', T5S2.SummaryOf(BlkD3) = 'Original prose, SECOND version.', 'got=[' + T5S2.SummaryOf(BlkD3) + ']');
  FRec.Check('Step3StillMarked', BlkD3.Contains('<summary><!-- drag-lint:auto sum -->'), Flat(BlkD3));
  FRec.Check('Step3DriftClears', not Drift(Db, 'harvest_drift.Drifting', FWork).Contains(KIND_HARVEST), Drift(Db, 'harvest_drift.Drifting', FWork));
  FRec.Check('Step3SourceCommentKept', CountEq(TFile.ReadAllLines(Tgt), '// Original prose, SECOND version.') = 1);

  PutAscii(Tgt, TRegEx.Replace(TFile.ReadAllText(Tgt), '(?m)^// Prose that will be deleted\.\r?\n', ''));
  TFX.Index(Src, Db, FWork);
  var Drift4: string:= Drift(Db, 'harvest_drift.Vanishing', FWork);
  FRec.Check('Step4DriftReported', Drift4.Contains(KIND_HARVEST), Drift4);
  FRec.Check('Step4NamesSummary', Drift4.Contains('Prose that will be deleted.'), Drift4);
  TD2.Apply(Tgt, Db, FWork);
  TFX.Index(Src, Db, FWork);
  var BlkV4: string:= BlockByName(Db, Tgt, 'Vanishing', FWork);
  FRec.Check('Step4NoSummaryTag', not TRegEx.IsMatch(BlkV4, '<summary[ >]'), Flat(BlkV4));
  FRec.Check('Step4RestOfBlock', BlkV4.Contains('drag-lint:auto BEGIN'), Flat(BlkV4));
  FRec.Check('Step4DriftClears', not Drift(Db, 'harvest_drift.Vanishing', FWork).Contains(KIND_HARVEST), Drift(Db, 'harvest_drift.Vanishing', FWork));
  FRec.Check('Step4DriftingUntouched', T5S2.SummaryOf(BlockByName(Db, Tgt, 'Drifting', FWork)) = 'Original prose, SECOND version.');

  PutAscii(Tgt, TFile.ReadAllText(Tgt).Replace('<summary><!-- drag-lint:auto sum -->Original prose, SECOND version.</summary>', '<summary>Human owns this now.</summary>'));
  TFX.Index(Src, Db, FWork);
  var BlkD5Pre: string:= BlockByName(Db, Tgt, 'Drifting', FWork);
  FRec.Check('Step5Precondition', (T5S2.SummaryOf(BlkD5Pre) = 'Human owns this now.') and not T5S2.SummaryMarked(BlkD5Pre), Flat(BlkD5Pre));
  FRec.Check('Step5Devacuator', CountEq(TFile.ReadAllLines(Tgt), '// Original prose, SECOND version.') = 1);
  FRec.Check('Step5NoDriftOnHand', not Drift(Db, 'harvest_drift.Drifting', FWork).Contains(KIND_HARVEST), Drift(Db, 'harvest_drift.Drifting', FWork));
  TD2.Apply(Tgt, Db, FWork);
  TFX.Index(Src, Db, FWork);
  var BlkD5: string:= BlockByName(Db, Tgt, 'Drifting', FWork);
  FRec.Check('Step5HandUntouched', T5S2.SummaryOf(BlkD5) = 'Human owns this now.', 'got=[' + T5S2.SummaryOf(BlkD5) + ']');
  FRec.Check('Step5StillUnmarked', not T5S2.SummaryMarked(BlkD5), Flat(BlkD5));
  FRec.Check('EncodingAscii', TD2.IsAscii(Tgt));
  FRec.Check('EncodingCrlf', TD2.IsCrlf(Tgt));

  var Src2: string;
  var Work2: string:= TFX.Stage('t5as2harvestdrift2', [], Src2);
  try
    var Tgt2: string:= TPath.Combine(Src2, 'harvest_drift.pas');
    var Db2: string:= TPath.Combine(Work2, 'h.sqlite');
    TFile.WriteAllBytes(Tgt2, Pristine);
    TFX.Index(Src2, Db2, Work2);
    var Md5Pre: string:= TD2.Md5(Tgt2);
    TD2.Apply(Tgt2, Db2, Work2);
    TFX.Index(Src2, Db2, Work2);
    FRec.Check('Step6ApplyChanged', TD2.Md5(Tgt2) <> Md5Pre);
    TFX.Document(['document', '--unit', Tgt2, '--db', Db2, '--strip', '--apply'], Work2);
    FRec.Check('Step6StripRestores', TD2.Md5(Tgt2) = Md5Pre, 'pre=' + Md5Pre + ' post=' + TD2.Md5(Tgt2));
    var After: TArray<string>:= TFile.ReadAllLines(Tgt2);
    FRec.Check('Step6FirstCommentKept', CountEq(After, '// Original prose, first version.') = 1);
    FRec.Check('Step6SecondCommentKept', CountEq(After, '// Prose that will be deleted.') = 1);
  finally
    TDLWorkDir.Drop(Work2);
  end;
end;

procedure TDLT5as2HarvestDriftTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as2HarvestDriftTest.IndexExitsZero;
begin
  Expect('IndexExitsZero');
end;

procedure TDLT5as2HarvestDriftTest.PreNoTripleSlash;
begin
  Expect('PreNoTripleSlash');
end;

procedure TDLT5as2HarvestDriftTest.PreDriftingComment;
begin
  Expect('PreDriftingComment');
end;

procedure TDLT5as2HarvestDriftTest.PreVanishingComment;
begin
  Expect('PreVanishingComment');
end;

procedure TDLT5as2HarvestDriftTest.Step1ApplyExitsZero;
begin
  Expect('Step1ApplyExitsZero');
end;

procedure TDLT5as2HarvestDriftTest.Step1DriftingSummary;
begin
  Expect('Step1DriftingSummary');
end;

procedure TDLT5as2HarvestDriftTest.Step1DriftingMarked;
begin
  Expect('Step1DriftingMarked');
end;

procedure TDLT5as2HarvestDriftTest.Step1VanishingSummary;
begin
  Expect('Step1VanishingSummary');
end;

procedure TDLT5as2HarvestDriftTest.Step1VanishingMarked;
begin
  Expect('Step1VanishingMarked');
end;

procedure TDLT5as2HarvestDriftTest.Step1VanishingFence;
begin
  Expect('Step1VanishingFence');
end;

procedure TDLT5as2HarvestDriftTest.Step2SecondApplyIdentical;
begin
  Expect('Step2SecondApplyIdentical');
end;

procedure TDLT5as2HarvestDriftTest.Step2SummarySurvived;
begin
  Expect('Step2SummarySurvived');
end;

procedure TDLT5as2HarvestDriftTest.Step3DriftReported;
begin
  Expect('Step3DriftReported');
end;

procedure TDLT5as2HarvestDriftTest.Step3NamesDocText;
begin
  Expect('Step3NamesDocText');
end;

procedure TDLT5as2HarvestDriftTest.Step3NamesSourceText;
begin
  Expect('Step3NamesSourceText');
end;

procedure TDLT5as2HarvestDriftTest.Step3NamesSymbol;
begin
  Expect('Step3NamesSymbol');
end;

procedure TDLT5as2HarvestDriftTest.Step3Refreshed;
begin
  Expect('Step3Refreshed');
end;

procedure TDLT5as2HarvestDriftTest.Step3StillMarked;
begin
  Expect('Step3StillMarked');
end;

procedure TDLT5as2HarvestDriftTest.Step3DriftClears;
begin
  Expect('Step3DriftClears');
end;

procedure TDLT5as2HarvestDriftTest.Step3SourceCommentKept;
begin
  Expect('Step3SourceCommentKept');
end;

procedure TDLT5as2HarvestDriftTest.Step4DriftReported;
begin
  Expect('Step4DriftReported');
end;

procedure TDLT5as2HarvestDriftTest.Step4NamesSummary;
begin
  Expect('Step4NamesSummary');
end;

procedure TDLT5as2HarvestDriftTest.Step4NoSummaryTag;
begin
  Expect('Step4NoSummaryTag');
end;

procedure TDLT5as2HarvestDriftTest.Step4RestOfBlock;
begin
  Expect('Step4RestOfBlock');
end;

procedure TDLT5as2HarvestDriftTest.Step4DriftClears;
begin
  Expect('Step4DriftClears');
end;

procedure TDLT5as2HarvestDriftTest.Step4DriftingUntouched;
begin
  Expect('Step4DriftingUntouched');
end;

procedure TDLT5as2HarvestDriftTest.Step5Precondition;
begin
  Expect('Step5Precondition');
end;

procedure TDLT5as2HarvestDriftTest.Step5Devacuator;
begin
  Expect('Step5Devacuator');
end;

procedure TDLT5as2HarvestDriftTest.Step5NoDriftOnHand;
begin
  Expect('Step5NoDriftOnHand');
end;

procedure TDLT5as2HarvestDriftTest.Step5HandUntouched;
begin
  Expect('Step5HandUntouched');
end;

procedure TDLT5as2HarvestDriftTest.Step5StillUnmarked;
begin
  Expect('Step5StillUnmarked');
end;

procedure TDLT5as2HarvestDriftTest.Step6ApplyChanged;
begin
  Expect('Step6ApplyChanged');
end;

procedure TDLT5as2HarvestDriftTest.Step6StripRestores;
begin
  Expect('Step6StripRestores');
end;

procedure TDLT5as2HarvestDriftTest.Step6FirstCommentKept;
begin
  Expect('Step6FirstCommentKept');
end;

procedure TDLT5as2HarvestDriftTest.Step6SecondCommentKept;
begin
  Expect('Step6SecondCommentKept');
end;

procedure TDLT5as2HarvestDriftTest.EncodingAscii;
begin
  Expect('EncodingAscii');
end;

procedure TDLT5as2HarvestDriftTest.EncodingCrlf;
begin
  Expect('EncodingCrlf');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2HarvestDriftTest);

end.
