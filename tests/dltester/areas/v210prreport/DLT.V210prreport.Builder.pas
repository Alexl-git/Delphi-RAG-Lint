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
    /// <summary>The coverage line and the status when new-code coverage is checked (golden).</summary>
    [Test] procedure GoldenCoverageLine;
    /// <summary>The gate is integer-exact at the limit and passes when nothing can run or when it is not checked.</summary>
    [Test] procedure CoverageGate;
    /// <summary>The gh sample lines of the wiki page are the pinned ones.</summary>
    [Test] procedure GhSampleLinesArePinned;
    /// <summary>The GitLab Code Quality report of two findings, byte for byte.</summary>
    [Test] procedure GoldenGitLab;
    /// <summary>Every element carries the Code Quality fields with the right types; severity is one the schema allows.</summary>
    [Test] procedure GitLabSchemaFields;
    /// <summary>Fingerprints are the same on every run, differ per finding (even two with one portable fingerprint) and ignore the line number.</summary>
    [Test] procedure GitLabFingerprintsAreStable;
    /// <summary>No new finding: an empty array. Quotes, backslashes, newlines and non-ASCII text are escaped.</summary>
    [Test] procedure GitLabEmptyAndEscaping;
    /// <summary>The sample .gitlab-ci.yml of the wiki page names the format, the report path and the artifact key GitLab reads.</summary>
    [Test] procedure GitLabSamplePipelineIsPinned;  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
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
  Assert.IsTrue(TryParsePrFormat('GitLab', Format));
  Assert.IsTrue(Format = pfGitLab);
  Assert.IsFalse(TryParsePrFormat('azure', Format), 'only the named dialects');
end;

function CoverageOf(pCovered, pCounted: Integer; pMin: Double): TPrCoverage;
begin
  Result:= Default(TPrCoverage);
  Result.Checked:= True;
  Result.Covered:= pCovered;
  Result.Counted:= pCounted;
  Result.Min:= pMin;
end;

procedure TDLPrBuilderTest.GoldenCoverageLine;
begin
  var Report:= Sample(pfMarkdown);
  Report.FailOn:= 'none';
  Report.Selection:= Default(TPrSelection);
  Report.Coverage:= CoverageOf(3, 4, 80);  // dl:ok large-magic-number@afd2 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual(Lines(['<!-- drag-lint-pr-report:App -->', '## drag-lint: no new findings', '',
    'Status: **fail** (new-code coverage is under 80%)', '', 'Project App, changes since `main`.', '',
    'New-code coverage: 3 of 4 changed lines ran (75.0%), minimum 80%.']), BuildPrComment(Report));
  Report.Coverage:= CoverageOf(4, 4, 80);  // dl:ok large-magic-number@3541 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual(Lines(['<!-- drag-lint-pr-report:App -->', '## drag-lint: no new findings', '', 'Status: **pass**', '',
    'Project App, changes since `main`.', '', 'New-code coverage: 4 of 4 changed lines ran (100.0%), minimum 80%.']),
    BuildPrComment(Report));
  Report.Coverage:= CoverageOf(0, 0, 80);  // dl:ok large-magic-number@ed4c -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.Contains(BuildPrComment(Report), 'New-code coverage: no changed line can run, minimum 80%.'#10);
  Report.FailOn:= 'warning';
  Report.Coverage:= CoverageOf(1, 4, 50);
  Report.Selection.New:= [Finding('r', 'warning', 'a.pas', 1, '', 'p')];
  Assert.Contains(BuildPrComment(Report), 'Status: **fail** (a new finding is warning or worse; new-code coverage is under 50%)');
  Report.Coverage:= Default(TPrCoverage);
  Assert.DoesNotContain(BuildPrComment(Report), 'New-code coverage', 'not checked: no line');
end;

procedure TDLPrBuilderTest.CoverageGate;
begin
  Assert.IsTrue(PrCoverageFails(CoverageOf(3, 4, 76)), 'under');  // dl:ok large-magic-number@2767 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.IsFalse(PrCoverageFails(CoverageOf(3, 4, 75)), 'exactly at the limit passes');  // dl:ok large-magic-number@2c23 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.IsFalse(PrCoverageFails(CoverageOf(0, 0, 100)), 'nothing can run: nothing to fail');
  Assert.IsFalse(PrCoverageFails(Default(TPrCoverage)), 'not checked');
  Assert.IsTrue(PrCoverageFails(CoverageOf(0, 5, 0.1)), 'positive control: no line ran');
  Assert.IsFalse(PrCoverageFails(CoverageOf(0, 5, 0)), 'limit 0 never fails');
end;

