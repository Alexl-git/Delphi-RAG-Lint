unit DLT.V210prreport.Verb;

/// <summary>pr-report, the verb: a real git repository, a change, the base bundle; the comment file and the exit status.</summary>

interface

uses
  DUnitX.TestFramework, DLT.V210teamexport.Common;

type
  /// <summary>pr-report on the team-export lab. Category v210prreport.</summary>
  [TestFixture]
  [Category('v210prreport')]
  TDLPrVerbTest = class
  strict private
    FLab: TTeamLab;
    FOut: string;
    FBoth: string; { stdout + stderr of the last Report run, for failure messages }
    procedure Git(const pArguments: TArray<string>);
    procedure CommitPointOne;
    procedure Reindex;
    function Report(const pExtra: TArray<string>; out pExit: Integer): string;
    procedure ImportCoverage(const pLineHits: string);
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A new unit: its findings are listed, the old unit's are not; the exit status follows --fail-on.</summary>
    [Test] procedure NewFindingsAndStatus;
    /// <summary>Two routines swapped: without the base bundle they are on changed lines, with it nothing is new.</summary>
    [Test] procedure MovedCodeReportsNothingNew;
    /// <summary>A repaired routine is told as fixed, only with --previous.</summary>
    [Test] procedure FixedFindings;
    /// <summary>The github format differs from markdown; both start with the marker.</summary>
    [Test] procedure FormatGitHub;
    /// <summary>Missing flags, flags that narrow the run, an unknown format, base or bundle: exit 2 and no file.</summary>
    [Test] procedure Refusals;
    /// <summary>--min-new-coverage: the coverage of the changed lines only; exit 1 under the limit, 0 at or above, 2 without data.</summary>
    [Test] procedure NewCodeCoverageGate;
    /// <summary>--format gitlab: a JSON array of the new findings, the exit status follows --fail-on and the coverage gate.</summary>
    [Test] procedure FormatGitLab;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.WorkDir,
  DLT.Process,
  DLT.Engine;

const
  ONE = 'one';
  USAGE = 2;
  FAILING = 1;

procedure TDLPrVerbTest.Setup;
begin
  FLab:= TTeamLab.New;
  FOut:= TPath.Combine(FLab.Dir, 'out\comment.md');
end;

procedure TDLPrVerbTest.TearDown;
begin
  TDLWorkDir.Drop(FLab.Dir);
end;

procedure TDLPrVerbTest.Git(const pArguments: TArray<string>);
begin
  var Run:= TDLProcess.Run('git.exe', TArray<string>.Create('-c', 'user.name=Ann', '-c', 'user.email=ann@example.org', '-c',
    'core.autocrlf=false', '-c', 'commit.gpgsign=false') + pArguments, TPath.Combine(FLab.Dir, ONE));
  Assert.AreEqual(0, Run.ExitCode, 'setup: git ' + string.Join(' ', pArguments) + ': ' + Run.Both);
end;

{ point 1 committed in a real repository, and its bundle exported as revision r1 }
procedure TDLPrVerbTest.CommitPointOne;
begin
  FLab.SetPoint(ONE, 1);
  TDirectory.Delete(TPath.Combine(FLab.Dir, ONE + '\.git'), True);
  Git(['init', '-q']);
  Git(['add', 'app/src', 'app/App.dproj', 'app/App.dpr']);
  Git(['commit', '-q', '-m', 'first']);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'setup: the bundle of the base revision');
end;

procedure TDLPrVerbTest.Reindex;
begin
  var Run:= TDLEngine.Run(['index', '--project', TPath.Combine(FLab.ProjectDir(ONE), 'App.dproj'), '--db', FLab.Db(ONE)], FLab.Dir);
  Assert.AreEqual(0, Run.ExitCode, 'setup: index: ' + Run.Both);
end;

{ the comment file of one run; '' when none was written }
function TDLPrVerbTest.Report(const pExtra: TArray<string>; out pExit: Integer): string;
begin
  if TFile.Exists(FOut) then
    TFile.Delete(FOut);
  var Run:= TDLEngine.Run(TArray<string>.Create('pr-report', '--base', 'HEAD', '--output', FOut) + FLab.Source(ONE) + pExtra, FLab.Dir);
  pExit:= Run.ExitCode;
  FBoth:= Run.Both;
  Result:= if TFile.Exists(FOut) then TFile.ReadAllText(FOut, TEncoding.UTF8) else '';
end;

