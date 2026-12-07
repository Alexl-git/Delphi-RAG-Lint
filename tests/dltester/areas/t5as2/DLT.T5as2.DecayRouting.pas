unit DLT.T5as2.DecayRouting;

/// <summary>Auto-Document phase 3: decay routing. Quoted facts blocks (N5/N7), empty and attributed remarks (N6, T3f), and decayed callers (N4) are repaired by apply, converge over three cycles, and are recoverable with strip.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_decayrouting.ps1 (44 checks -> 44 tests, one scenario recorded once in SetupFixture through TD2Rec). Category t5as2. Two KNOWN GAP checks pin today's behaviour on purpose, as the runner does.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.Doc2.Util;

type
  /// <summary>run_doc_p3_decayrouting.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@ab3d -- REVIEWED 2026-12-07 DTEST5A: one fixture class twins one runner; its checks are the class surface
  [Category('t5as2')]
  TDLT5as2DecayRoutingTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
    procedure Expect(const pKey: string);
  public
    /// <summary>Stages the fixture and runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>FIXTURE: the N5 and N7 doc blocks were located</summary>
    [Test] procedure FixtureBlocksLocated;
    /// <summary>FIXTURE: N5 quotes .pas and N7 quotes .pos</summary>
    [Test] procedure FixtureQuoteSpelling;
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
    /// <summary>N5: the verbatim quote no longer suppresses the insert</summary>
    [Test] procedure N5Repaired;
    /// <summary>N5: exactly one facts fence, the engine's own</summary>
    [Test] procedure N5OneFence;
    /// <summary>N5: exactly one remarks element</summary>
    [Test] procedure N5OneRemarks;
    /// <summary>N7 control: changing one character of the quote restores the insert</summary>
    [Test] procedure N7Control;
    /// <summary>N7: the marked near-miss quote is regenerated, the .pos spelling is gone</summary>
    [Test] procedure N7BogusGone;
    /// <summary>N7: the engine's own block was added with the real file name</summary>
    [Test] procedure N7EngineBlockAdded;
    /// <summary>N7: exactly one fence on this symbol</summary>
    [Test] procedure N7OneFence;
    /// <summary>N7 DISCRIMINATION: existing region at least as long as the block to insert</summary>
    [Test] procedure N7Discrimination;
    /// <summary>N6: exactly one remarks element after convergence</summary>
    [Test] procedure N6OneRemarks;
    /// <summary>N6: the remarks consumer sees the facts</summary>
    [Test] procedure N6FactsVisible;
    /// <summary>N6: no stray empty remarks line survives</summary>
    [Test] procedure N6NoEmptyRemarks;
    /// <summary>T3f minor 4: the attributed remarks survives</summary>
    [Test] procedure T3fAttributedSurvives;
    /// <summary>T3f minor 4: a facts block was written</summary>
    [Test] procedure T3fFactsWritten;
    /// <summary>T3f minor 4 KNOWN GAP pinned: author remarks emitted before the facts block</summary>
    [Test] procedure T3fKnownGapOrder;
    /// <summary>N4 (a) index exits 0</summary>
    [Test] procedure N4aIndex;
    /// <summary>N4 (a) apply exits 0</summary>
    [Test] procedure N4aApply;
    /// <summary>N4 (a) one caller: a facts block names it</summary>
    [Test] procedure N4aOneCaller;
    /// <summary>N4 (a) exactly one fence so far</summary>
    [Test] procedure N4aOneFence;
    /// <summary>N4 FIXTURE: both extra-caller markers are present</summary>
    [Test] procedure N4FixtureMarkers;
    /// <summary>N4 (b) index exits 0</summary>
    [Test] procedure N4bIndex;
    /// <summary>N4 (b) apply exits 0</summary>
    [Test] procedure N4bApply;
    /// <summary>N4 (b): the single block is repaired to name both callers</summary>
    [Test] procedure N4bRepairedSingle;
    /// <summary>N4 (b) FIXTURE: block (a) had exactly one Called-from line</summary>
    [Test] procedure N4bOneCallerLine;
    /// <summary>N4 (b): the stale one-caller line is gone</summary>
    [Test] procedure N4bStaleGone;
    /// <summary>N4 (c) FIXTURE: the extra caller is gone from the source</summary>
    [Test] procedure N4cFixtureGone;
    /// <summary>N4 (c) index exits 0</summary>
    [Test] procedure N4cIndex;
    /// <summary>N4 (c) document --qname exits 0</summary>
    [Test] procedure N4cQnameExit;
    /// <summary>N4 (c): the engine detects the decayed fact and offers a repair</summary>
    [Test] procedure N4cDetected;
    /// <summary>N4 (c): the stale caller stays on disk without --apply</summary>
    [Test] procedure N4cStillOnDisk;
    /// <summary>N4: --apply repairs the decayed block</summary>
    [Test] procedure N4cApplyRepairs;
    /// <summary>N4 (d) strip apply exits 0</summary>
    [Test] procedure N4dStripExit;
    /// <summary>N4 recovery: strip removes the stale fact</summary>
    [Test] procedure N4dStripStale;
    /// <summary>N4 recovery: strip removes every engine block</summary>
    [Test] procedure N4dStripEvery;
    /// <summary>N4 KNOWN GAP pinned: the author's empty remarks does not survive apply then strip</summary>
    [Test] procedure N4dKnownGap;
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
  PAT_EXACT = '^procedure QuotedBlockExact;';
  PAT_NEAR = '^procedure QuotedBlockNearMiss;';
  PAT_SIB = '^procedure EmptyRemarksSibling;';
  PAT_ATTR = '^procedure AttributedRemarksOrder;';
  PAT_DECAY = '^procedure DecayAddThenRemove;';
  FENCE = 'drag-lint:auto BEGIN';
  CRLF = #13#10;
  EXTRA_IMPL = 'procedure ExtraCallerOfDecay;' + CRLF + 'begin' + CRLF + '  DecayAddThenRemove;' + CRLF + 'end;';

