unit DLT.T5as2.Guards;

/// <summary>Auto-Document phase 3: guards. Hand-written content beside an unterminated or stray fence, an unfenced remarks, an aborting line, a decayed fence and a second since tag survives apply; decayed facts are cleaned; three apply cycles converge and every symbol settles to unchanged.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_guards.ps1 (47 checks -> 47 tests, one scenario recorded once in SetupFixture through TD2Rec). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.Doc2.Util;

type
  /// <summary>run_doc_p3_guards.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@0e52 -- REVIEWED 2026-12-07 DTEST5A: one fixture class twins one runner; its checks are the class surface
  [Category('t5as2')]
  TDLT5as2GuardsTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
    procedure Expect(const pKey: string);
  public
    /// <summary>Stages the fixture and runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>FIXTURE: both D5 doc blocks were located</summary>
    [Test] procedure FixtureD5Located;
    /// <summary>FIXTURE D5/unterminated: AUTO_BEGIN and no AUTO_END</summary>
    [Test] procedure FixtureUntermFence;
    /// <summary>FIXTURE D5/unterminated: the hand-written line sits after the AUTO_BEGIN</summary>
    [Test] procedure FixtureUntermHandAfter;
    /// <summary>FIXTURE D5/stray-END: exactly one hand-written value line</summary>
    [Test] procedure FixtureStrayOneValue;
    /// <summary>FIXTURE D5/stray-END: that line carries both an AUTO_END and an AUTO_MARK</summary>
    [Test] procedure FixtureStrayBothMarks;
    /// <summary>FIXTURE D5/stray-END: no AUTO_BEGIN</summary>
    [Test] procedure FixtureStrayNoBegin;
    /// <summary>FIXTURE: the other four doc blocks were located</summary>
    [Test] procedure FixtureOtherFour;
    /// <summary>FIXTURE minor 1: the unfenced remarks block has no fence and no marker</summary>
    [Test] procedure FixtureUnfencedBare;
    /// <summary>cycle 1: index exits 0</summary>
    [Test] procedure Cycle1Index;
    /// <summary>cycle 1: document apply exits 0</summary>
    [Test] procedure Cycle1Apply;
    /// <summary>cycle 2: index exits 0</summary>
    [Test] procedure Cycle2Index;
    /// <summary>cycle 2: document apply exits 0</summary>
    [Test] procedure Cycle2Apply;
    /// <summary>cycle 3: index exits 0</summary>
    [Test] procedure Cycle3Index;
    /// <summary>cycle 3: document apply exits 0</summary>
    [Test] procedure Cycle3Apply;
    /// <summary>converges: md5 identical across all 3 apply cycles</summary>
    [Test] procedure Converges;
    /// <summary>D5 unterminated-fence arm: the hand-written value survives</summary>
    [Test] procedure UntermValueSurvives;
    /// <summary>D5 unterminated-fence arm: the whole doc block is byte-identical</summary>
    [Test] procedure UntermBlockIdentical;
    /// <summary>D5 stray-END arm: the hand-written value survives</summary>
    [Test] procedure StrayValueSurvives;
    /// <summary>D5 stray-END arm: the whole doc block is byte-identical</summary>
    [Test] procedure StrayBlockIdentical;
    /// <summary>T3f minor 1: the tail beside an unfenced remarks survives</summary>
    [Test] procedure UnfenceTailSurvives;
    /// <summary>T3f minor 1: the author's remarks prose survives exactly once</summary>
    [Test] procedure UnfenceProseOnce;
    /// <summary>T3f minor 1: no remarks fabricated beside the author's</summary>
    [Test] procedure UnfenceNoFabricated;
    /// <summary>T3f minor 3: the innocent value line survives another line's abort</summary>
    [Test] procedure BlastInnocentSurvives;
    /// <summary>T3f minor 3: the marked returns is regenerated from the mined case</summary>
    [Test] procedure BlastReturnsRegenerated;
    /// <summary>T3f minor 3: exactly one returns</summary>
    [Test] procedure BlastOneReturns;
    /// <summary>T3f minor 3 (disclosed): the offending line's own hand tail is dropped</summary>
    [Test] procedure BlastHandTailDropped;
    /// <summary>D12 the hand-written value beside a decayed fence survives</summary>
    [Test] procedure DecayedValueSurvives;
    /// <summary>D12 the decayed fact naming a non-existent caller is cleaned</summary>
    [Test] procedure DecayedFactCleaned;
    /// <summary>D12 the block was edited</summary>
    [Test] procedure DecayedBlockEdited;
    /// <summary>D11 the first since survives</summary>
    [Test] procedure SinceFirstSurvives;
    /// <summary>D11 the second since survives</summary>
    [Test] procedure SinceSecondSurvives;
    /// <summary>D11 each since appears exactly once</summary>
    [Test] procedure SinceEachOnce;
    /// <summary>D11 the hand-written summary is untouched</summary>
    [Test] procedure SinceSummaryUntouched;
    /// <summary>re-index before the settled-action check exits 0</summary>
    [Test] procedure ReindexExitsZero;
    /// <summary>UnterminatedFenceHandProse: document --qname exits 0</summary>
    [Test] procedure QUnterminatedExit;
    /// <summary>settled: UnterminatedFenceHandProse reports unchanged with 0 edits</summary>
    [Test] procedure QUnterminatedSettled;
    /// <summary>StrayFenceEndHandProse: document --qname exits 0</summary>
    [Test] procedure QStrayExit;
    /// <summary>settled: StrayFenceEndHandProse reports unchanged with 0 edits</summary>
    [Test] procedure QStraySettled;
    /// <summary>ValueBesideDecayedFence: document --qname exits 0</summary>
    [Test] procedure QDecayedExit;
    /// <summary>settled: ValueBesideDecayedFence reports unchanged with 0 edits</summary>
    [Test] procedure QDecayedSettled;
    /// <summary>UnfencedRemarksTail: document --qname exits 0</summary>
    [Test] procedure QUnfencedExit;
    /// <summary>settled: UnfencedRemarksTail reports unchanged with 0 edits</summary>
    [Test] procedure QUnfencedSettled;
    /// <summary>AbortBlastRadius: document --qname exits 0</summary>
    [Test] procedure QBlastExit;
    /// <summary>settled: AbortBlastRadius reports unchanged with 0 edits</summary>
    [Test] procedure QBlastSettled;
    /// <summary>TwoSinceTags: document --qname exits 0</summary>
    [Test] procedure QSinceExit;
    /// <summary>settled: TwoSinceTags reports unchanged with 0 edits</summary>
    [Test] procedure QSinceSettled;
    /// <summary>every byte written back is 7-bit ASCII</summary>
    [Test] procedure EncodingAscii;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Process,
  DLT.WorkDir;