procedure TDLPrBuilderTest.GhSampleLinesArePinned;
begin
  { line ends normalised: the checkout may hold the page with CRLF }
  var Page:= TFile.ReadAllText(TDLPaths.Repo('docs\wiki\pr-report.md'), TEncoding.UTF8).Replace(#13#10, #10);
  Assert.Contains(Page, 'gh pr comment <number> --body-file pr-comment.md'#10);
  Assert.Contains(Page, 'gh pr comment <number> --edit-last --body-file pr-comment.md'#10);
  Assert.Contains(Page, 'drag-lint pr-report --project App.dproj --base origin/main --previous <store>\App\<base revision>.zip'
    + ' --format github --min-new-coverage 80 --fail-on warning --output pr-comment.md'#10);
end;

function GitLabSample: TPrReport;
begin
  Result:= Sample(pfGitLab);
  Result.Selection.Fixed:= nil;
  Result.Selection.New:= [Finding('unused-local', 'warning', 'src/a/uA.pas', 12, 'Local variable "X" is never used', 'n1'),
    Finding('empty-except', 'error', 'src/b.pas', 3, '', 'n2')];
end;

procedure TDLPrBuilderTest.GoldenGitLab;
begin
  Assert.AreEqual(Lines(['[',
    '{"description":"Local variable \"X\" is never used","check_name":"unused-local",' +
      '"fingerprint":"' + GitLabFingerprint('n1', 1) + '","severity":"major","location":{"path":"src/a/uA.pas","lines":{"begin":12}}},',
    '{"description":"empty-except","check_name":"empty-except","fingerprint":"' + GitLabFingerprint('n2', 1) +
      '","severity":"critical","location":{"path":"src/b.pas","lines":{"begin":3}}}', ']']), BuildPrGitLab(GitLabSample));
  Assert.AreEqual('c8e5d0efa90ce3f40586706f07d8499f', GitLabFingerprint('n1', 1), 'pinned: the hash of "n1#1" is the contract of a stable fingerprint');
end;

procedure TDLPrBuilderTest.GitLabSchemaFields;
begin
  var Report:= GitLabSample;
  var Hints: TArray<string>:= ['error', 'warning', 'info', 'hint'];
  Report.Selection.New:= [];
  for var Severity in Hints do
    Report.Selection.New:= Report.Selection.New + [Finding('r', Severity, 'a.pas', 7, 'm ' + Severity, 'p' + Severity)];
  var Root:= TJSONObject.ParseJSONValue(BuildPrGitLab(Report));
  try
    Assert.IsTrue(Root is TJSONArray, 'the report is an array');
    var Wanted: TArray<string>:= ['critical', 'major', 'minor', 'info'];
    var Items:= Root as TJSONArray;
    Assert.AreEqual(4, Items.Count);
    for var I:= 0 to Items.Count - 1 do
    begin
      var Item:= Items[I] as TJSONObject;
      Assert.IsTrue((Item.GetValue('description') is TJSONString) and (Item.GetValue<string>('description') <> ''), 'description');
      Assert.AreEqual('r', Item.GetValue<string>('check_name'), 'check_name');
      Assert.AreEqual(32, Length(Item.GetValue<string>('fingerprint')), 'fingerprint');
      Assert.AreEqual(Wanted[I], Item.GetValue<string>('severity'), 'severity of ' + Hints[I]);
      Assert.AreEqual('a.pas', Item.GetValue<string>('location.path'), 'location.path');
      Assert.AreEqual(7, Item.GetValue<Integer>('location.lines.begin'), 'location.lines.begin');
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLPrBuilderTest.GitLabFingerprintsAreStable;
begin
  var Report:= GitLabSample;
  Assert.AreEqual(BuildPrGitLab(Report), BuildPrGitLab(GitLabSample), 'two runs, one text');
  var Moved:= GitLabSample;
  Moved.Selection.New[0].Line:= 99;
  Assert.AreEqual(GitLabFingerprint('n1', 1), GitLabFingerprint('n1', 1));
  Assert.Contains(BuildPrGitLab(Moved), '"fingerprint":"' + GitLabFingerprint('n1', 1) + '"', 'a moved finding keeps its fingerprint');
  Assert.AreNotEqual(GitLabFingerprint('n1', 1), GitLabFingerprint('n2', 1), 'control: another finding');
  Assert.AreNotEqual(GitLabFingerprint('n1', 1), GitLabFingerprint('n1', 2), 'control: the second of one portable fingerprint');
  Report.Selection.New:= [Report.Selection.New[0], Report.Selection.New[0]];
  var Text:= BuildPrGitLab(Report);
  Assert.Contains(Text, GitLabFingerprint('n1', 1));
  Assert.Contains(Text, GitLabFingerprint('n1', 2), 'GitLab merges equal fingerprints: the twin gets its own');
end;

procedure TDLPrBuilderTest.GitLabEmptyAndEscaping;
begin
  var Report:= GitLabSample;
  Report.Selection:= Default(TPrSelection);
  Assert.AreEqual('[]'#10, BuildPrGitLab(Report));
  Report.Selection.New:= [Finding('r', 'info', 'a.pas', 1, 'q"b\s'#13#10'n'#9't ' + #$00E9, 'p')];
  Assert.Contains(BuildPrGitLab(Report), '"description":"q\"b\\s n\tt \u00e9"', 'escaped, one line, ASCII');
end;

procedure TDLPrBuilderTest.GitLabSamplePipelineIsPinned;
begin
  var Page:= TFile.ReadAllText(TDLPaths.Repo('docs\wiki\pr-report.md'), TEncoding.UTF8).Replace(#13#10, #10);
  var From:= Page.IndexOf('```yaml'#10);
  Assert.IsTrue(From >= 0, 'the page holds a yaml block');
  var Yaml:= Page.Substring(From, Page.IndexOf('```'#10, From + 8) - From);
  Assert.Contains(Yaml, 'drag-lint pr-report ');
  Assert.Contains(Yaml, '--format gitlab');
  Assert.Contains(Yaml, '--output gl-code-quality-report.json');
  Assert.Contains(Yaml, 'artifacts:'#10);
  Assert.Contains(Yaml, 'codequality: gl-code-quality-report.json');
  Assert.Contains(Yaml, '$CI_MERGE_REQUEST_TARGET_BRANCH_NAME', 'the base is the target branch of the merge request');
  Assert.DoesNotContain(Yaml, #9, 'YAML takes no tab');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPrBuilderTest);

end.