function BlockOf(const pFile, pPattern: string): string;
begin
  Result:= TD2.BlockAbove(TFile.ReadAllLines(pFile), pPattern);
end;

function CountOf(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

function LinesOfBlock(const pBlock: string): TArray<string>;
begin
  Result:= pBlock.Split([#10]);
end;

function CalledFromLines(const pBlock: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in LinesOfBlock(pBlock) do
    if L.Contains('Called from:') then
      Result:= Result + [L];
end;

procedure TDLT5as2DecayRoutingTest.Expect(const pKey: string);
begin
  Assert.IsTrue(FRec.Passed(pKey), FRec.Detail(pKey));
end;

procedure TDLT5as2DecayRoutingTest.SetupFixture;
begin
  FRec:= TD2Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5as2decayrouting', ['tests\autodoc\fixtures\docp3\decayrouting.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'decayrouting.pas');
  var Db: string:= TPath.Combine(FWork, 'q.sqlite');
  var ExactBefore: string:= BlockOf(Target, PAT_EXACT);
  var NearBefore: string:= BlockOf(Target, PAT_NEAR);
  FRec.Check('FixtureBlocksLocated', (ExactBefore <> '') and (NearBefore <> ''));
  FRec.Check('FixtureQuoteSpelling', ExactBefore.Contains('(decayrouting.pas)') and NearBefore.Contains('(decayrouting.pos)'));
  var Md5s: array[1..3] of string;
  for var Cycle: Integer:= 1 to 3 do  // dl:ok magic-literal@00d8 -- REVIEWED 2026-12-07 DTEST5A: expected line number / count copied from the runner check it twins
  begin
    FRec.Check('Cycle' + IntToStr(Cycle) + 'Index', TFX.Index(Src, Db, FWork).ExitCode = 0);
    FRec.Check('Cycle' + IntToStr(Cycle) + 'Apply', TFX.Document(['document', '--unit', Target, '--db', Db, '--stubs', '--apply', '--json'], FWork).ExitCode = 0);
    Md5s[Cycle]:= TD2.Md5(Target);
  end;
  FRec.Check('Converges', (Md5s[1] = Md5s[2]) and (Md5s[2] = Md5s[3]), Md5s[1] + ' ' + Md5s[2] + ' ' + Md5s[3]);

  var ExactAfter: string:= BlockOf(Target, PAT_EXACT);
  FRec.Check('N5Repaired', (ExactAfter <> '') and (ExactAfter <> ExactBefore));
  FRec.Check('N5OneFence', (CountOf(ExactAfter, FENCE) = 1) and ExactAfter.Contains('Called from: decayrouting.CallsQuotedBlockExact (decayrouting.pas)'), ExactAfter);
  FRec.Check('N5OneRemarks', CountOf(ExactAfter, '<remarks[ >]') = 1, ExactAfter);
  var NearAfter: string:= BlockOf(Target, PAT_NEAR);
  FRec.Check('N7Control', (NearAfter <> '') and (NearAfter <> NearBefore));
  FRec.Check('N7BogusGone', (NearAfter <> '') and not NearAfter.Contains('(decayrouting.pos)'), NearAfter);
  FRec.Check('N7EngineBlockAdded', NearAfter.Contains('Called from: decayrouting.CallsQuotedBlockNearMiss (decayrouting.pas)'), NearAfter);
  FRec.Check('N7OneFence', (NearAfter <> '') and (CountOf(NearAfter, FENCE) = 1), NearAfter);
  var SibAfter: string:= BlockOf(Target, PAT_SIB);
  var EngineBlockLines: Integer:= Length(LinesOfBlock(SibAfter)) - 1;
  var NearBeforeLines: Integer:= Length(LinesOfBlock(NearBefore));
  FRec.Check('N7Discrimination', (EngineBlockLines >= 1) and (NearBeforeLines >= EngineBlockLines), 'existing=' + IntToStr(NearBeforeLines) + ' engineBlock=' + IntToStr(EngineBlockLines));
  FRec.Check('N6OneRemarks', (SibAfter <> '') and (CountOf(SibAfter, '<remarks[ >]') = 1), SibAfter);
  FRec.Check('N6FactsVisible', SibAfter.Contains('Called from: decayrouting.CallsEmptyRemarksSibling (decayrouting.pas)'), SibAfter);
  var EmptyRemarks: Boolean:= False;
  for var L: string in LinesOfBlock(SibAfter) do
    if L.Trim = '/// <remarks></remarks>' then
      EmptyRemarks:= True;
  FRec.Check('N6NoEmptyRemarks', (SibAfter <> '') and not EmptyRemarks, SibAfter);
  var AttrAfter: string:= BlockOf(Target, PAT_ATTR);
  FRec.Check('T3fAttributedSurvives', AttrAfter.Contains('<remarks xml:lang="en">Attributed remarks prose must survive.</remarks>'), AttrAfter);
  FRec.Check('T3fFactsWritten', AttrAfter.Contains(FENCE), AttrAfter);
  var AttrIdx: Integer:= if AttrAfter <> '' then AttrAfter.IndexOf('<remarks xml:lang="en">') else -1;
  var FactsIdx: Integer:= if AttrAfter <> '' then AttrAfter.IndexOf(FENCE) else -1;
  FRec.Check('T3fKnownGapOrder', (AttrIdx >= 0) and (FactsIdx > AttrIdx), 'authorAt=' + IntToStr(AttrIdx) + ' factsAt=' + IntToStr(FactsIdx));
  FRec.Check('EncodingAscii', TD2.IsAscii(Target));

  // N4: decay of a caller fact, on a second copy of the fixture
  var Src2: string;
  var Work2: string:= TFX.Stage('t5as2decayrouting4', ['tests\autodoc\fixtures\docp3\decayrouting.pas'], Src2);
  try
    var T2: string:= TPath.Combine(Src2, 'decayrouting.pas');
    var D2: string:= TPath.Combine(Work2, 'q.sqlite');
    FRec.Check('N4aIndex', TFX.Index(Src2, D2, Work2).ExitCode = 0);
    FRec.Check('N4aApply', TFX.Document(['document', '--unit', T2, '--db', D2, '--stubs', '--apply', '--json'], Work2).ExitCode = 0);
    var DecayA: string:= BlockOf(T2, PAT_DECAY);
    FRec.Check('N4aOneCaller', DecayA.Contains('Called from: decayrouting.CallsDecayAddThenRemove'), DecayA);
    FRec.Check('N4aOneFence', (DecayA <> '') and (CountOf(DecayA, FENCE) = 1), DecayA);
    var Txt: string:= TFile.ReadAllText(T2);
    FRec.Check('N4FixtureMarkers', Txt.Contains('// N4-EXTRA-CALLER-DECL') and Txt.Contains('// N4-EXTRA-CALLER-IMPL'));
    Txt:= Txt.Replace('// N4-EXTRA-CALLER-DECL', 'procedure ExtraCallerOfDecay;');
    Txt:= Txt.Replace('// N4-EXTRA-CALLER-IMPL', EXTRA_IMPL);
    TFile.WriteAllText(T2, Txt, TEncoding.ASCII);
    FRec.Check('N4bIndex', TFX.Index(Src2, D2, Work2).ExitCode = 0);
    FRec.Check('N4bApply', TFX.Document(['document', '--unit', T2, '--db', D2, '--stubs', '--apply', '--json'], Work2).ExitCode = 0);
    var DecayB: string:= BlockOf(T2, PAT_DECAY);
    FRec.Check('N4bRepairedSingle', DecayB.Contains('ExtraCallerOfDecay') and (CountOf(DecayB, FENCE) = 1), DecayB);
    var OneCaller: TArray<string>:= CalledFromLines(DecayA);
    FRec.Check('N4bOneCallerLine', Length(OneCaller) = 1);
    var StaleLeft: Integer:= 0;
    if Length(OneCaller) = 1 then
      for var L: string in LinesOfBlock(DecayB) do
        if L = OneCaller[0] then
          Inc(StaleLeft);
    FRec.Check('N4bStaleGone', (Length(OneCaller) = 1) and (StaleLeft = 0), DecayB);
    Txt:= TFile.ReadAllText(T2).Replace(EXTRA_IMPL, '').Replace('procedure ExtraCallerOfDecay;' + CRLF, '');
    TFile.WriteAllText(T2, Txt, TEncoding.ASCII);
    FRec.Check('N4cFixtureGone', not TFile.ReadAllText(T2).Contains('procedure ExtraCallerOfDecay'));
    FRec.Check('N4cIndex', TFX.Index(Src2, D2, Work2).ExitCode = 0);
    var J: TDLProcResult:= TFX.Document(['document', '--qname', 'decayrouting.DecayAddThenRemove', '--db', D2, '--json'], Work2);
    FRec.Check('N4cQnameExit', J.ExitCode = 0, J.StdOut);
    FRec.Check('N4cDetected', J.StdOut.Contains('"action":"extended"') and not TRegEx.IsMatch(J.StdOut, '"edits":0[,}]'), J.StdOut);
    FRec.Check('N4cStillOnDisk', BlockOf(T2, PAT_DECAY).Contains('ExtraCallerOfDecay'));
    TFX.Document(['document', '--unit', T2, '--db', D2, '--stubs', '--apply'], Work2);
    var DecayC2: string:= BlockOf(T2, PAT_DECAY);
    FRec.Check('N4cApplyRepairs', (DecayC2 <> '') and not DecayC2.Contains('ExtraCallerOfDecay') and DecayC2.Contains('Called from: decayrouting.CallsDecayAddThenRemove'), DecayC2);
    FRec.Check('N4dStripExit', TFX.Document(['document', '--unit', T2, '--db', D2, '--strip', '--apply'], Work2).ExitCode = 0);
    var DecayD: string:= BlockOf(T2, PAT_DECAY);
    FRec.Check('N4dStripStale', (DecayD = '') or not DecayD.Contains('ExtraCallerOfDecay'), DecayD);
    FRec.Check('N4dStripEvery', (DecayD = '') or not DecayD.Contains(FENCE), DecayD);
    FRec.Check('N4dKnownGap', DecayD = '', 'decayD=[' + DecayD + ']');
  finally
    TDLWorkDir.Drop(Work2);
  end;
end;

procedure TDLT5as2DecayRoutingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as2DecayRoutingTest.FixtureBlocksLocated;
begin
  Expect('FixtureBlocksLocated');
end;

procedure TDLT5as2DecayRoutingTest.FixtureQuoteSpelling;
begin
  Expect('FixtureQuoteSpelling');
end;

procedure TDLT5as2DecayRoutingTest.Cycle1Index;
begin
  Expect('Cycle1Index');
end;

procedure TDLT5as2DecayRoutingTest.Cycle1Apply;
begin
  Expect('Cycle1Apply');
end;

procedure TDLT5as2DecayRoutingTest.Cycle2Index;
begin
  Expect('Cycle2Index');
end;

procedure TDLT5as2DecayRoutingTest.Cycle2Apply;
begin
  Expect('Cycle2Apply');
end;

procedure TDLT5as2DecayRoutingTest.Cycle3Index;
begin
  Expect('Cycle3Index');
end;

procedure TDLT5as2DecayRoutingTest.Cycle3Apply;
begin
  Expect('Cycle3Apply');
end;

procedure TDLT5as2DecayRoutingTest.Converges;
begin
  Expect('Converges');
end;

procedure TDLT5as2DecayRoutingTest.N5Repaired;
begin
  Expect('N5Repaired');
end;

procedure TDLT5as2DecayRoutingTest.N5OneFence;
begin
  Expect('N5OneFence');
end;

procedure TDLT5as2DecayRoutingTest.N5OneRemarks;
begin
  Expect('N5OneRemarks');
end;

procedure TDLT5as2DecayRoutingTest.N7Control;
begin
  Expect('N7Control');
end;

procedure TDLT5as2DecayRoutingTest.N7BogusGone;
begin
  Expect('N7BogusGone');
end;

procedure TDLT5as2DecayRoutingTest.N7EngineBlockAdded;
begin
  Expect('N7EngineBlockAdded');
end;

procedure TDLT5as2DecayRoutingTest.N7OneFence;
begin
  Expect('N7OneFence');
end;

procedure TDLT5as2DecayRoutingTest.N7Discrimination;
begin
  Expect('N7Discrimination');
end;

procedure TDLT5as2DecayRoutingTest.N6OneRemarks;
begin
  Expect('N6OneRemarks');
end;

procedure TDLT5as2DecayRoutingTest.N6FactsVisible;
begin
  Expect('N6FactsVisible');
end;

procedure TDLT5as2DecayRoutingTest.N6NoEmptyRemarks;
begin
  Expect('N6NoEmptyRemarks');
end;

procedure TDLT5as2DecayRoutingTest.T3fAttributedSurvives;
begin
  Expect('T3fAttributedSurvives');
end;

procedure TDLT5as2DecayRoutingTest.T3fFactsWritten;
begin
  Expect('T3fFactsWritten');
end;

procedure TDLT5as2DecayRoutingTest.T3fKnownGapOrder;
begin
  Expect('T3fKnownGapOrder');
end;

procedure TDLT5as2DecayRoutingTest.N4aIndex;
begin
  Expect('N4aIndex');
end;

procedure TDLT5as2DecayRoutingTest.N4aApply;
begin
  Expect('N4aApply');
end;

procedure TDLT5as2DecayRoutingTest.N4aOneCaller;
begin
  Expect('N4aOneCaller');
end;

procedure TDLT5as2DecayRoutingTest.N4aOneFence;
begin
  Expect('N4aOneFence');
end;

procedure TDLT5as2DecayRoutingTest.N4FixtureMarkers;
begin
  Expect('N4FixtureMarkers');
end;

procedure TDLT5as2DecayRoutingTest.N4bIndex;
begin
  Expect('N4bIndex');
end;

procedure TDLT5as2DecayRoutingTest.N4bApply;
begin
  Expect('N4bApply');
end;

procedure TDLT5as2DecayRoutingTest.N4bRepairedSingle;
begin
  Expect('N4bRepairedSingle');
end;

procedure TDLT5as2DecayRoutingTest.N4bOneCallerLine;
begin
  Expect('N4bOneCallerLine');
end;

procedure TDLT5as2DecayRoutingTest.N4bStaleGone;
begin
  Expect('N4bStaleGone');
end;

procedure TDLT5as2DecayRoutingTest.N4cFixtureGone;
begin
  Expect('N4cFixtureGone');
end;

procedure TDLT5as2DecayRoutingTest.N4cIndex;
begin
  Expect('N4cIndex');
end;

procedure TDLT5as2DecayRoutingTest.N4cQnameExit;
begin
  Expect('N4cQnameExit');
end;

procedure TDLT5as2DecayRoutingTest.N4cDetected;
begin
  Expect('N4cDetected');
end;

procedure TDLT5as2DecayRoutingTest.N4cStillOnDisk;
begin
  Expect('N4cStillOnDisk');
end;

procedure TDLT5as2DecayRoutingTest.N4cApplyRepairs;
begin
  Expect('N4cApplyRepairs');
end;

procedure TDLT5as2DecayRoutingTest.N4dStripExit;
begin
  Expect('N4dStripExit');
end;

procedure TDLT5as2DecayRoutingTest.N4dStripStale;
begin
  Expect('N4dStripStale');
end;

procedure TDLT5as2DecayRoutingTest.N4dStripEvery;
begin
  Expect('N4dStripEvery');
end;

procedure TDLT5as2DecayRoutingTest.N4dKnownGap;
begin
  Expect('N4dKnownGap');
end;

procedure TDLT5as2DecayRoutingTest.EncodingAscii;
begin
  Expect('EncodingAscii');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2DecayRoutingTest);

end.