const
  AUTO_BEGIN = '<!-- drag-lint:auto BEGIN -->';
  AUTO_MARK = '<!-- drag-lint:auto -->';
  AUTO_END = '<!-- drag-lint:auto END -->';
  PAT_UNTERM = '^function UnterminatedFenceHandProse: Integer;';
  PAT_STRAY = '^function StrayFenceEndHandProse: Integer;';
  PAT_DECAYED = '^procedure ValueBesideDecayedFence;';
  PAT_UNFENCE = '^procedure UnfencedRemarksTail;';
  PAT_BLAST = '^function AbortBlastRadius: Integer;';
  PAT_SINCE = '^procedure TwoSinceTags;';

function BlockOf(const pFile, pPattern: string): string;
begin
  Result:= TD2.BlockAbove(TFile.ReadAllLines(pFile), pPattern);
end;

function CountOf(const pText, pLiteral: string): Integer;
begin
  Result:= TRegEx.Matches(pText, TRegEx.Escape(pLiteral)).Count;
end;

function LineIndex(const pBlock, pNeedle: string): Integer;
begin
  Result:= -1;
  var Ls: TArray<string>:= pBlock.Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pNeedle) then
      Exit(I);
end;

procedure TDLT5as2GuardsTest.Expect(const pKey: string);
begin
  Assert.IsTrue(FRec.Passed(pKey), FRec.Detail(pKey));
end;

