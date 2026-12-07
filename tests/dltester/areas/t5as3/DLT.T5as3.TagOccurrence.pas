unit DLT.T5as3.TagOccurrence;

/// <summary>Repeated and nested doc tags survive document --unit --apply (carried through verbatim, never duplicated or lifted), reach a fixed point in one cycle and round-trip through --strip (run_doc_p3_tagoccurrence.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_tagoccurrence.ps1: one test per runner Check (ids built from the shape name by the same functions the checks use). Every engine call is in-process. Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>Twelve shapes of tagoccurrence.pas, three apply cycles, then a strip (run_doc_p3_tagoccurrence.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3TagOccurrenceTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TagOccurrenceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util,
  DLT.T5as3.Common;

const
  SHAPE_NAMES: array[0..11] of string = ('NestedReturnsInDeprecated', 'NestedRemarksInExample', 'TwoSinceTags', 'TwoSummaryTags',
    'TwoReturnsTags', 'TwoSinceAndTwoSummary', 'TwoRemarksNoFacts', 'TwoRemarksWithFacts', 'NestedTagsInSummary',
    'PrefixProseEmptySummary', 'PrefixProseBlankSummaryExotic', 'PlainDocumented');
  CYCLES = 3;
  HASH_PREFIX_LEN = 8;
  MAX_ASCII = 127;

function IdCycle(pN: Integer; const pWhat: string): string; begin Result:= 'cycle ' + pN.ToString + ' : ' + pWhat; end;
function IdIdem(const pK: string): string; begin Result:= 'IDEMPOTENT: ' + pK + ' block is byte-identical across all 3 cycles'; end;
function IdRound(const pK: string): string; begin Result:= 'ROUND-TRIP: ' + pK + ' returns to EXACTLY what the author wrote'; end;

/// <summary>The shapes that do not round-trip.</summary>
function NoRoundTrip(const pK: string): Boolean;
begin
  Result:= (pK = 'PrefixProseEmptySummary') or (pK = 'PrefixProseBlankSummaryExotic') or (pK = 'TwoRemarksNoFacts') or (pK = 'TwoRemarksWithFacts');
end;

