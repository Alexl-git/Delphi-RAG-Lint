unit DLT.Misc.AllowCommand;

/// <summary>End-to-end contract of `drag-lint allow`, the one way a dl:ok marker reaches a source file:
/// dry-run writes nothing, --apply keeps the file 7-bit ASCII + CRLF, refusals leave the file untouched,
/// a stale re-allow refreshes only the clicked rule, and a re-hash drops the REVIEWED stamp with its separator.</summary>
/// <remarks>Twin of tests\reviewmarker\run_allow_command.ps1 (41 checks -> 41 tests, same expectations;
/// the three order-dependent scenarios (stale, L3, L3b) run once in a lazy step and several tests read it).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_allow_command.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscAllowCommandTest = class
  strict private
    FWork: string;
    FSrc: string;
    FStaleDone: Boolean;
    FStaleReported: Boolean;
    FStaleBefore: string;
    FStaleAfter: string;
    FStaleCleared: Boolean;
    FNeighbourOld: string;
    FNeighbourNew: string;
    FTwoMergedCount: Integer;
    FL3Done: Boolean;
    FL3Rc: Integer;
    FL3Line: string;
    FL3Out: string;
    procedure WriteFixture(const pExceptLine: string);
    function Allow(const pExtra: array of string): Integer;
    function AllowOut(const pExtra: array of string; out pRc: Integer): string;
    function Rules: TArray<string>;
    function MarkerOn(pLine: Integer): string;
    function ReasonOn(pLine: Integer): string;
    function SrcLine(pLine: Integer): string;
    procedure EnsureStale;
    procedure EnsureL3;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Baseline: the fixture reports try-except-swallowed.</summary>
    [Test] procedure BaselineReports;
    /// <summary>Dry-run exits 0.</summary>
    [Test] procedure DryRunExitsZero;
    /// <summary>Dry-run previews the new line.</summary>
    [Test] procedure DryRunPreviews;
    /// <summary>Dry-run leaves the file byte-identical.</summary>
    [Test] procedure DryRunWritesNothing;
    /// <summary>Apply exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>Apply records the rule with a 4-hex hash.</summary>
    [Test] procedure ApplyRecordsRule;
    /// <summary>Apply clears the finding.</summary>
    [Test] procedure ApplyClearsFinding;
    /// <summary>The file stays 7-bit ASCII.</summary>
    [Test] procedure FileStaysAscii;
    /// <summary>The file keeps CRLF only.</summary>
    [Test] procedure FileKeepsCrlf;
    /// <summary>The file keeps its final newline.</summary>
    [Test] procedure FileKeepsFinalNewline;
    /// <summary>Apply leaves no trailing space.</summary>
    [Test] procedure ApplyNoTrailingSpace;
    /// <summary>Re-allow of a valid marker is a byte no-op.</summary>
    [Test] procedure ReallowIsNoop;
    /// <summary>Unknown rule id exits 2.</summary>
    [Test] procedure UnknownRuleExitsTwo;
    /// <summary>review-marker-stale cannot be allowed.</summary>
    [Test] procedure StaleRuleRefused;
    /// <summary>Every meta rule cannot be allowed (exit 2, says why).</summary>
    /// <param name="pMeta">The meta rule id.</param>
    [Test]
    [TestCase('unused', 'review-marker-unused')]
    [TestCase('malformed', 'review-marker-malformed')]
    [TestCase('placeholder', 'review-marker-placeholder-hash')]
    [TestCase('reason', 'review-marker-reason-unreviewed')]
    [TestCase('parser-error', 'parser-error')]
    procedure MetaRuleRefused(const pMeta: string);
    /// <summary>A line past EOF exits 2.</summary>
    [Test] procedure LinePastEofExitsTwo;
    /// <summary>A missing --fix-line exits 2.</summary>
    [Test] procedure MissingFixLineExitsTwo;
    /// <summary>No refusal touched the file.</summary>
    [Test] procedure NoRefusalTouchedFile;
    /// <summary>Two rules merge into one dl:ok comment.</summary>
    [Test] procedure TwoRulesMergeIntoOne;
    /// <summary>An edited line re-reports the finding.</summary>
    [Test] procedure EditedLineRereports;
    /// <summary>A stale re-allow rewrites the marker.</summary>
    [Test] procedure StaleReallowRewrites;
    /// <summary>A stale re-allow clears the finding.</summary>
    [Test] procedure StaleReallowClears;
    /// <summary>A stale re-allow keeps both rules.</summary>
    [Test] procedure StaleReallowKeepsBoth;
    /// <summary>The neighbour keeps its stale hash.</summary>
    [Test] procedure NeighbourKeepsHash;
    /// <summary>L3: a stale stamped re-allow exits 0.</summary>
    [Test] procedure L3ExitsZero;
    /// <summary>L3: the re-hash drops the old REVIEWED stamp.</summary>
    [Test] procedure L3DropsStamp;
    /// <summary>L3: the re-hash keeps the rest of the reason.</summary>
    [Test] procedure L3KeepsReason;
    /// <summary>L3: the command says the stamp was dropped.</summary>
    [Test] procedure L3SaysDropped;
    /// <summary>L3b: the stamp goes, and so does its separator; the reason survives.</summary>
    /// <param name="pReason">The reason text with a stamp.</param>
    [Test]
    [TestCase('stamp, colon, text', 'REVIEWED 2026-09-23: reason', '|')]
    [TestCase('stamp, dash, text', 'REVIEWED 2026-09-23 - reason', '|')]
    [TestCase('stamp, dashes, text', 'REVIEWED 2026-09-23 -- reason', '|')]
    [TestCase('text, comma, stamp', 'reason, REVIEWED 2026-09-23', '|')]
    [TestCase('text, semicolon, stamp', 'reason; REVIEWED 2026-09-23', '|')]
    [TestCase('stamp;text, no space', 'REVIEWED 2026-09-23;reason', '|')]
    procedure StampSeparatorDropped(const pReason: string);
    /// <summary>L3b control: stamp then text keeps 'logged upstream'.</summary>
    [Test] procedure StampThenTextControl;
    /// <summary>L3b control: an unstamped reason is untouched.</summary>
    [Test] procedure UnstampedReasonUntouched;
    /// <summary>L3b control: the unstamped marker was re-hashed.</summary>
    [Test] procedure UnstampedMarkerRehashed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