procedure TDLT5as2GuardsTest.SetupFixture;
begin
  FRec:= TD2Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5as2guards', ['tests\autodoc\fixtures\docp3\guards.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'guards.pas');
  var Db: string:= TPath.Combine(FWork, 'q.sqlite');
  var UntermBefore: string:= BlockOf(Target, PAT_UNTERM);
  var StrayBefore: string:= BlockOf(Target, PAT_STRAY);
  FRec.Check('FixtureD5Located', (UntermBefore <> '') and (StrayBefore <> ''));
  FRec.Check('FixtureUntermFence', UntermBefore.Contains(AUTO_BEGIN) and not UntermBefore.Contains(AUTO_END));
  var BIdx: Integer:= LineIndex(UntermBefore, AUTO_BEGIN);
  var VIdx: Integer:= LineIndex(UntermBefore, '<value>');
  FRec.Check('FixtureUntermHandAfter', (BIdx >= 0) and (VIdx > BIdx), 'beginIdx=' + IntToStr(BIdx) + ' valueIdx=' + IntToStr(VIdx));
  var StrayValues: Integer:= 0;
  var StrayBoth: Boolean:= False;
  for var L: string in StrayBefore.Split([#10]) do
    if L.Contains('<value>') then
    begin
      Inc(StrayValues);
      StrayBoth:= L.Contains(AUTO_END) and L.Contains(AUTO_MARK);
    end;
  FRec.Check('FixtureStrayOneValue', StrayValues = 1);
  FRec.Check('FixtureStrayBothMarks', (StrayValues = 1) and StrayBoth);
  FRec.Check('FixtureStrayNoBegin', not StrayBefore.Contains(AUTO_BEGIN));
  var DecayedBefore: string:= BlockOf(Target, PAT_DECAYED);
  var UnfenceBefore: string:= BlockOf(Target, PAT_UNFENCE);
  var BlastBefore: string:= BlockOf(Target, PAT_BLAST);
  var SinceBefore: string:= BlockOf(Target, PAT_SINCE);
  FRec.Check('FixtureOtherFour', (DecayedBefore <> '') and (UnfenceBefore <> '') and (BlastBefore <> '') and (SinceBefore <> ''));
  FRec.Check('FixtureUnfencedBare', (UnfenceBefore <> '') and not UnfenceBefore.Contains(AUTO_BEGIN) and not UnfenceBefore.Contains(AUTO_MARK));

  var Md5s: array[1..3] of string;
  for var Cycle: Integer:= 1 to 3 do  // dl:ok magic-literal@00d8 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  begin
    FRec.Check('Cycle' + IntToStr(Cycle) + 'Index', TFX.Index(Src, Db, FWork).ExitCode = 0);
    FRec.Check('Cycle' + IntToStr(Cycle) + 'Apply', TFX.Document(['document', '--unit', Target, '--db', Db, '--stubs', '--apply', '--json'], FWork).ExitCode = 0);
    Md5s[Cycle]:= TD2.Md5(Target);
  end;
  FRec.Check('Converges', (Md5s[1] = Md5s[2]) and (Md5s[2] = Md5s[3]), Md5s[1] + ' ' + Md5s[2] + ' ' + Md5s[3]);

  var UntermAfter: string:= BlockOf(Target, PAT_UNTERM);
  FRec.Check('UntermValueSurvives', UntermAfter.Contains('<value>Hand-written after an unterminated fence; must survive.</value>'), UntermAfter);
  FRec.Check('UntermBlockIdentical', UntermAfter = UntermBefore, UntermAfter);
  var StrayAfter: string:= BlockOf(Target, PAT_STRAY);
  FRec.Check('StrayValueSurvives', StrayAfter.Contains('<value>Hand-written beside a stray END; must survive.</value>'), StrayAfter);
  FRec.Check('StrayBlockIdentical', StrayAfter = StrayBefore, StrayAfter);
  var UnfenceAfter: string:= BlockOf(Target, PAT_UNFENCE);
  FRec.Check('UnfenceTailSurvives', UnfenceAfter.Contains('<value>tail value</value>'), UnfenceAfter);
  FRec.Check('UnfenceProseOnce', CountOf(UnfenceAfter, 'Plain hand prose, no fence, no marker.') = 1, UnfenceAfter);
  FRec.Check('UnfenceNoFabricated', TRegEx.Matches(UnfenceAfter, '<remarks[ >]').Count = 1, UnfenceAfter);
  var BlastAfter: string:= BlockOf(Target, PAT_BLAST);
  FRec.Check('BlastInnocentSurvives', BlastAfter.Contains('<value>Innocent unmodeled tag; must survive another line''s abort.</value>'), BlastAfter);
  FRec.Check('BlastReturnsRegenerated', BlastAfter.Contains('<returns><!-- drag-lint:auto -->Integer -- Observed: 42.</returns>'), BlastAfter);
  FRec.Check('BlastOneReturns', CountOf(BlastAfter, '<returns>') = 1, BlastAfter);
  FRec.Check('BlastHandTailDropped', (BlastAfter <> '') and not BlastAfter.Contains('hand tail'), BlastAfter);
  var DecayedAfter: string:= BlockOf(Target, PAT_DECAYED);
  FRec.Check('DecayedValueSurvives', DecayedAfter.Contains('<value>Unmodeled tag beside a decayed fence; must survive.</value>'), DecayedAfter);
  FRec.Check('DecayedFactCleaned', (DecayedAfter <> '') and not DecayedAfter.Contains('Called from: guards.NoSuchCallerAnyMore'), DecayedAfter);
  FRec.Check('DecayedBlockEdited', DecayedAfter <> DecayedBefore);
  var SinceAfter: string:= BlockOf(Target, PAT_SINCE);
  FRec.Check('SinceFirstSurvives', SinceAfter.Contains('<since>1.0</since>'), SinceAfter);
  FRec.Check('SinceSecondSurvives', SinceAfter.Contains('<since>2.0</since>'), SinceAfter);
  FRec.Check('SinceEachOnce', (CountOf(SinceAfter, '<since>1.0</since>') = 1) and (CountOf(SinceAfter, '<since>2.0</since>') = 1), SinceAfter);
  FRec.Check('SinceSummaryUntouched', SinceAfter.Contains('<summary>Two since tags; the parser models only one.</summary>'), SinceAfter);

  FRec.Check('ReindexExitsZero', TFX.Index(Src, Db, FWork).ExitCode = 0);
  var Names: TArray<string>:= ['Unterminated', 'Stray', 'Decayed', 'Unfenced', 'Blast', 'Since'];
  var Qnames: TArray<string>:= ['guards.UnterminatedFenceHandProse', 'guards.StrayFenceEndHandProse', 'guards.ValueBesideDecayedFence',
    'guards.UnfencedRemarksTail', 'guards.AbortBlastRadius', 'guards.TwoSinceTags'];
  for var I: Integer:= 0 to 5 do  // dl:ok magic-literal@c816 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  begin
    var J: TDLProcResult:= TFX.Document(['document', '--qname', Qnames[I], '--db', Db, '--json'], FWork);
    FRec.Check('Q' + Names[I] + 'Exit', J.ExitCode = 0, J.StdOut);
    FRec.Check('Q' + Names[I] + 'Settled', J.StdOut.Contains('"action":"unchanged"') and TRegEx.IsMatch(J.StdOut, '"edits":0[,}]'), J.StdOut);
  end;
  FRec.Check('EncodingAscii', TD2.IsAscii(Target));
end;

procedure TDLT5as2GuardsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as2GuardsTest.FixtureD5Located;
begin
  Expect('FixtureD5Located');
end;

procedure TDLT5as2GuardsTest.FixtureUntermFence;
begin
  Expect('FixtureUntermFence');
end;

procedure TDLT5as2GuardsTest.FixtureUntermHandAfter;
begin
  Expect('FixtureUntermHandAfter');
end;

procedure TDLT5as2GuardsTest.FixtureStrayOneValue;
begin
  Expect('FixtureStrayOneValue');
end;

procedure TDLT5as2GuardsTest.FixtureStrayBothMarks;
begin
  Expect('FixtureStrayBothMarks');
end;

procedure TDLT5as2GuardsTest.FixtureStrayNoBegin;
begin
  Expect('FixtureStrayNoBegin');
end;

procedure TDLT5as2GuardsTest.FixtureOtherFour;
begin
  Expect('FixtureOtherFour');
end;

procedure TDLT5as2GuardsTest.FixtureUnfencedBare;
begin
  Expect('FixtureUnfencedBare');
end;

procedure TDLT5as2GuardsTest.Cycle1Index;
begin
  Expect('Cycle1Index');
end;

procedure TDLT5as2GuardsTest.Cycle1Apply;
begin
  Expect('Cycle1Apply');
end;

procedure TDLT5as2GuardsTest.Cycle2Index;
begin
  Expect('Cycle2Index');
end;

procedure TDLT5as2GuardsTest.Cycle2Apply;
begin
  Expect('Cycle2Apply');
end;

procedure TDLT5as2GuardsTest.Cycle3Index;
begin
  Expect('Cycle3Index');
end;

procedure TDLT5as2GuardsTest.Cycle3Apply;
begin
  Expect('Cycle3Apply');
end;

procedure TDLT5as2GuardsTest.Converges;
begin
  Expect('Converges');
end;

procedure TDLT5as2GuardsTest.UntermValueSurvives;
begin
  Expect('UntermValueSurvives');
end;

procedure TDLT5as2GuardsTest.UntermBlockIdentical;
begin
  Expect('UntermBlockIdentical');
end;

procedure TDLT5as2GuardsTest.StrayValueSurvives;
begin
  Expect('StrayValueSurvives');
end;

procedure TDLT5as2GuardsTest.StrayBlockIdentical;
begin
  Expect('StrayBlockIdentical');
end;

procedure TDLT5as2GuardsTest.UnfenceTailSurvives;
begin
  Expect('UnfenceTailSurvives');
end;

procedure TDLT5as2GuardsTest.UnfenceProseOnce;
begin
  Expect('UnfenceProseOnce');
end;

procedure TDLT5as2GuardsTest.UnfenceNoFabricated;
begin
  Expect('UnfenceNoFabricated');
end;

procedure TDLT5as2GuardsTest.BlastInnocentSurvives;
begin
  Expect('BlastInnocentSurvives');
end;

procedure TDLT5as2GuardsTest.BlastReturnsRegenerated;
begin
  Expect('BlastReturnsRegenerated');
end;

procedure TDLT5as2GuardsTest.BlastOneReturns;
begin
  Expect('BlastOneReturns');
end;

procedure TDLT5as2GuardsTest.BlastHandTailDropped;
begin
  Expect('BlastHandTailDropped');
end;

procedure TDLT5as2GuardsTest.DecayedValueSurvives;
begin
  Expect('DecayedValueSurvives');
end;

procedure TDLT5as2GuardsTest.DecayedFactCleaned;
begin
  Expect('DecayedFactCleaned');
end;

procedure TDLT5as2GuardsTest.DecayedBlockEdited;
begin
  Expect('DecayedBlockEdited');
end;

procedure TDLT5as2GuardsTest.SinceFirstSurvives;
begin
  Expect('SinceFirstSurvives');
end;

procedure TDLT5as2GuardsTest.SinceSecondSurvives;
begin
  Expect('SinceSecondSurvives');
end;

procedure TDLT5as2GuardsTest.SinceEachOnce;
begin
  Expect('SinceEachOnce');
end;

procedure TDLT5as2GuardsTest.SinceSummaryUntouched;
begin
  Expect('SinceSummaryUntouched');
end;

procedure TDLT5as2GuardsTest.ReindexExitsZero;
begin
  Expect('ReindexExitsZero');
end;

procedure TDLT5as2GuardsTest.QUnterminatedExit;
begin
  Expect('QUnterminatedExit');
end;

procedure TDLT5as2GuardsTest.QUnterminatedSettled;
begin
  Expect('QUnterminatedSettled');
end;

procedure TDLT5as2GuardsTest.QStrayExit;
begin
  Expect('QStrayExit');
end;

procedure TDLT5as2GuardsTest.QStraySettled;
begin
  Expect('QStraySettled');
end;

procedure TDLT5as2GuardsTest.QDecayedExit;
begin
  Expect('QDecayedExit');
end;

procedure TDLT5as2GuardsTest.QDecayedSettled;
begin
  Expect('QDecayedSettled');
end;

procedure TDLT5as2GuardsTest.QUnfencedExit;
begin
  Expect('QUnfencedExit');
end;

procedure TDLT5as2GuardsTest.QUnfencedSettled;
begin
  Expect('QUnfencedSettled');
end;

procedure TDLT5as2GuardsTest.QBlastExit;
begin
  Expect('QBlastExit');
end;

procedure TDLT5as2GuardsTest.QBlastSettled;
begin
  Expect('QBlastSettled');
end;

procedure TDLT5as2GuardsTest.QSinceExit;
begin
  Expect('QSinceExit');
end;

procedure TDLT5as2GuardsTest.QSinceSettled;
begin
  Expect('QSinceSettled');
end;

procedure TDLT5as2GuardsTest.EncodingAscii;
begin
  Expect('EncodingAscii');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2GuardsTest);

end.