/// <summary>Every check id in runner order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['FIXTURE: all 12 doc blocks were located',
    'FIXTURE (a): the <returns> really is NESTED inside <deprecated> (one line, one span)',
    'FIXTURE (a): the <remarks> really is NESTED inside <example>',
    'FIXTURE (b): TwoSinceTags really carries TWO standalone <since> tags',
    'FIXTURE (b): TwoSummaryTags really carries TWO standalone <summary> tags',
    'FIXTURE (b): TwoReturnsTags really carries TWO standalone <returns> tags',
    'FIXTURE (b): TwoSinceAndTwoSummary really carries a surplus of TWO DIFFERENT tags',
    'FIXTURE (b): both TwoRemarks shapes really carry TWO standalone <remarks> tags',
    'FIXTURE F: the control summary really has a tag nested INSIDE its own prose',
    'FIXTURE G: the control really has prose on its own line and an EMPTY <summary>'];
  for var N: Integer:= 1 to CYCLES do
    Result:= Result + [IdCycle(N, 'index exits 0'), IdCycle(N, 'document --unit --apply exits 0'), IdCycle(N, '--json payload is non-empty and carries an edits count')];
  Result:= Result + ['IDEMPOTENT: whole-file md5 is a fixed point from cycle 1 (c1 == c2 == c3)',
    'IDEMPOTENT: cycle 2 reports ZERO edits (not merely identical bytes)', 'IDEMPOTENT: cycle 3 reports ZERO edits'];
  for var K: string in SHAPE_NAMES do
    Result:= Result + [IdIdem(K)];
  Result:= Result + ['A1: the nested <returns> survives verbatim inside <deprecated>',
    'A2: nested returns text appears EXACTLY ONCE -- never lifted out as a standalone sibling',
    'A3: the standalone <returns> is the ENGINE, marked, refilled from the mined case',
    'A4: no Returns: fact line beside the marked tag (IncludeReturns is False for an engine-owned returns)',
    'B1: the nested <remarks> survives verbatim inside <example>',
    'B2: nested remarks appears EXACTLY ONCE -- never duplicated into the engine own remarks prose',
    'B3: the engine <remarks> opens straight onto the fence (no author prose line adopted)',
    'C1: BOTH <since> tags survive (register D11)', 'C2: each <since> appears exactly once -- carried through, not duplicated',
    'D1: BOTH <summary> tags survive (same class as D11, different tag)', 'D2: each <summary> appears exactly once',
    'E1: BOTH <returns> tags survive', 'E2: each <returns> appears exactly once',
    'E3: the mined case still goes to the managed Returns: fact line (the first tag is hand-written)',
    'E-2-1: all FOUR tags survive when TWO different tags each have a surplus', 'E-2-2: each of the four appears exactly once',
    'E-2-3: all four tags stay in the order the AUTHOR wrote them'];
  for var K: string in ['TwoRemarksNoFacts', 'TwoRemarksWithFacts'] do
    Result:= Result + ['E-1 (' + K + '): the FIRST <remarks> survives', 'E-2 (' + K + ') PINNED LOSS: the SURPLUS <remarks> is still dropped',
      'E-3 (' + K + '): exactly ONE <remarks> element is emitted (nothing duplicated in exchange)'];
  Result:= Result + ['F1: the tag nested inside a GENUINELY STANDALONE <summary> survives verbatim, unmangled',
    'F2: no standalone <exception> was fabricated from the nested one (exactly one <exception)',
    'G1: the leading prose is still adopted into the <summary> (the parser fallback still fires)',
    'G2: prose is adopted even on the FILTERED-VIEW path, with a whitespace <summary> body',
    'G3: ...and the exotic tag that put it on that path is still there',
    'H1: the plain, fully-documented shape is emitted EXACTLY as expected (no churn)',
    'every byte written back is 7-bit ASCII', 'pre-strip index exits 0', 'strip --apply exits 0'];
  for var K: string in SHAPE_NAMES do
    if not NoRoundTrip(K) then Result:= Result + [IdRound(K)];
  for var K: string in ['PrefixProseEmptySummary', 'PrefixProseBlankSummaryExotic'] do
    Result:= Result + ['ROUND-TRIP (pinned pre-existing): ' + K + ' does NOT round-trip', 'ROUND-TRIP (pinned pre-existing): ...and what ' + K + ' leaves is the ADOPTED summary, nothing lost'];
  for var K: string in ['TwoRemarksNoFacts', 'TwoRemarksWithFacts'] do
    Result:= Result + ['ROUND-TRIP (pinned loss): ' + K + ' does NOT round-trip', 'ROUND-TRIP (pinned loss): ' + K + ' keeps the FIRST <remarks> and only that'];
  Result:= Result + ['ROUND-TRIP: not one drag-lint marker survives the strip'];
end;

/// <summary>The declaration pattern of a shape.</summary>
function DeclOf(const pK: string): string;
begin
  if pK = 'NestedReturnsInDeprecated' then Exit('^function NestedReturnsInDeprecated: Integer;');
  if pK = 'TwoReturnsTags' then Exit('^function TwoReturnsTags: Integer;');
  if pK = 'PlainDocumented' then Exit('^function PlainDocumented\(AValue: Integer\): Integer;');
  Result:= '^procedure ' + pK + ';';
end;

