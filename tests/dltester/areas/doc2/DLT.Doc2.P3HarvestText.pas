unit DLT.Doc2.P3HarvestText;

/// <summary>Auto-Document phase 3: an existing // comment is harvested into a summary (first paragraph) and remarks (rest), XML-escaped, copied not moved, and the result is a fixed point.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_harvest_text.ps1 (30 checks -> 30 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_harvest_text.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@111f -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('doc2')]
  TDLD2P3HarvestTextTest = class
  strict private
    FWork: string;
    FDb: string;
    FTarget: string;
    FPre: TArray<string>;
    FLines: TArray<string>;
    FText: string;
    FMd5Cycle1: string;
    FMd5Cycle2: string;
    FLnAlpha: Integer;
    FLnTwo: Integer;
    FLnBanner: Integer;
    FBlkAlpha: string;
    FBlkTwo: string;
    FBlkBanner: string;
    FSummary2: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>PRECONDITION: the fixture carries NO /// line before the apply.</summary>
    [Test] procedure PreNoDocLines;
    /// <summary>PRECONDITION: IsAsciiAlpha's // comment is TWO wrapped lines (so "joined with single spaces" is testable).</summary>
    [Test] procedure PreWrappedComment;
    /// <summary>PRECONDITION: two shapes carry a BLANK comment line separating paragraphs.</summary>
    [Test] procedure PreBlankCommentLines;
    /// <summary>PRECONDITION: the second paragraph really contains the three characters XML escaping must handle.</summary>
    [Test] procedure PreXmlChars;
    /// <summary>IsAsciiAlpha resolved to an interface declaration line.</summary>
    [Test] procedure AlphaResolved;
    /// <summary>TwoParagraphs resolved to an interface declaration line.</summary>
    [Test] procedure TwoResolved;
    /// <summary>HARVEST: IsAsciiAlpha's summary is the whole comment, wrapped lines joined with single spaces.</summary>
    [Test] procedure HarvestSummaryJoined;
    /// <summary>HARVEST: that summary carries the provenance marker (engine-owned, so --strip and drift can find it).</summary>
    [Test] procedure HarvestProvenanceMarker;
    /// <summary>COPY: the original first // line of IsAsciiAlpha is still present, unchanged.</summary>
    [Test] procedure CopyOriginalLine1;
    /// <summary>COPY: the original second // line of IsAsciiAlpha is still present, unchanged.</summary>
    [Test] procedure CopyOriginalLine2;
    /// <summary>COPY: the original first // line of TwoParagraphs is still present, unchanged.</summary>
    [Test] procedure CopyOriginalLine3;
    /// <summary>COPY: the original second-paragraph // line is still present, unchanged.</summary>
    [Test] procedure CopyOriginalLine4;
    /// <summary>COPY: the original last // line is still present, unchanged.</summary>
    [Test] procedure CopyOriginalLine5;
    /// <summary>SPLIT: TwoParagraphs' summary is EXACTLY the first paragraph.</summary>
    [Test] procedure SplitSummaryExact;
    /// <summary>SPLIT: the summary does NOT swallow the second paragraph.</summary>
    [Test] procedure SplitSummaryNotSwallowing;
    /// <summary>SPLIT: the second paragraph is emitted inside remarks.</summary>
    [Test] procedure SplitRemarksEmitted;
    /// <summary>SPLIT (de-vacuator): TwoParagraphs really does render an AUTO_BEGIN fence.</summary>
    [Test] procedure SplitFenceRendered;
    /// <summary>SPLIT: the harvested remarks prose sits ABOVE the AUTO_BEGIN fence.</summary>
    [Test] procedure SplitProseAboveFence;
    /// <summary>BANNER: BannerLed resolved to an interface declaration line.</summary>
    [Test] procedure BannerResolved;
    /// <summary>BANNER: the summary is the PROSE, not the banner rule.</summary>
    [Test] procedure BannerSummaryIsProse;
    /// <summary>BANNER: no run of dashes survives anywhere in the emitted block.</summary>
    [Test] procedure BannerNoDashes;
    /// <summary>BANNER (de-vacuator): the SECOND paragraph still reached remarks.</summary>
    [Test] procedure BannerSecondParagraphInRemarks;
    /// <summary>ESCAPE: lt, gt and amp in the harvested prose are escaped.</summary>
    [Test] procedure EscapeEntities;
    /// <summary>ESCAPE: the raw characters do NOT survive into the /// prose.</summary>
    [Test] procedure EscapeRawGone;
    /// <summary>ESCAPE: nothing is double-escaped (no &amp;lt; / &amp;gt; / &amp;amp;).</summary>
    [Test] procedure EscapeNoDoubleEscape;
    /// <summary>PREFIX: every line of every emitted doc region begins with /// after its indentation.</summary>
    [Test] procedure PrefixEveryLine;
    /// <summary>ENCODING: the applied file is strict 7-bit ASCII.</summary>
    [Test] procedure EncodingAscii;
    /// <summary>ENCODING: the applied file has no bare LF (CRLF throughout).</summary>
    [Test] procedure EncodingCrlf;
    /// <summary>IDEMPOTENT: a second --apply after a reindex is byte-identical.</summary>
    [Test] procedure IdempotentBytes;
    /// <summary>IDEMPOTENT: the harvested summary is still present after the second apply.</summary>
    [Test] procedure IdempotentSummary;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir;

