unit DLT.V210prreport.Builder;

/// <summary>pr-report, the text builder: golden comments, the cap of 20, escaping, new / fixed by fingerprint, the status.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DRagLint.Site.PrReport without a project. Category v210prreport.</summary>
  [TestFixture]
  [Category('v210prreport')]
  TDLPrBuilderTest = class
  public
    /// <summary>The markdown comment of one new and one fixed finding, byte for byte.</summary>
    [Test] procedure GoldenMarkdown;
    /// <summary>The same input as GitHub text: alert block, collapsed fixed list.</summary>
    [Test] procedure GoldenGitHub;
    /// <summary>No new finding: the headline says so and the status passes.</summary>
    [Test] procedure GoldenNothingNew;
    /// <summary>Twenty findings are listed, the rest is a count.</summary>
    [Test] procedure ListIsCapped;
    /// <summary>A message cannot start a tag, a mention, a link or emphasis.</summary>
    [Test] procedure MessageIsEscaped;
    /// <summary>The marker line is the first line, carries the project and cannot be closed early by the project name.</summary>
    [Test] procedure MarkerLine;
    /// <summary>A finding that only moved has the fingerprint of the base: not new; a changed one is new (positive control).</summary>
    [Test] procedure MovedFindingIsNotNew;
    /// <summary>Without a base bundle nothing is fixed; with one, a finding that is gone is, and an accepted one is not.</summary>
    [Test] procedure FixedNeedsThePreviousBundle;
    /// <summary>A finding on an unchanged line, and an accepted one, are not new.</summary>
    [Test] procedure OnlyOpenFindingsOnChangedLines;
    /// <summary>--fail-on: severity order, none, empty.</summary>
    [Test] procedure StatusFollowsFailOn;
    /// <summary>--format names.</summary>
    [Test] procedure FormatNames;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Report.TeamBundle,
  DRagLint.Site.PrReport;

function Finding(const pRule, pSeverity, pPath: string; pLine: Integer; const pMessage, pPrint: string;
  pAccepted: Boolean = False): TTeamFinding;
begin
  Result:= Default(TTeamFinding);
  Result.Rule:= pRule;
  Result.Severity:= pSeverity;
  Result.Path:= pPath;
  Result.Line:= pLine;
  Result.Message:= pMessage;
  Result.Fingerprint:= pPrint;
  Result.Accepted:= pAccepted;
end;

function Sample(pFormat: TPrFormat): TPrReport;
begin
  Result:= Default(TPrReport);
  Result.Project:= 'App';
  Result.Base:= 'main';
  Result.Format:= pFormat;
  Result.FailOn:= 'warning';
  Result.HasPrevious:= True;
  Result.Selection.New:= [Finding('unused-local', 'warning', 'src/a/uA.pas', 12, 'Local variable "X" is never used', 'n1')];
  Result.Selection.Fixed:= [Finding('empty-except', 'info', 'src/b.pas', 3, '', 'f1')];
end;

function Lines(const pLines: array of string): string;
begin
  Result:= '';
  for var Item in pLines do
    Result:= Result + Item + #10;
end;

procedure TDLPrBuilderTest.GoldenMarkdown;
begin
  Assert.AreEqual(Lines(['<!-- drag-lint-pr-report:App -->', '## drag-lint: 1 new finding', '',
    'Status: **fail** (a new finding is warning or worse)', '', 'Project App, changes since `main`.', '',
    '### New findings on changed lines', '', '- warning `unused-local`: src/a/uA.pas:12 - Local variable "X" is never used', '',
    '### 1 fixed finding', '', '- info `empty-except`: src/b.pas:3']), BuildPrComment(Sample(pfMarkdown)));
end;

procedure TDLPrBuilderTest.GoldenGitHub;
begin
  Assert.AreEqual(Lines(['<!-- drag-lint-pr-report:App -->', '> [!CAUTION]', '> drag-lint: 1 new finding', '>',
    '> Status: **fail** (a new finding is warning or worse)', '', 'Project App, changes since `main`.', '',
    '### New findings on changed lines', '', '- warning `unused-local`: src/a/uA.pas:12 - Local variable "X" is never used', '',
    '<details><summary>1 fixed finding</summary>', '', '- info `empty-except`: src/b.pas:3', '', '</details>']),
    BuildPrComment(Sample(pfGitHub)));
end;

procedure TDLPrBuilderTest.GoldenNothingNew;
begin
  var Report:= Sample(pfMarkdown);
  Report.Selection:= Default(TPrSelection);
  Assert.AreEqual(Lines(['<!-- drag-lint-pr-report:App -->', '## drag-lint: no new findings', '', 'Status: **pass**', '',
    'Project App, changes since `main`.']), BuildPrComment(Report));
  Report.Format:= pfGitHub;
  Assert.AreEqual(Lines(['<!-- drag-lint-pr-report:App -->', '> [!NOTE]', '> drag-lint: no new findings', '>', '> Status: **pass**', '',
    'Project App, changes since `main`.']), BuildPrComment(Report));
end;