const
  RULE = 'try-except-swallowed';
  EXCEPT_ROW = 13;

procedure TDLMiscAllowCommandTest.WriteFixture(const pExceptLine: string);
begin
  TMisc.Put(FSrc, TMisc.Crlf(['unit AllowDemo;', '', 'interface', '', 'procedure Run;', '', 'implementation', '',
    'procedure Run;', 'begin', '  try', '    Beep;', pExceptLine, '  end;', 'end;', '', 'end.']));
end;

function TDLMiscAllowCommandTest.AllowOut(const pExtra: array of string; out pRc: Integer): string;
begin
  var Args: TArray<string>:= ['allow', FSrc];
  for var A: string in pExtra do
    Args:= Args + [A];
  var R: TDLRunResult:= TDLEngine.Run(Args, FWork);
  pRc:= R.ExitCode;
  Result:= R.Both;
end;

function TDLMiscAllowCommandTest.Allow(const pExtra: array of string): Integer;
begin
  AllowOut(pExtra, Result);
end;

function TDLMiscAllowCommandTest.Rules: TArray<string>;
begin
  Result:= TMisc.LintRules(FSrc, FWork, []);
end;

function TDLMiscAllowCommandTest.SrcLine(pLine: Integer): string;
begin
  Result:= TFile.ReadAllLines(FSrc)[pLine - 1];
end;

function TDLMiscAllowCommandTest.MarkerOn(pLine: Integer): string;
begin
  var M: TMatch:= TRegEx.Match(SrcLine(pLine), 'dl:ok\s+(.+?)(\s+--|$)');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