const
  WANT_ALPHA = 'True for a 7-bit ASCII letter (A-Z / a-z). Shared by the include-directive shield and unshield scans; deliberately ASCII-only.';

function CountLines(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

function Summary(const pBlock: string): string;
begin
  var Flat: string:= '';
  for var L: string in pBlock.Split([#10]) do
    Flat:= Flat + TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '') + ' ';
  var M: TMatch:= TRegEx.Match(Flat.TrimRight, '<summary>(?:<!-- drag-lint:auto(?: sum)? -->)?\s*(.*?)\s*</summary>');
  Result:= if M.Success then TRegEx.Replace(M.Groups[1].Value, '\s+', ' ').Trim else '';
end;

function LineIndex(const pBlock, pPattern: string): Integer;
begin
  Result:= -1;
  var Parts: TArray<string>:= pBlock.Split([#10]);
  for var I: Integer:= 0 to High(Parts) do
    if TRegEx.IsMatch(Parts[I], pPattern) then
      Exit(I);
end;

function AllPrefixed(const pBlock: string): Boolean;
begin
  Result:= pBlock <> '';
  for var L: string in pBlock.Split([#10]) do
    if (L.Trim <> '') and not TRegEx.IsMatch(L, '^\s*///') then
      Exit(False);
end;

procedure TDLD2P3HarvestTextTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2harvesttext', ['tests\autodoc\fixtures\docp3\harvest_text.pas'], Src);
  FTarget:= TPath.Combine(Src, 'harvest_text.pas');
  FDb:= TPath.Combine(FWork, 'h.sqlite');
  TFX.Index(Src, FDb, FWork);
  FPre:= TFile.ReadAllLines(FTarget);
  TD2.Apply(FTarget, FDb, FWork);
  FMd5Cycle1:= TD2.Md5(FTarget);
  TFX.Index(Src, FDb, FWork);
  FText:= TFile.ReadAllText(FTarget);
  var Lines: TArray<string>:= TFile.ReadAllLines(FTarget);
  FLnAlpha:= TD2.DeclLine(FDb, 'IsAsciiAlpha', FWork);
  FLnTwo:= TD2.DeclLine(FDb, 'TwoParagraphs', FWork);
  FLnBanner:= TD2.DeclLine(FDb, 'BannerLed', FWork);
  FBlkAlpha:= TD2.BlockAtLine(Lines, FLnAlpha);
  FBlkTwo:= TD2.BlockAtLine(Lines, FLnTwo);
  FBlkBanner:= TD2.BlockAtLine(Lines, FLnBanner);
  FLines:= Lines;
  TD2.Apply(FTarget, FDb, FWork);
  FMd5Cycle2:= TD2.Md5(FTarget);
  FSummary2:= Summary(TD2.BlockAtLine(TFile.ReadAllLines(FTarget), TD2.DeclLine(FDb, 'IsAsciiAlpha', FWork)));
end;

procedure TDLD2P3HarvestTextTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P3HarvestTextTest.PreNoDocLines;
begin
  Assert.AreEqual(0, CountLines(FPre, '^\s*///'), 'fixture lines');
end;

procedure TDLD2P3HarvestTextTest.PreWrappedComment;
begin
  Assert.AreEqual(2, CountLines(FPre, '^// (True for a 7-bit|shield and unshield)'), 'fixture lines');
end;

procedure TDLD2P3HarvestTextTest.PreBlankCommentLines;
begin
  Assert.AreEqual(2, CountLines(FPre, '^//\s*$'), 'fixture lines');
end;

procedure TDLD2P3HarvestTextTest.PreXmlChars;
begin
  Assert.AreEqual(1, CountLines(FPre, 'A < B & C > D'), 'fixture lines');
end;

procedure TDLD2P3HarvestTextTest.AlphaResolved;
begin
  Assert.IsTrue(FLnAlpha > 0, 'line ' + IntToStr(FLnAlpha));
end;

procedure TDLD2P3HarvestTextTest.TwoResolved;
begin
  Assert.IsTrue(FLnTwo > 0, 'line ' + IntToStr(FLnTwo));
end;

procedure TDLD2P3HarvestTextTest.HarvestSummaryJoined;
begin
  Assert.AreEqual(WANT_ALPHA, Summary(FBlkAlpha), TD2.Flat(FBlkAlpha));
end;

procedure TDLD2P3HarvestTextTest.HarvestProvenanceMarker;
begin
  Assert.IsTrue(FBlkAlpha.Contains('<summary><!-- drag-lint:auto sum -->'), TD2.Flat(FBlkAlpha));
end;

procedure TDLD2P3HarvestTextTest.CopyOriginalLine1;
begin
  Assert.AreEqual(1, CountLines(FLines, '^// True for a 7-bit ASCII letter \(A-Z / a-z\)\. Shared by the include-directive$'), 'original line');
end;

procedure TDLD2P3HarvestTextTest.CopyOriginalLine2;
begin
  Assert.AreEqual(1, CountLines(FLines, '^// shield and unshield scans; deliberately ASCII-only\.$'), 'original line');
end;

procedure TDLD2P3HarvestTextTest.CopyOriginalLine3;
begin
  Assert.AreEqual(1, CountLines(FLines, '^// First paragraph becomes the summary\.$'), 'original line');
end;

procedure TDLD2P3HarvestTextTest.CopyOriginalLine4;
begin
  Assert.AreEqual(1, CountLines(FLines, '^// Second paragraph becomes remarks prose\. It mentions A < B & C > D so the$'), 'original line');
end;

procedure TDLD2P3HarvestTextTest.CopyOriginalLine5;
begin
  Assert.AreEqual(1, CountLines(FLines, '^// XML escaping is exercised on real content\.$'), 'original line');
end;

procedure TDLD2P3HarvestTextTest.SplitSummaryExact;
begin
  Assert.AreEqual('First paragraph becomes the summary.', Summary(FBlkTwo), TD2.Flat(FBlkTwo));
end;

procedure TDLD2P3HarvestTextTest.SplitSummaryNotSwallowing;
begin
  Assert.IsFalse(Summary(FBlkTwo).Contains('Second paragraph'), Summary(FBlkTwo));
end;

procedure TDLD2P3HarvestTextTest.SplitRemarksEmitted;
begin
  Assert.IsTrue(FBlkTwo.Contains('<remarks>') and TRegEx.IsMatch(FBlkTwo.Replace(#10, ' '), 'Second paragraph becomes remarks prose'), TD2.Flat(FBlkTwo));
end;

procedure TDLD2P3HarvestTextTest.SplitFenceRendered;
begin
  Assert.IsTrue(LineIndex(FBlkTwo, 'drag-lint:auto BEGIN') >= 0, TD2.Flat(FBlkTwo));
end;

procedure TDLD2P3HarvestTextTest.SplitProseAboveFence;
begin
  Assert.IsTrue((LineIndex(FBlkTwo, 'Second paragraph becomes remarks prose') >= 0) and (LineIndex(FBlkTwo, 'Second paragraph becomes remarks prose') < LineIndex(FBlkTwo, 'drag-lint:auto BEGIN')), TD2.Flat(FBlkTwo));
end;

procedure TDLD2P3HarvestTextTest.BannerResolved;
begin
  Assert.IsTrue(FLnBanner > 0, 'line ' + IntToStr(FLnBanner));
end;

procedure TDLD2P3HarvestTextTest.BannerSummaryIsProse;
begin
  Assert.AreEqual('Real prose that must become the summary.', Summary(FBlkBanner), TD2.Flat(FBlkBanner));
end;

procedure TDLD2P3HarvestTextTest.BannerNoDashes;
begin
  Assert.IsFalse(FBlkBanner.Contains('---'), TD2.Flat(FBlkBanner));
end;

procedure TDLD2P3HarvestTextTest.BannerSecondParagraphInRemarks;
begin
  Assert.IsTrue(FBlkBanner.Replace(#10, ' ').Contains('Second paragraph stays remarks prose'), TD2.Flat(FBlkBanner));
end;

procedure TDLD2P3HarvestTextTest.EscapeEntities;
begin
  Assert.IsTrue(FBlkTwo.Replace(#10, ' ').Contains('&lt;') and FBlkTwo.Replace(#10, ' ').Contains('&gt;') and FBlkTwo.Replace(#10, ' ').Contains('&amp;'), TD2.Flat(FBlkTwo));
end;

procedure TDLD2P3HarvestTextTest.EscapeRawGone;
begin
  Assert.IsFalse(FBlkTwo.Replace(#10, ' ').Contains('A < B'), TD2.Flat(FBlkTwo));
end;

procedure TDLD2P3HarvestTextTest.EscapeNoDoubleEscape;
begin
  Assert.IsFalse(TRegEx.IsMatch(FText, '&amp;(lt|gt|amp);'), 'double escape');
end;

procedure TDLD2P3HarvestTextTest.PrefixEveryLine;
begin
  Assert.IsTrue(AllPrefixed(FBlkAlpha) and AllPrefixed(FBlkTwo), TD2.Flat(FBlkAlpha + FBlkTwo));
end;

procedure TDLD2P3HarvestTextTest.EncodingAscii;
begin
  Assert.IsTrue(TD2.IsAscii(FTarget), 'non-ASCII byte');
end;

procedure TDLD2P3HarvestTextTest.EncodingCrlf;
begin
  Assert.IsTrue(TD2.IsCrlf(FTarget), 'bare LF');
end;

procedure TDLD2P3HarvestTextTest.IdempotentBytes;
begin
  Assert.AreEqual(FMd5Cycle1, FMd5Cycle2, 'md5 changed');
end;

procedure TDLD2P3HarvestTextTest.IdempotentSummary;
begin
  Assert.AreEqual(WANT_ALPHA, FSummary2, 'summary after apply 2');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P3HarvestTextTest);

end.
