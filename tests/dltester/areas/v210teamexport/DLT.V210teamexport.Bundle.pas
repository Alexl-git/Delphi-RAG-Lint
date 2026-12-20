unit DLT.V210teamexport.Bundle;

/// <summary>team-export: what a bundle holds, that two checkouts give the same one, and that it names no machine or person.</summary>

interface

uses
  DUnitX.TestFramework, DLT.V210teamexport.Common;

type
  /// <summary>The bundle of one revision. Category v210teamexport.</summary>
  [TestFixture]
  [Category('v210teamexport')]
  TDLTeamBundleTest = class
  strict private
    FLab: TTeamLab;
    function Findings(pPoint: Integer; const pState: string): TArray<string>;
    procedure Git(const pArguments: TArray<string>);
    function GitBundle(const pExtra: TArray<string>): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Two checkouts in folders of different depth give the same files, byte for byte, at every point.</summary>
    [Test] procedure TwoCheckoutsGiveOneBundle;
    /// <summary>No entry names the folder, a drive, the user or the machine; paths are relative to the repository.</summary>
    [Test] procedure NothingPersonal;
    /// <summary>The open findings are lint-all's, with the fingerprints SARIF carries.</summary>
    [Test] procedure SameFindingsAsLintAll;
    /// <summary>A finding accepted with dl:ok keeps its fingerprint and changes its state.</summary>
    [Test] procedure AcceptedKeepsItsFingerprint;
    /// <summary>A re-run for one revision replaces its bundle and leaves no other file.</summary>
    [Test] procedure RerunReplaces;
    /// <summary>--no-messages leaves the messages out; without it they are there.</summary>
    [Test] procedure NoMessages;
    /// <summary>In a git repository the revision and its time come from git, --author adds the name, a changed file is told.</summary>
    [Test] procedure RevisionFromGit;
    /// <summary>A flag that narrows the run, a missing --output, an unknown revision without a time and a text that is no
    /// time are refused.</summary>
    [Test] procedure Refusals;
    /// <summary>A coverage file newer than the index is summed up; an older one is left out.</summary>
    [Test] procedure Coverage;
    /// <summary>TeamText: no full path and no profile name stays, whatever its spelling.</summary>
    /// <param name="pText">A message of a run whose root is C:\repo.</param>
    /// <param name="pExpected">The message in the bundle.</param>
    [Test]
    [TestCase('own root', 'see C:\repo\src\a.pas:3|see src\a.pas:3', '|')]
    [TestCase('own root, slashes', 'see c:/Repo/src/a.pas|see src/a.pas', '|')]
    [TestCase('other folder', 'also in D:\x\my lib\b.pas, line 4|also in b.pas, line 4', '|')]
    [TestCase('share', 'also in \\box\team\b.pas|also in b.pas', '|')]
    [TestCase('profile', 'opens C:\Users\jane\x\b.pas|opens ~/b.pas', '|')]
    [TestCase('profile alone', 'opens "C:\Users\jane doe"|opens "~"', '|')]
    [TestCase('no path', 'Format(''%s: %d'') in TFoo.Bar a/b|Format(''%s: %d'') in TFoo.Bar a/b', '|')]
    procedure MessagesNameNoFolder(const pText, pExpected: string);
    /// <summary>A file outside the root shows its file name only.</summary>
    [Test] procedure OutsideFileShowsItsNameOnly;
    /// <summary>A project or revision name cannot leave the store folder.</summary>
    [Test] procedure NamesStayInTheStore;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.WorkDir,
  DLT.Process,
  DLT.Engine,
  DRagLint.Report.TeamBundle;

const
  ONE = 'one';
  TWO = 'deeper\down\two';
  ENTRIES: array[0..2] of string = ('bundle.json', 'findings.jsonl', 'metrics.jsonl');
  STATE_OPEN = 'open';
  STATE_OK = 'ok-marker';
  LAST_POINT = 3;
  USAGE = 2;

