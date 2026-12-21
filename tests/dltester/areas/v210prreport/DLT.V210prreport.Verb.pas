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
    procedure Git(const pArguments: TArray<string>);
    procedure CommitPointOne;
    procedure Reindex;
    function Report(const pExtra: TArray<string>; out pExit: Integer): string;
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
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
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
  Report(['--format', 'gitlab'], Code);
  Assert.AreEqual(USAGE, Code, 'other platforms wait');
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

initialization
  TDUnitX.RegisterTestFixture(TDLPrVerbTest);

end.