procedure TDLPrBuilderTest.ListIsCapped;
begin
  var Report:= Sample(pfMarkdown);
  Report.Selection:= Default(TPrSelection);
  for var I:= 1 to 25 do
    Report.Selection.New:= Report.Selection.New + [Finding('r', 'info', 'a.pas', I, '', 'p' + I.ToString)];
  var Text:= BuildPrComment(Report);
  Assert.Contains(Text, '## drag-lint: 25 new findings');
  Assert.Contains(Text, 'a.pas:20'#10);
  Assert.DoesNotContain(Text, 'a.pas:21');
  Assert.Contains(Text, '- and 5 more new findings'#10);
  Report.Selection.New:= Copy(Report.Selection.New, 0, 20);
  Assert.DoesNotContain(BuildPrComment(Report), 'more', 'twenty exactly: no count line');
end;

procedure TDLPrBuilderTest.MessageIsEscaped;
begin
  var Report:= Sample(pfMarkdown);
  Report.Selection.New:= [Finding('r', 'warning', 'my_unit.pas', 1, '<img src=x> @bob [a](http://x) *b* `c` a_b'#13#10'next', 'p')];
  var Text:= BuildPrComment(Report);
  Assert.Contains(Text, 'my\_unit.pas:1 - &lt;img src=x&gt; &#64;bob \[a\](http://x) \*b\* \`c\` a\_b next'#10);
  Assert.DoesNotContain(Text, '<img');
  Assert.DoesNotContain(Text, '@bob');
end;

procedure TDLPrBuilderTest.MarkerLine;
begin
  var Report:= Sample(pfMarkdown);
  Assert.StartsWith('<!-- drag-lint-pr-report:App -->'#10, BuildPrComment(Report));
  Report.Project:= 'x --> <script>alert(1)</script>';
  var First:= BuildPrComment(Report).Split([#10])[0];
  Assert.StartsWith(PR_MARKER_OPEN, First);
  Assert.IsTrue(First.EndsWith(' -->'));
  Assert.AreEqual(Pos('-->', First), Length(First) - 2, 'the project name cannot close the comment early');
  Assert.DoesNotContain(First, '<script');
end;

procedure TDLPrBuilderTest.MovedFindingIsNotNew;
begin
  var Previous: TArray<TTeamFinding>:= [Finding('r', 'warning', 'a.pas', 5, 'm', 'same')];
  var Moved: TArray<TTeamFinding>:= [Finding('r', 'warning', 'a.pas', 50, 'm', 'same')];
  var Selection:= SelectPrFindings(Moved, [True], True, Previous);
  Assert.AreEqual(0, Integer(Length(Selection.New)), 'moved: nothing new');
  Assert.AreEqual(0, Integer(Length(Selection.Fixed)), 'moved: nothing fixed');
  Selection:= SelectPrFindings([Finding('r', 'warning', 'a.pas', 50, 'm', 'other')], [True], True, Previous);
  Assert.AreEqual(1, Integer(Length(Selection.New)), 'control: another line text is new');
  Assert.AreEqual(1, Integer(Length(Selection.Fixed)), 'control: and the old one is gone');
  Selection:= SelectPrFindings(Moved, [True], False, nil);
  Assert.AreEqual(1, Integer(Length(Selection.New)), 'control: without a base bundle line numbers are all there is');
end;

procedure TDLPrBuilderTest.FixedNeedsThePreviousBundle;
begin
  var Previous: TArray<TTeamFinding>:= [Finding('r', 'warning', 'a.pas', 1, '', 'gone'), Finding('r', 'warning', 'a.pas', 2, '', 'marked'),
    Finding('r', 'warning', 'a.pas', 3, '', 'kept')];
  var Current: TArray<TTeamFinding>:= [Finding('r', 'warning', 'a.pas', 2, '', 'marked', True), Finding('r', 'warning', 'a.pas', 3, '', 'kept')];
  var With_:= SelectPrFindings(Current, [False, False], True, Previous);
  Assert.AreEqual(1, Integer(Length(With_.Fixed)), 'one finding is gone');
  Assert.AreEqual('gone', With_.Fixed[0].Fingerprint, 'a finding now accepted by dl:ok is not fixed');
  Assert.AreEqual(0, Integer(Length(SelectPrFindings(Current, [False, False], False, Previous).Fixed)), 'no base bundle: no fixed list');
end;

procedure TDLPrBuilderTest.OnlyOpenFindingsOnChangedLines;
begin
  var Current: TArray<TTeamFinding>:= [Finding('r', 'warning', 'a.pas', 1, '', 'untouched'), Finding('r', 'warning', 'a.pas', 2, '', 'ok', True),
    Finding('r', 'warning', 'a.pas', 3, '', 'hit')];
  var Selection:= SelectPrFindings(Current, [False, True, True], False, nil);
  Assert.AreEqual(1, Integer(Length(Selection.New)));
  Assert.AreEqual('hit', Selection.New[0].Fingerprint);
  var Reopened:= SelectPrFindings([Finding('r', 'warning', 'a.pas', 3, '', 'back')], [True], True, [Finding('r', 'warning', 'a.pas', 3, '', 'back', True)]);
  Assert.AreEqual(1, Integer(Length(Reopened.New)), 'a finding whose marker was removed is new again');
end;

procedure TDLPrBuilderTest.StatusFollowsFailOn;
begin
  var Warning: TArray<TTeamFinding>:= [Finding('r', 'warning', 'a.pas', 1, '', 'p')];
  Assert.IsTrue(PrFails(Warning, 'warning'));
  Assert.IsTrue(PrFails(Warning, 'info'));
  Assert.IsTrue(PrFails(Warning, 'WARNING'), 'any case');
  Assert.IsFalse(PrFails(Warning, 'error'));
  Assert.IsFalse(PrFails(Warning, 'none'));
  Assert.IsFalse(PrFails(Warning, ''), 'no --fail-on: the status never fails');
  Assert.IsFalse(PrFails(nil, 'hint'), 'nothing new never fails');
end;

procedure TDLPrBuilderTest.FormatNames;
begin
  var Format: TPrFormat;
  Assert.IsTrue(TryParsePrFormat('GitHub', Format));
  Assert.IsTrue(Format = pfGitHub);
  Assert.IsTrue(TryParsePrFormat('markdown', Format));
  Assert.IsTrue(Format = pfMarkdown);
  Assert.IsFalse(TryParsePrFormat('gitlab', Format), 'other platforms wait');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPrBuilderTest);

end.