function TDLMiscAllowCommandTest.ReasonOn(pLine: Integer): string;
begin
  var M: TMatch:= TRegEx.Match(SrcLine(pLine), 'dl:ok\s+\S+\s+--\s(.*)$');
  Result:= (if M.Success then M.Groups[1].Value else '<no reason>');
end;

procedure TDLMiscAllowCommandTest.EnsureStale;
begin
  if FStaleDone then
    Exit;
  FStaleDone:= True;
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Allow(['--fix-line', '13', '--fix-rule', 'empty-except', '--apply']);
  FTwoMergedCount:= TRegEx.Matches(SrcLine(EXCEPT_ROW), 'dl:ok').Count;
  var Lines: TArray<string>:= TFile.ReadAllLines(FSrc);
  Lines[EXCEPT_ROW - 1]:= TRegEx.Replace(Lines[EXCEPT_ROW - 1], '^\s*except', '  except Beep;');
  TMisc.Put(FSrc, TMisc.Crlf(Lines));
  FStaleReported:= TMisc.Has(Rules, RULE);
  FStaleBefore:= MarkerOn(EXCEPT_ROW);
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  FStaleAfter:= MarkerOn(EXCEPT_ROW);
  FStaleCleared:= not TMisc.Has(Rules, RULE);
  for var P: string in FStaleBefore.Split([',']) do
    if P.Trim.StartsWith('empty-except@') then
      FNeighbourOld:= P.Trim;
  for var P: string in FStaleAfter.Split([',']) do
    if P.Trim.StartsWith('empty-except@') then
      FNeighbourNew:= P.Trim;
end;

procedure TDLMiscAllowCommandTest.EnsureL3;
begin
  if FL3Done then
    Exit;
  FL3Done:= True;
  WriteFixture('  except  // dl:ok try-except-swallowed@0bad -- REVIEWED 2026-01-05 logged upstream');
  FL3Out:= AllowOut(['--fix-line', '13', '--fix-rule', RULE, '--apply'], FL3Rc);
  FL3Line:= SrcLine(EXCEPT_ROW);
end;

procedure TDLMiscAllowCommandTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('allowcmd');
  FSrc:= TPath.Combine(FWork, 'AllowDemo.pas');
end;

procedure TDLMiscAllowCommandTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscAllowCommandTest.BaselineReports;
begin
  WriteFixture('  except');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'baseline reports try-except-swallowed');
end;

procedure TDLMiscAllowCommandTest.DryRunExitsZero;
begin
  WriteFixture('  except');
  Assert.AreEqual(0, Allow(['--fix-line', '13', '--fix-rule', RULE]), 'dry-run exit code');
end;

procedure TDLMiscAllowCommandTest.DryRunPreviews;
begin
  WriteFixture('  except');
  var Rc: Integer;
  var Txt: string:= AllowOut(['--fix-line', '13', '--fix-rule', RULE], Rc);
  Assert.IsTrue(TRegEx.IsMatch(Txt, '\+\s+except\s+// dl:ok try-except-swallowed@[0-9a-f]{4}'), Txt);
end;

procedure TDLMiscAllowCommandTest.DryRunWritesNothing;
begin
  WriteFixture('  except');
  var Before: TBytes:= TMisc.Bytes(FSrc);
  Allow(['--fix-line', '13', '--fix-rule', RULE]);
  Assert.IsTrue(TMisc.SameBytes(Before, TMisc.Bytes(FSrc)), 'dry-run leaves the file byte-identical');
end;