procedure TDLTeamBundleTest.Setup;
begin
  FLab:= TTeamLab.New;
end;

procedure TDLTeamBundleTest.TearDown;
begin
  TDLWorkDir.Drop(FLab.Dir);
end;

{ 'rule fingerprint' of the findings in one state, sorted }
function TDLTeamBundleTest.Findings(pPoint: Integer; const pState: string): TArray<string>;
begin
  Result:= nil;
  for var Line in ZipText(FLab.BundleFile(pPoint), 'findings.jsonl').Split([#10], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Row:= TJSONObject.ParseJSONValue(Line);
    try
      if Row.GetValue<string>('state') = pState then
        Result:= Result + [Row.GetValue<string>('rule') + ' ' + Row.GetValue<string>('fingerprint')];
    finally
      Row.Free;
    end;
  end;
  TArray.Sort<string>(Result);
end;

procedure TDLTeamBundleTest.TwoCheckoutsGiveOneBundle;
begin
  for var Point:= 1 to LAST_POINT do
  begin
    var Texts: TArray<string>:= nil;
    for var Checkout in [ONE, TWO] do
    begin
      FLab.SetPoint(Checkout, Point);
      Assert.AreEqual(0, FLab.Export(Checkout, Point), 'team-export');
      for var Entry in ENTRIES do
        Texts:= Texts + [ZipText(FLab.BundleFile(Point), Entry)];
    end;
    for var I:= 0 to High(ENTRIES) do
    begin
      Assert.IsTrue(Texts[I] <> '', ENTRIES[I] + ' is missing');
      Assert.AreEqual(Texts[I], Texts[I + Length(ENTRIES)], ENTRIES[I]);
    end;
  end;
end;

procedure TDLTeamBundleTest.NothingPersonal;
begin
  FLab.SetPoint(ONE, USAGE);
  Assert.AreEqual(0, FLab.Export(ONE, USAGE), 'team-export');
  for var Entry in ENTRIES do
  begin
    var Text:= ZipText(FLab.BundleFile(USAGE), Entry);
    Assert.IsTrue(Text <> '', Entry);
    for var Word in [GetEnvironmentVariable('USERNAME'), GetEnvironmentVariable('COMPUTERNAME'), ExtractFileName(FLab.Dir), ':\\', ':/'] do
      if Word <> '' then
        Assert.IsFalse(ContainsText(Text, Word), Entry + ' names ' + Word);
    Assert.IsFalse(Text.Contains('"author"'), Entry);
  end;
  Assert.Contains(ZipText(FLab.BundleFile(USAGE), 'findings.jsonl').Replace('\/', '/'), '"app/src/b/uB.pas"', 'relative, with its own case');
end;

procedure TDLTeamBundleTest.SameFindingsAsLintAll;
begin
  FLab.SetPoint(ONE, 2);
  Assert.AreEqual(0, FLab.Export(ONE, 2), 'team-export');
  var Text:= TDLEngine.Run(TArray<string>.Create('lint-all', '--quiet', '--format', 'sarif') + FLab.Source(ONE), FLab.Dir).StdOut;
  var Root:= TJSONObject.ParseJSONValue(Text);
  try
    Assert.IsNotNull(Root, 'no SARIF: ' + Text);
    var Expected: TArray<string>:= nil;
    for var Item in Root.GetValue<TJSONArray>('runs[0].results') do
      Expected:= Expected + [Item.GetValue<string>('ruleId') + ' ' +
        (TJSONObject(Item).GetValue('partialFingerprints') as TJSONObject).GetValue('dragLintFinding/v2').Value];
    TArray.Sort<string>(Expected);
    Assert.IsTrue(Length(Expected) >= LAST_POINT, 'control: findings');
    Assert.AreEqual(string.Join(#10, Expected), string.Join(#10, Findings(2, STATE_OPEN)));
  finally
    Root.Free;
  end;
end;

procedure TDLTeamBundleTest.AcceptedKeepsItsFingerprint;
begin
  FLab.ExportAll(ONE);
  Assert.AreEqual(0, Integer(Length(Findings(2, STATE_OK))), 'control: nothing is accepted yet');
  var Accepted:= Findings(LAST_POINT, STATE_OK);
  Assert.AreEqual(1, Integer(Length(Accepted)), 'one accepted finding');
  Assert.StartsWith('unused-local ', Accepted[0]);
  Assert.Contains(string.Join(#10, Findings(2, STATE_OPEN)), Accepted[0], 'the same finding was open before');
end;

procedure TDLTeamBundleTest.RerunReplaces;
begin
  FLab.SetPoint(ONE, 1);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'team-export');
  var Before:= Length(Findings(1, STATE_OPEN));
  FLab.SetPoint(ONE, 2);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'the same revision again');
  Assert.IsTrue(Length(Findings(1, STATE_OPEN)) > Before, 'the later run is in the bundle');
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(FLab.Store, '*', TSearchOption.soAllDirectories))), 'one file in the store');
end;

procedure TDLTeamBundleTest.NoMessages;
begin
  FLab.SetPoint(ONE, 1);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'team-export');
  Assert.Contains(ZipText(FLab.BundleFile(1), 'findings.jsonl'), '"message"', 'control');
  Assert.AreEqual(0, FLab.Export(ONE, 1, ['--no-messages']), '--no-messages');
  Assert.DoesNotContain(ZipText(FLab.BundleFile(1), 'findings.jsonl'), '"message"');
  Assert.Contains(ZipText(FLab.BundleFile(1), 'findings.jsonl'), '"fingerprint"');