/// <summary>The contiguous /// lines above the first line matching a declaration joined with LF; '' stands for the runner null (declaration missing or no block). The lines are passed with their para tags already removed.</summary>
function BlockOf(const pLines: TArray<string>; const pDecl: string): string;
begin
  Result:= '';
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TD1.M(pLines[I], pDecl) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then Exit;
  var J: Integer:= Idx - 1;
  while (J >= 0) and TRegEx.IsMatch(pLines[J], '^\s*///') do
  begin
    Result:= pLines[J] + (if Result = '' then '' else #10 + Result);
    Dec(J);
  end;
end;

/// <summary>Case-sensitive literal occurrence count; -1 for the runner null ('').</summary>
function CountOf(const pHay, pNeedle: string): Integer;
begin
  Result:= if pHay = '' then -1 else TT53.Count(pHay, TRegEx.Escape(pNeedle));
end;

/// <summary>The file's lines with every para tag removed.</summary>
function LinesNoPara(const pPath: string): TArray<string>;
begin
  Result:= TD1.Lines(TRegEx.Replace(TD1.Get(pPath), '</?para>', ''));
end;

/// <summary>Whether the text matches a literal (case-insensitive like -match).</summary>
function Lit(const pText, pLiteral: string): Boolean;
begin
  Result:= TD1.M(pText, TRegEx.Escape(pLiteral));
end;

procedure TDLT5as3TagOccurrenceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5tagocc', ['tests\autodoc\fixtures\docp3\tagoccurrence.pas'], Src);
  var Target: string:= Src + '\tagoccurrence.pas';
  var Db: string:= FWork + '\q.sqlite';
  var Pristine: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Snaps: TArray<TDictionary<string, string>>:= nil;
  var Stripped: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    var PLines: TArray<string>:= LinesNoPara(Target);
    var Missing: string:= '';
    for var K: string in SHAPE_NAMES do
    begin
      Pristine.Add(K, BlockOf(PLines, DeclOf(K)));
      if Pristine[K] = '' then Missing:= Missing + K + ',';
    end;
    FRec.Add('FIXTURE: all 12 doc blocks were located', Missing = '', 'missing=' + Missing);
    FRec.Add('FIXTURE (a): the <returns> really is NESTED inside <deprecated> (one line, one span)', Lit(Pristine['NestedReturnsInDeprecated'], '<deprecated>dep <returns>nested returns text</returns> tail</deprecated>'));
    FRec.Add('FIXTURE (a): the <remarks> really is NESTED inside <example>', Lit(Pristine['NestedRemarksInExample'], '<example>ex <remarks>nested remarks</remarks> tail</example>'));
    FRec.Add('FIXTURE (b): TwoSinceTags really carries TWO standalone <since> tags', CountOf(Pristine['TwoSinceTags'], '<since>') = 2);
    FRec.Add('FIXTURE (b): TwoSummaryTags really carries TWO standalone <summary> tags', CountOf(Pristine['TwoSummaryTags'], '<summary>') = 2);
    FRec.Add('FIXTURE (b): TwoReturnsTags really carries TWO standalone <returns> tags', CountOf(Pristine['TwoReturnsTags'], '<returns>') = 2);
    FRec.Add('FIXTURE (b): TwoSinceAndTwoSummary really carries a surplus of TWO DIFFERENT tags', (CountOf(Pristine['TwoSinceAndTwoSummary'], '<since>') = 2) and (CountOf(Pristine['TwoSinceAndTwoSummary'], '<summary>') = 2));
    FRec.Add('FIXTURE (b): both TwoRemarks shapes really carry TWO standalone <remarks> tags', (CountOf(Pristine['TwoRemarksNoFacts'], '<remarks>') = 2) and (CountOf(Pristine['TwoRemarksWithFacts'], '<remarks>') = 2));
    FRec.Add('FIXTURE F: the control summary really has a tag nested INSIDE its own prose', Lit(Pristine['NestedTagsInSummary'], '<summary>Body with an inline <exception cref="EIn">inline desc</exception> tail.</summary>'));
    FRec.Add('FIXTURE G: the control really has prose on its own line and an EMPTY <summary>', Lit(Pristine['PrefixProseEmptySummary'], '/// Leading prose the fallback adopts.') and Lit(Pristine['PrefixProseEmptySummary'], '<summary></summary>'));
    var Md5s: TArray<string>:= nil;
    var Json: TArray<string>:= nil;
    for var N: Integer:= 1 to CYCLES do
    begin
      FRec.Add(IdCycle(N, 'index exits 0'), TD1.Idx(Src, Db, FWork) = 0);
      var R: TDLProcResult:= TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply', '--json'], FWork);
      FRec.Add(IdCycle(N, 'document --unit --apply exits 0'), R.ExitCode = 0);
      Json:= Json + [R.StdOut];
      FRec.Add(IdCycle(N, '--json payload is non-empty and carries an edits count'), TD1.M(R.StdOut, '"edits"\s*:\s*\d+'), R.StdOut);
      Md5s:= Md5s + [TD1.Md5(Target).Substring(0, HASH_PREFIX_LEN)];
      var Snap: TDictionary<string, string>:= TDictionary<string, string>.Create;  // dl:ok object-leak@5e72 -- REVIEWED 2026-12-07 DTEST5A: freed in the finally of the same routine
      Snaps:= Snaps + [Snap];
      var Ls: TArray<string>:= LinesNoPara(Target);
      for var K: string in SHAPE_NAMES do
        Snap.Add(K, BlockOf(Ls, DeclOf(K)));
    end;
    FRec.Add('IDEMPOTENT: whole-file md5 is a fixed point from cycle 1 (c1 == c2 == c3)', (Md5s[0] = Md5s[1]) and (Md5s[1] = Md5s[2]), 'md5=' + string.Join(' ', Md5s));
    FRec.Add('IDEMPOTENT: cycle 2 reports ZERO edits (not merely identical bytes)', TD1.M(Json[1], '"edits"\s*:\s*0\b'), Json[1]);
    FRec.Add('IDEMPOTENT: cycle 3 reports ZERO edits', TD1.M(Json[2], '"edits"\s*:\s*0\b'), Json[2]);
    for var K: string in SHAPE_NAMES do
      FRec.Add(IdIdem(K), (Snaps[0][K] = Snaps[1][K]) and (Snaps[1][K] = Snaps[2][K]), 'c1=[' + Snaps[0][K] + '] c2=[' + Snaps[1][K] + ']');
    var After: TDictionary<string, string>:= Snaps[2];
    var A: string:= After['NestedReturnsInDeprecated'];  // dl:ok dictionary-get-without-check@2160 -- REVIEWED 2026-12-07 DTEST5A: key was filled or verified just before in this test routine
    FRec.Add('A1: the nested <returns> survives verbatim inside <deprecated>', Lit(A, '<deprecated>dep <returns>nested returns text</returns> tail</deprecated>'), A);
    FRec.Add('A2: nested returns text appears EXACTLY ONCE -- never lifted out as a standalone sibling', CountOf(A, 'nested returns text') = 1, A);
    FRec.Add('A3: the standalone <returns> is the ENGINE, marked, refilled from the mined case', Lit(A, '<returns><!-- drag-lint:auto -->Integer -- Observed: 1.</returns>'), A);
    FRec.Add('A4: no Returns: fact line beside the marked tag (IncludeReturns is False for an engine-owned returns)', CountOf(A, 'Returns: 1') = 0, A);
    var B: string:= After['NestedRemarksInExample'];
    FRec.Add('B1: the nested <remarks> survives verbatim inside <example>', Lit(B, '<example>ex <remarks>nested remarks</remarks> tail</example>'), B);
    FRec.Add('B2: nested remarks appears EXACTLY ONCE -- never duplicated into the engine own remarks prose', CountOf(B, 'nested remarks') = 1, B);
    FRec.Add('B3: the engine <remarks> opens straight onto the fence (no author prose line adopted)', TD1.M(B, '(?m)^///\s*<remarks>\r?\n///\s*<!-- drag-lint:auto BEGIN -->'), B);
    var C: string:= After['TwoSinceTags'];
    FRec.Add('C1: BOTH <since> tags survive (register D11)', Lit(C, '<since>1.0</since>') and Lit(C, '<since>2.0</since>'), C);
    FRec.Add('C2: each <since> appears exactly once -- carried through, not duplicated', (CountOf(C, '<since>1.0</since>') = 1) and (CountOf(C, '<since>2.0</since>') = 1), C);
    var D: string:= After['TwoSummaryTags'];
    FRec.Add('D1: BOTH <summary> tags survive (same class as D11, different tag)', Lit(D, '<summary>First summary.</summary>') and Lit(D, '<summary>Second summary the author also wrote.</summary>'), D);
    FRec.Add('D2: each <summary> appears exactly once', (CountOf(D, '<summary>First summary.</summary>') = 1) and (CountOf(D, '<summary>Second summary the author also wrote.</summary>') = 1), D);
    var E: string:= After['TwoReturnsTags'];
    FRec.Add('E1: BOTH <returns> tags survive', Lit(E, '<returns>First returns.</returns>') and Lit(E, '<returns>Second returns the author also wrote.</returns>'), E);
    FRec.Add('E2: each <returns> appears exactly once', (CountOf(E, '<returns>First returns.</returns>') = 1) and (CountOf(E, '<returns>Second returns the author also wrote.</returns>') = 1), E);
    FRec.Add('E3: the mined case still goes to the managed Returns: fact line (the first tag is hand-written)', TD1.M(E, 'Returns: 7'), E);
    var E2: string:= After['TwoSinceAndTwoSummary'];
    FRec.Add('E-2-1: all FOUR tags survive when TWO different tags each have a surplus', Lit(E2, '<since>1.0</since>') and Lit(E2, '<since>2.0</since>') and Lit(E2, '<summary>First summary here.</summary>') and Lit(E2, '<summary>Second summary here.</summary>'), E2);
    FRec.Add('E-2-2: each of the four appears exactly once', (CountOf(E2, '<since>1.0</since>') = 1) and (CountOf(E2, '<since>2.0</since>') = 1) and (CountOf(E2, '<summary>First summary here.</summary>') = 1) and (CountOf(E2, '<summary>Second summary here.</summary>') = 1), E2);
    var P1: Integer:= E2.IndexOf('<summary>First summary here.</summary>');
    var S1: Integer:= E2.IndexOf('<since>1.0</since>');
    var P2: Integer:= E2.IndexOf('<summary>Second summary here.</summary>');
    var S2: Integer:= E2.IndexOf('<since>2.0</since>');
    FRec.Add('E-2-3: all four tags stay in the order the AUTHOR wrote them', (S1 < S2) and (S2 < P1) and (P1 < P2), E2);
    for var K: string in ['TwoRemarksNoFacts', 'TwoRemarksWithFacts'] do
    begin
      var Blk: string:= After[K];
      FRec.Add('E-1 (' + K + '): the FIRST <remarks> survives', Lit(Blk, 'First remarks.'), Blk);
      FRec.Add('E-2 (' + K + ') PINNED LOSS: the SURPLUS <remarks> is still dropped', not Lit(Blk, 'Second remarks the author also wrote.'), Blk);
      FRec.Add('E-3 (' + K + '): exactly ONE <remarks> element is emitted (nothing duplicated in exchange)', CountOf(Blk, '<remarks>') = 1, Blk);
    end;
    var F: string:= After['NestedTagsInSummary'];
    FRec.Add('F1: the tag nested inside a GENUINELY STANDALONE <summary> survives verbatim, unmangled', Lit(F, '<summary>Body with an inline <exception cref="EIn">inline desc</exception> tail.</summary>'), F);
    FRec.Add('F2: no standalone <exception> was fabricated from the nested one (exactly one <exception)', CountOf(F, '<exception') = 1, F);
    FRec.Add('G1: the leading prose is still adopted into the <summary> (the parser fallback still fires)', Lit(After['PrefixProseEmptySummary'], '<summary>Leading prose the fallback adopts.</summary>'), After['PrefixProseEmptySummary']);
    FRec.Add('G2: prose is adopted even on the FILTERED-VIEW path, with a whitespace <summary> body', Lit(After['PrefixProseBlankSummaryExotic'], '<summary>Leading prose beside an exotic tag.</summary>'), After['PrefixProseBlankSummaryExotic']);
    FRec.Add('G3: ...and the exotic tag that put it on that path is still there', Lit(After['PrefixProseBlankSummaryExotic'], '<since>3.0</since>'), After['PrefixProseBlankSummaryExotic']);
    var HExpected: string:= string.Join(#10, [
      '/// <summary>Plain documented routine; nothing exotic.</summary>',
      '/// <param name="AValue">The value.</param>',
      '/// <returns>Twice AValue.</returns>',
      '/// <remarks>',
      '/// Hand prose.',
      '/// <!-- drag-lint:auto BEGIN -->',
      '/// Called from: tagoccurrence.CallsPlainDocumented (tagoccurrence.pas)',
      '/// Returns: AValue * 2',
      '/// Effect-free (proven)',
      '/// <!-- drag-lint:auto END -->',
      '/// </remarks>']);
    FRec.Add('H1: the plain, fully-documented shape is emitted EXACTLY as expected (no churn)', After['PlainDocumented'] = HExpected, 'actual=[' + After['PlainDocumented'] + ']');
    var Bad: Integer:= 0;
    for var By: Byte in TFile.ReadAllBytes(Target) do
      if By > MAX_ASCII then Inc(Bad);
    FRec.Add('every byte written back is 7-bit ASCII', Bad = 0, 'nonascii=' + Bad.ToString);
    FRec.Add('pre-strip index exits 0', TD1.Idx(Src, Db, FWork) = 0);
    FRec.Add('strip --apply exits 0', TD1.Spawn(['document', '--unit', Target, '--db', Db, '--strip', '--apply'], FWork).ExitCode = 0);
    var SLines: TArray<string>:= LinesNoPara(Target);
    for var K: string in SHAPE_NAMES do
      Stripped.Add(K, BlockOf(SLines, DeclOf(K)));
    for var K: string in SHAPE_NAMES do
      if not NoRoundTrip(K) then
        FRec.Add(IdRound(K), Stripped[K] = Pristine[K], 'pristine=[' + Pristine[K] + '] stripped=[' + Stripped[K] + ']');
    for var K: string in ['PrefixProseEmptySummary', 'PrefixProseBlankSummaryExotic'] do
    begin
      var Want: string:= if K = 'PrefixProseEmptySummary' then '/// <summary>Leading prose the fallback adopts.</summary>'
        else '/// <summary>Leading prose beside an exotic tag.</summary>' + #10 + '/// <since>3.0</since>';
      FRec.Add('ROUND-TRIP (pinned pre-existing): ' + K + ' does NOT round-trip', Stripped[K] <> Pristine[K], 'stripped=[' + Stripped[K] + ']');
      FRec.Add('ROUND-TRIP (pinned pre-existing): ...and what ' + K + ' leaves is the ADOPTED summary, nothing lost', Stripped[K] = Want, 'stripped=[' + Stripped[K] + ']');
    end;
    for var K: string in ['TwoRemarksNoFacts', 'TwoRemarksWithFacts'] do
    begin
      FRec.Add('ROUND-TRIP (pinned loss): ' + K + ' does NOT round-trip', Stripped[K] <> Pristine[K], 'stripped=[' + Stripped[K] + ']');
      FRec.Add('ROUND-TRIP (pinned loss): ' + K + ' keeps the FIRST <remarks> and only that', Stripped[K] = '/// <remarks>' + #10 + '/// First remarks.' + #10 + '/// </remarks>', 'stripped=[' + Stripped[K] + ']');
    end;
    var Still: Integer:= 0;
    for var L: string in SLines do
      if TD1.M(L, 'drag-lint:auto') then Inc(Still);
    FRec.Add('ROUND-TRIP: not one drag-lint marker survives the strip', Still = 0);
  finally
    for var S: TDictionary<string, string> in Snaps do
      S.Free;
    Stripped.Free;
    Pristine.Free;
  end;
end;

procedure TDLT5as3TagOccurrenceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3TagOccurrenceTest.TagOccurrenceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TagOccurrenceCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5as3TagOccurrenceTest);

end.