procedure TDLMiscAllowCommandTest.ApplyExitsZero;
begin
  WriteFixture('  except');
  Assert.AreEqual(0, Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']), 'apply exit code');
end;

procedure TDLMiscAllowCommandTest.ApplyRecordsRule;
begin
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.IsTrue(TRegEx.IsMatch(MarkerOn(EXCEPT_ROW), '^try-except-swallowed@[0-9a-f]{4}$'), MarkerOn(EXCEPT_ROW));
end;

procedure TDLMiscAllowCommandTest.ApplyClearsFinding;
begin
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.IsFalse(TMisc.Has(Rules, RULE), 'apply clears the finding');
end;

procedure TDLMiscAllowCommandTest.FileStaysAscii;
begin
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  var High: Integer:= 0;
  for var B: Byte in TMisc.Bytes(FSrc) do
    if B > $7F then  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: 7-bit ASCII limit
      Inc(High);
  Assert.AreEqual(0, High, 'non-ASCII bytes');
end;

procedure TDLMiscAllowCommandTest.FileKeepsCrlf;
begin
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.AreEqual(0, TRegEx.Matches(TFile.ReadAllText(FSrc, TEncoding.ASCII), '(?<!\r)\n').Count, 'bare LF count');
end;

procedure TDLMiscAllowCommandTest.FileKeepsFinalNewline;
begin
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.IsTrue(TFile.ReadAllText(FSrc, TEncoding.ASCII).EndsWith(#13#10), 'final CRLF');
end;

procedure TDLMiscAllowCommandTest.ApplyNoTrailingSpace;
begin
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.IsFalse(TRegEx.IsMatch(SrcLine(EXCEPT_ROW), '\s$'), '[' + SrcLine(EXCEPT_ROW) + ']');
end;

procedure TDLMiscAllowCommandTest.ReallowIsNoop;
begin
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  var Stable: TBytes:= TMisc.Bytes(FSrc);
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.IsTrue(TMisc.SameBytes(Stable, TMisc.Bytes(FSrc)), 're-allow of a valid marker is a byte no-op');
end;

procedure TDLMiscAllowCommandTest.UnknownRuleExitsTwo;
begin
  WriteFixture('  except');
  Assert.AreEqual(2, Allow(['--fix-line', '13', '--fix-rule', 'not-a-real-rule', '--apply']), 'exit code');
end;

procedure TDLMiscAllowCommandTest.StaleRuleRefused;
begin
  WriteFixture('  except');
  Assert.AreEqual(2, Allow(['--fix-line', '13', '--fix-rule', 'review-marker-stale', '--apply']), 'exit code');
end;

procedure TDLMiscAllowCommandTest.MetaRuleRefused(const pMeta: string);
begin
  WriteFixture('  except');
  var Rc: Integer;
  var Txt: string:= AllowOut(['--fix-line', '13', '--fix-rule', pMeta, '--apply'], Rc);
  Assert.IsTrue((Rc = 2) and Txt.Contains('cannot be allowed'), Format('%s: exit %d: %s', [pMeta, Rc, Txt]));
end;

procedure TDLMiscAllowCommandTest.LinePastEofExitsTwo;
begin
  WriteFixture('  except');
  Assert.AreEqual(2, Allow(['--fix-line', '999', '--fix-rule', RULE, '--apply']), 'exit code');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: a line number far past the end of the fixture
end;

procedure TDLMiscAllowCommandTest.MissingFixLineExitsTwo;
begin
  WriteFixture('  except');
  Assert.AreEqual(2, Allow(['--fix-rule', RULE, '--apply']), 'exit code');
end;

procedure TDLMiscAllowCommandTest.NoRefusalTouchedFile;
begin
  WriteFixture('  except');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  var Guard: TBytes:= TMisc.Bytes(FSrc);
  Allow(['--fix-line', '13', '--fix-rule', 'not-a-real-rule', '--apply']);
  Allow(['--fix-line', '13', '--fix-rule', 'review-marker-stale', '--apply']);
  Allow(['--fix-line', '13', '--fix-rule', 'parser-error', '--apply']);
  Allow(['--fix-line', '999', '--fix-rule', RULE, '--apply']);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: a line number far past the end of the fixture
  Allow(['--fix-rule', RULE, '--apply']);
  Assert.IsTrue(TMisc.SameBytes(Guard, TMisc.Bytes(FSrc)), 'no refusal touched the file');
end;

procedure TDLMiscAllowCommandTest.TwoRulesMergeIntoOne;
begin
  EnsureStale;
  Assert.AreEqual(1, FTwoMergedCount, 'dl:ok comments on the line');
end;

procedure TDLMiscAllowCommandTest.EditedLineRereports;
begin
  EnsureStale;
  Assert.IsTrue(FStaleReported, 'edited line re-reports the finding');
end;

procedure TDLMiscAllowCommandTest.StaleReallowRewrites;
begin
  EnsureStale;
  Assert.AreNotEqual(FStaleBefore, FStaleAfter, 'marker rewritten');
end;

procedure TDLMiscAllowCommandTest.StaleReallowClears;
begin
  EnsureStale;
  Assert.IsTrue(FStaleCleared, 'stale re-allow clears the finding');
end;

procedure TDLMiscAllowCommandTest.StaleReallowKeepsBoth;
begin
  EnsureStale;
  var Kept: Integer:= Length(FStaleAfter.Split([',']));
  Assert.AreEqual(2, Kept, 'rules kept: ' + FStaleAfter);
end;

procedure TDLMiscAllowCommandTest.NeighbourKeepsHash;
begin
  EnsureStale;
  Assert.AreEqual(FNeighbourOld, FNeighbourNew, 'neighbour hash (positive control: not empty)');
  Assert.AreNotEqual('', FNeighbourOld, 'neighbour found');
end;

procedure TDLMiscAllowCommandTest.L3ExitsZero;
begin
  EnsureL3;
  Assert.AreEqual(0, FL3Rc, 'exit code');
end;

procedure TDLMiscAllowCommandTest.L3DropsStamp;
begin
  EnsureL3;
  Assert.IsFalse(FL3Line.Contains('REVIEWED'), FL3Line);
end;

procedure TDLMiscAllowCommandTest.L3KeepsReason;
begin
  EnsureL3;
  Assert.IsTrue(FL3Line.EndsWith('-- logged upstream'), FL3Line);
end;

procedure TDLMiscAllowCommandTest.L3SaysDropped;
begin
  EnsureL3;
  Assert.IsTrue(FL3Out.Contains('REVIEWED stamp'), FL3Out);
end;

procedure TDLMiscAllowCommandTest.StampSeparatorDropped(const pReason: string);
begin
  WriteFixture('  except  // dl:ok try-except-swallowed@0bad -- ' + pReason);
  var Rc: Integer:= Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.AreEqual(0, Rc, 'exit code');
  Assert.AreEqual('reason', ReasonOn(EXCEPT_ROW), False, 'reason after re-hash');
end;

procedure TDLMiscAllowCommandTest.StampThenTextControl;
begin
  WriteFixture('  except  // dl:ok try-except-swallowed@0bad -- REVIEWED 2026-01-05 logged upstream');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.AreEqual('logged upstream', ReasonOn(EXCEPT_ROW), False, 'reason after re-hash');
end;

procedure TDLMiscAllowCommandTest.UnstampedReasonUntouched;
begin
  const Plain = 'logged upstream: see ticket 12 - owner agreed, not a leak; ok.';
  WriteFixture('  except  // dl:ok try-except-swallowed@0bad -- ' + Plain);
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.AreEqual(Plain, ReasonOn(EXCEPT_ROW), False, 'unstamped reason untouched');
end;

procedure TDLMiscAllowCommandTest.UnstampedMarkerRehashed;
begin
  WriteFixture('  except  // dl:ok try-except-swallowed@0bad -- logged upstream: see ticket 12 - owner agreed, not a leak; ok.');
  Allow(['--fix-line', '13', '--fix-rule', RULE, '--apply']);
  Assert.IsTrue(TRegEx.IsMatch(MarkerOn(EXCEPT_ROW), '^try-except-swallowed@[0-9a-f]{4}$') and not MarkerOn(EXCEPT_ROW).Contains('@0bad'),
    MarkerOn(EXCEPT_ROW));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscAllowCommandTest);

end.