end;

procedure TDLTeamBundleTest.Git(const pArguments: TArray<string>);
begin
  var Run:= TDLProcess.Run('git.exe', TArray<string>.Create('-c', 'user.name=Ann', '-c', 'user.email=ann@example.org', '-c',
    'core.autocrlf=false', '-c', 'commit.gpgsign=false') + pArguments, TPath.Combine(FLab.Dir, ONE));
  Assert.AreEqual(0, Run.ExitCode, 'setup: git ' + string.Join(' ', pArguments) + ': ' + Run.Both);
end;

{ bundle.json of an export that names no revision }
function TDLTeamBundleTest.GitBundle(const pExtra: TArray<string>): string;
begin
  if TDirectory.Exists(FLab.Store) then
    TDirectory.Delete(FLab.Store, True);
  var Run:= TDLEngine.Run(TArray<string>.Create('team-export', '--output', FLab.Store) + FLab.Source(ONE) + pExtra, FLab.Dir);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  var Files:= TDirectory.GetFiles(FLab.Store, '*.zip', TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(Files)), 'one bundle');
  Result:= ZipText(Files[0], 'bundle.json');
end;

procedure TDLTeamBundleTest.RevisionFromGit;
begin
  FLab.SetPoint(ONE, 1);
  TDirectory.Delete(TPath.Combine(FLab.Dir, ONE + '\.git'), True);
  Git(['init', '-q']);
  Git(['add', 'app/src', 'app/App.dproj', 'app/App.dpr']);
  SetEnvironmentVariable('GIT_COMMITTER_DATE', '2026-03-05T12:00:00+02:00');
  try
    Git(['commit', '-q', '-m', 'first']);
  finally
    SetEnvironmentVariable('GIT_COMMITTER_DATE', nil);
  end;
  var Clean:= GitBundle([]);
  Assert.Contains(Clean, '"commit_time":"2026-03-05T10:00:00Z"', 'the commit time, in UTC');
  Assert.Contains(Clean, '"local_changes":false');
  Assert.DoesNotContain(Clean, 'Ann');
  Assert.Contains(GitBundle(['--author']), '"author":"Ann"');
  TFile.AppendAllText(TPath.Combine(FLab.ProjectDir(ONE), 'src\a\uA.pas'), #13#10, TEncoding.ASCII);
  Assert.Contains(GitBundle(['--branch', 'main']), '"local_changes":true');
end;

procedure TDLTeamBundleTest.Refusals;
begin
  FLab.SetPoint(ONE, 1);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'control: the run without the flag');
  Assert.AreEqual(USAGE, FLab.Export(ONE, 1, ['--rule', 'empty-except']), '--rule');
  Assert.AreEqual(USAGE, FLab.Export(ONE, 1, ['--baseline', 'x.json']), '--baseline');
  Assert.AreEqual(USAGE, FLab.Export(ONE, 1, ['--commit-time', 'yesterday']), 'no time');
  Assert.AreEqual(USAGE, TDLEngine.Run(TArray<string>.Create('team-export') + FLab.Source(ONE), FLab.Dir).ExitCode, 'no --output');
  Assert.AreEqual(USAGE, TDLEngine.Run(TArray<string>.Create('team-export', '--output', FLab.Store, '--revision', 'r9') + FLab.Source(ONE),
    FLab.Dir).ExitCode, 'a revision nobody knows, without a time');