procedure TDLPrVerbTest.NewFindingsAndStatus;
begin
  CommitPointOne;
  FLab.SetPoint(ONE, 2); { a new unit uB with the same two faults; uA is as committed }
  var Code: Integer;
  var Text:= Report(['--previous', FLab.BundleFile(1), '--fail-on', 'hint'], Code);
  Assert.AreEqual(FAILING, Code, 'a new finding reaches --fail-on hint');
  Assert.StartsWith('<!-- drag-lint-pr-report:App -->'#10, Text);
  Assert.Contains(Text, 'src/b/uB.pas', 'the new unit');
  Assert.DoesNotContain(Text, 'uA.pas', 'the old unit has no changed line');
  Assert.Contains(Text, '**fail**');
  Text:= Report(['--previous', FLab.BundleFile(1), '--fail-on', 'none'], Code);
  Assert.AreEqual(0, Code, '--fail-on none');
  Assert.Contains(Text, '**pass**');
  Report(['--previous', FLab.BundleFile(1)], Code);
  Assert.AreEqual(0, Code, 'no --fail-on: the comment is only text');
  Text:= Report(['--fail-on', 'hint'], Code);
  Assert.AreEqual(FAILING, Code, 'without a base bundle');
  Assert.DoesNotContain(Text, 'fixed finding');
end;

procedure TDLPrVerbTest.MovedCodeReportsNothingNew;
begin
  CommitPointOne;
  var UnitFile:= TPath.Combine(FLab.ProjectDir(ONE), 'src\a\uA.pas');
  var Source:= TFile.ReadAllText(UnitFile, TEncoding.ASCII);
  var Second:= Pos('procedure P2;', Source);
  var Last:= Pos('end.', Source);
  Assert.IsTrue((Second > 0) and (Last > Second), 'setup: the routines are there');
  TFile.WriteAllText(UnitFile, Copy(Source, 1, Pos('procedure P1;', Source) - 1) + Copy(Source, Second, Last - Second) +
    Copy(Source, Pos('procedure P1;', Source), Second - Pos('procedure P1;', Source)) + 'end.'#13#10, TEncoding.ASCII);
  Reindex;
  var Code: Integer;
  var Text:= Report(['--fail-on', 'hint'], Code);
  Assert.AreEqual(FAILING, Code, 'control: lines moved, no base bundle, the swapped routines count as changed');
  Assert.Contains(Text, 'uA.pas');
  Text:= Report(['--previous', FLab.BundleFile(1), '--fail-on', 'hint'], Code);
  Assert.AreEqual(0, Code, 'the base bundle knows every one of them');
  Assert.Contains(Text, 'no new findings');
  Assert.DoesNotContain(Text, 'fixed finding');
end;

procedure TDLPrVerbTest.FixedFindings;
begin
  CommitPointOne;
  FLab.SetPoint(ONE, 3); { P1 repaired, the unused variable of P2 accepted with dl:ok }
  var Code: Integer;
  var Text:= Report(['--previous', FLab.BundleFile(1)], Code);
  Assert.Contains(Text, ' fixed finding', 'the repaired routine');
  Assert.DoesNotContain(Text, 'unused-local`: src/a/uA.pas:' + #10 + '### New', 'sanity');
  Assert.DoesNotContain(Report([], Code), 'fixed finding', 'without --previous nothing is told as fixed');
end;

procedure TDLPrVerbTest.FormatGitHub;
begin
  CommitPointOne;
  FLab.SetPoint(ONE, 2);
  var Code: Integer;
  var Markdown:= Report(['--previous', FLab.BundleFile(1), '--fail-on', 'none'], Code);
  var GitHub:= Report(['--previous', FLab.BundleFile(1), '--fail-on', 'none', '--format', 'github'], Code);
  Assert.AreEqual(0, Code);
  Assert.StartsWith('<!-- drag-lint-pr-report:App -->'#10'> [!NOTE]'#10, GitHub);
  Assert.StartsWith('<!-- drag-lint-pr-report:App -->'#10'## drag-lint: ', Markdown);
  Assert.AreNotEqual(Markdown, GitHub);
end;

procedure TDLPrVerbTest.Refusals;
begin
  CommitPointOne;
  var Code: Integer;
  Report(['--fail-on', 'none'], Code);
  Assert.AreEqual(0, Code, 'control: the run without the flag');
  Assert.IsTrue(TFile.Exists(FOut), 'control: written');
  Report(['--format', 'azure'], Code);
  Assert.AreEqual(USAGE, Code, 'only the named formats');
  Assert.IsFalse(TFile.Exists(FOut), 'nothing written');
  Report(['--rule', 'empty-except'], Code);
  Assert.AreEqual(USAGE, Code, '--rule');
  Report(['--changed-since', 'HEAD'], Code);
  Assert.AreEqual(USAGE, Code, '--changed-since');
  Report(['--previous', TPath.Combine(FLab.Dir, 'nothing.zip')], Code);
  Assert.AreEqual(USAGE, Code, 'no such bundle');
  var Run:= TDLEngine.Run(TArray<string>.Create('pr-report', '--base', 'no-such-revision', '--output', FOut) + FLab.Source(ONE), FLab.Dir);
  Assert.AreEqual(USAGE, Run.ExitCode, 'unknown base: ' + Run.Both);
  Run:= TDLEngine.Run(TArray<string>.Create('pr-report', '--output', FOut) + FLab.Source(ONE), FLab.Dir);
  Assert.AreEqual(USAGE, Run.ExitCode, 'no --base');
  Run:= TDLEngine.Run(TArray<string>.Create('pr-report', '--base', 'HEAD') + FLab.Source(ONE), FLab.Dir);
  Assert.AreEqual(USAGE, Run.ExitCode, 'no --output');
end;

procedure TDLPrVerbTest.FormatGitLab;
begin
  CommitPointOne;
  FLab.SetPoint(ONE, 2);
  var Code: Integer;
  var Text:= Report(['--previous', FLab.BundleFile(1), '--format', 'gitlab'], Code);
  Assert.AreEqual(0, Code, 'no --fail-on: the report is only data: ' + FBoth);
  var Root:= TJSONObject.ParseJSONValue(Text);
  try
    Assert.IsTrue(Root is TJSONArray, 'a JSON array: ' + Text);
    Assert.IsTrue((Root as TJSONArray).Count > 0, 'the new unit has findings');
    for var Item in Root as TJSONArray do
    begin
      Assert.IsTrue((Item as TJSONObject).GetValue<string>('location.path').EndsWith('src/b/uB.pas'), 'only the new unit');
      Assert.AreEqual(32, Length((Item as TJSONObject).GetValue<string>('fingerprint')));
    end;
  finally
    Root.Free;
  end;
  Assert.AreEqual(Text, Report(['--previous', FLab.BundleFile(1), '--format', 'gitlab'], Code), 'two runs, one file');
  Report(['--previous', FLab.BundleFile(1), '--format', 'gitlab', '--fail-on', 'hint'], Code);
  Assert.AreEqual(FAILING, Code, 'a new finding reaches --fail-on hint');
  Assert.IsTrue(TFile.Exists(FOut), 'the report is written when the gate fails');
end;

const
  COVERAGE_REPORT =
    '<?xml version="1.0" encoding="Windows-1252" standalone="no"?>'#13#10 +
    '<report><data><all name="all classes"><package name="P"><srcfile name="uB.pas">'#13#10 +
    '<class name="TNobody"><method name="Nothing"><coverage type="line, %%" value="50%%   (1/2)"/></method></class>'#13#10 +
    '</srcfile></package></all><linehits>%s</linehits></data></report>'#13#10;

{ imports a hand-made report of the lab's index; its file is written after every source, so it is not stale }
procedure TDLPrVerbTest.ImportCoverage(const pLineHits: string);
begin
  var Xml:= TPath.Combine(FLab.Dir, 'cov.xml');
  TFile.WriteAllText(Xml, Format(COVERAGE_REPORT, [pLineHits]), TEncoding.ASCII);
  TFile.SetLastWriteTime(Xml, Now + 1 / 24); { the lab writes its sources in the same second: the report must be clearly newer }
  var Run:= TDLEngine.Run(['import-coverage', '--in', Xml, '--db', FLab.Db(ONE)], FLab.Dir);
  Assert.AreEqual(0, Run.ExitCode, 'setup: import-coverage: ' + Run.Both);
end;

procedure TDLPrVerbTest.NewCodeCoverageGate;
begin
  CommitPointOne;
  FLab.SetPoint(ONE, 2); { uB is new: every line of it is a changed line; uA is as committed }
  var Code: Integer;
  Report(['--min-new-coverage', '50'], Code);
  Assert.AreEqual(USAGE, Code, 'no coverage imported');
  Assert.IsFalse(TFile.Exists(FOut), 'nothing written');
  { 3 of the 4 counted lines of uB ran; the lines of uA are not changed lines and must not count (positive control: 1 of 2 more) }
  ImportCoverage('<file name="uB.pas">5=1;7=1;9=1;12=0</file>');
  var Text:= Report(['--min-new-coverage', '80'], Code);
  Assert.AreEqual(FAILING, Code, '75 % is under 80: ' + FBoth);
  Assert.Contains(Text, 'New-code coverage: 3 of 4 changed lines ran (75.0%), minimum 80%.'#10);
  Assert.Contains(Text, '**fail** (new-code coverage is under 80%)');
  Text:= Report(['--min-new-coverage', '75'], Code);
  Assert.AreEqual(0, Code, 'exactly at the limit passes');
  Assert.Contains(Text, '**pass**');
  Report(['--min-new-coverage', '101'], Code);
  Assert.AreEqual(USAGE, Code, 'a percentage is 0 to 100');
  Report(['--min-new-coverage', 'abc'], Code);
  Assert.AreEqual(USAGE, Code, 'not a number');
  Text:= Report(['--fail-on', 'none'], Code);
  Assert.DoesNotContain(Text, 'New-code coverage', 'without the flag the coverage is not read');
  ImportCoverage('<file name="uA.pas">1=0;2=0</file><file name="uB.pas">5=1;7=1;9=1;12=0</file>');
  Report(['--min-new-coverage', '75'], Code);
  Assert.AreEqual(0, Code, 'lines of an unchanged file are not new code');
end;

initialization  TDUnitX.RegisterTestFixture(TDLPrVerbTest);

end.