end;

procedure TDLTeamBundleTest.Coverage;
const
  DAY = 1;
begin
  FLab.SetPoint(ONE, 1);
  var Report:= TPath.Combine(FLab.Dir, 'cov.xml');
  TFile.WriteAllText(Report, '<coverage><packages><package name="uA"><classes><class name="uA" filename="uA.pas"><methods>' +
    '<method name="P1"><lines><line number="5" hits="1"/><line number="7" hits="0"/></lines></method>' +
    '<method name="P2"><lines><line number="12" hits="0"/><line number="14" hits="0"/></lines></method>' +
    '</methods></class></classes></package></packages></coverage>', TEncoding.ASCII);
  var Import:= TDLEngine.Run(['import-coverage', '--in', Report, '--db', FLab.Db(ONE)], FLab.Dir);
  Assert.AreEqual(0, Import.ExitCode, 'setup: ' + Import.Both);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'team-export');
  Assert.Contains(ZipText(FLab.BundleFile(1), 'coverage.json'), '"lines_covered":1,"lines_total":4,"routines":2,"routines_covered":1');
  TFile.SetLastWriteTime(FLab.Db(ONE) + '.coverage.json', Now - DAY);
  Assert.AreEqual(0, FLab.Export(ONE, 1), 'team-export');
  Assert.AreEqual('', ZipText(FLab.BundleFile(1), 'coverage.json'), 'the report of an earlier state');
end;

procedure TDLTeamBundleTest.MessagesNameNoFolder(const pText, pExpected: string);
begin
  Assert.AreEqual(pExpected, TeamText(pText, 'C:\repo'));
end;

procedure TDLTeamBundleTest.OutsideFileShowsItsNameOnly;
begin
  Assert.AreEqual('src/A.pas', TeamPath('C:\Repo\src\A.pas', 'C:\repo'));
  Assert.AreEqual('(outside)/b.pas', TeamPath('C:\Users\jane\b.pas', 'C:\repo'));
  Assert.AreEqual('(outside)/b.pas', TeamPath('C:\repo2\b.pas', 'C:\repo'), 'a longer folder name is another folder');
  Assert.AreEqual('', TeamPath('', 'C:\repo'));
end;

procedure TDLTeamBundleTest.NamesStayInTheStore;
begin
  var Bundle:= Default(TTeamBundle);
  for var Name in ['..', '..\..\x', 'a/b', 'con', 'x.', 'C:\x', ''] do
  begin
    Bundle.Project:= Name;
    Bundle.Revision:= Name;
    var Path:= ExpandFileName(TeamBundlePath('C:\store', Bundle));
    Assert.StartsWith('C:\store\n_', Path, Name);
    Assert.AreEqual('C:\store', ExtractFileDir(ExtractFileDir(Path)), Name);
  end;
  Assert.AreNotEqual(TeamFileName('a/b'), TeamFileName('a:b'), 'two names, two files');
  Assert.AreEqual('App-2.1', TeamFileName('App-2.1'), 'a plain name stays');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTeamBundleTest);

end.
